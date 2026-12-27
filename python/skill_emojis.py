"""Makes one server emoji for each installed skill, so that Discord completes the skill names while you type a message.

Type ":sk" anywhere in a message: Discord lists skill_report, skill_use_case ... The session receives <:skill_report:ID>, which holds the name.
The picture shows metadata.label of the SKILL.md (up to three letters are readable), or the first letters of the name.
update-skills.ps1 and start-session.ps1 run this program, so a new skill gets its emoji without any other step.

usage: python skill_emojis.py [--mcp <folder with sessions.json>] [--check | --remove]
Only emojis that start with "skill_" and were made by this bot are changed. The bot needs the right "Create Expressions". Needs Pillow.
"""
import argparse, atexit, base64, glob, io, json, os, re, sys, time, urllib.error, urllib.request
from PIL import Image, ImageDraw, ImageFont
PREFIX, COLORS = "skill_", ["#0066CC", "#2E7D32", "#AD1457", "#6A1B9A", "#C75300", "#00695C", "#4E342E", "#37474F"]
FONTS = ["C:/Windows/Fonts/msjhbd.ttc", "C:/Windows/Fonts/segoeuib.ttf", "/System/Library/Fonts/PingFang.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"]

def skills(folder):
    for p in sorted(glob.glob(os.path.join(folder, "*", "SKILL.md"))):
        name = os.path.basename(os.path.dirname(p)); head = open(p, encoding="utf-8").read().split("---")[1]; m = re.search(r"^\s+label:\s*[\"']?(.+?)[\"']?\s*$", head, re.M)
        yield PREFIX + re.sub(r"\W", "_", name)[:26], m[1] if m else "".join(w[0] for w in name.split("-"))[:2].upper()

def picture(label, color):
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.rounded_rectangle((0, 0, 127, 127), 26, fill=color); path = next(f for f in FONTS if os.path.exists(f)); size = 110
    while size > 20:
        f = ImageFont.truetype(path, size); b = d.textbbox((0, 0), label, font=f)
        if b[2] - b[0] <= 118 and b[3] - b[1] <= 110: break
        size -= 2
    d.text((64 - (b[0] + b[2]) / 2, 64 - (b[1] + b[3]) / 2), label, font=f, fill="white"); out = io.BytesIO(); im.save(out, "PNG"); return out.getvalue()

def mcp_folder():
    """The folder mcp of myMCP; an older setup keeps it next to myMCP."""
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    inside, outside = os.path.join(repo, "mcp"), os.path.join(os.path.dirname(repo), "mcp")
    has = lambda d: os.path.exists(os.path.join(d, "sessions.json"))
    return outside if has(outside) and not has(inside) else inside

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("--mcp", default=mcp_folder()); a.add_argument("--skills", default=os.path.expanduser("~/.claude/skills")); a.add_argument("--check", action="store_true"); a.add_argument("--remove", action="store_true"); a = a.parse_args()
    # the first session that has a bot and a channel; its channel tells which server
    state = channel = None
    for s in json.load(open(os.path.join(a.mcp, "sessions.json"), encoding="utf-8-sig")).values():
        d = os.path.join(a.mcp, s["stateDir"]); groups = list(json.load(open(os.path.join(d, "access.json"), encoding="utf-8-sig")).get("groups", {})) if os.path.exists(os.path.join(d, "access.json")) else []
        if groups and os.path.exists(os.path.join(d, ".env")): state, channel = d, groups[0]; break
    if not state: sys.exit("No session with a bot and a channel.")
    lock = os.path.join(a.mcp, "skill-emojis.lock")         # sessions that open together must not make an emoji twice
    if os.path.exists(lock) and time.time() - os.path.getmtime(lock) > 300: os.remove(lock)
    try: os.close(os.open(lock, os.O_CREAT | os.O_EXCL))
    except FileExistsError: sys.exit("Another run is working on it.")
    atexit.register(os.remove, lock)
    token = re.search(r"^DISCORD_BOT_TOKEN=[\"']?([^\s\"']+)", open(os.path.join(state, ".env"), encoding="utf-8").read(), re.M)[1]
    def api(method, path, body=None):
        r = urllib.request.Request("https://discord.com/api/v10" + path, method=method, data=json.dumps(body).encode() if body else None, headers={"Authorization": "Bot " + token, "User-Agent": "DiscordBot (https://discord.com, 1.0)", **({"Content-Type": "application/json"} if body else {})})
        try:
            with urllib.request.urlopen(r, timeout=30) as x: t = x.read(); return json.loads(t) if t else None
        except urllib.error.HTTPError as e:
            t = json.loads(e.read() or b"{}")
            if e.code == 429: time.sleep(t.get("retry_after", 5) + 1); return api(method, path, body)
            sys.exit(f"Discord refused {method} {path}: {e.code} {t.get('message')}")
    guild = api("GET", f"/channels/{channel}")["guild_id"]; me = api("GET", "/users/@me")["id"]
    have = {e["name"]: e["id"] for e in api("GET", f"/guilds/{guild}/emojis") if e["name"].startswith(PREFIX) and e.get("user", {}).get("id") == me}
    want = {} if a.remove else dict(skills(a.skills)); memo = os.path.join(a.mcp, "skill-emojis.json"); drawn = json.load(open(memo, encoding="utf-8")) if os.path.exists(memo) else {}
    old = {n for n in set(want) & set(have) if drawn.get(n) != want[n]}        # the label changed: Discord cannot change a picture, so the emoji is made again
    for n in sorted(old):
        if not a.check: api("DELETE", f"/guilds/{guild}/emojis/{have[n]}")
    for n in sorted(set(want) - set(have) | old):
        print("new picture:" if n in old else "new:", n, want[n])
        if not a.check: api("POST", f"/guilds/{guild}/emojis", {"name": n, "image": "data:image/png;base64," + base64.b64encode(picture(want[n], COLORS[sorted(want).index(n) % len(COLORS)])).decode()})
    for n in sorted(set(have) - set(want)):
        print("removed:", n)
        if not a.check: api("DELETE", f"/guilds/{guild}/emojis/{have[n]}")
    if not a.check: json.dump(want, open(memo, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("in use:", ", ".join(sorted(want)) or "none")
