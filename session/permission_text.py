"""Makes the permission question of the official Discord plugin complete: which session asks, what for, and the content.

Only the text of the message changes; allowing and denying work as before. An update of the plugin removes the change: run
this again. When the plugin looks different from what is expected, nothing is changed.

Usage: python permission_text.py [--check | --undo] [server.ts ...]      default: every installed version of the plugin
Exit code: 0 the change is there (or was undone), 1 it is not
"""
import glob, os, re, shutil, sys

MARK = "function permissionText("
OLD = re.compile(r"^( *)const text = `[^`]*Permission: \$\{tool_name\}`$", re.M)
MORE = re.compile(r"\n *new ButtonBuilder\(\)\n *\.setCustomId\(`perm:more:\$\{request_id\}`\)\n *\.setLabel\('See more'\)\n *\.setStyle\(ButtonStyle\.Secondary\),")
HANDLER = "mcp.setNotificationHandler(\n  z.object({\n    method: z.literal('notifications/claude/channel/permission_request'),"
FUNCTION = r"""// Added by permission_text.py: the whole question in one message.
function permissionText(stateDir: string, tool: string, description: string, preview: string): string {
  const session = (stateDir.split(/[\\/]/).filter(Boolean).pop() ?? '').replace(/^discord-?/, '') || 'discord'
  let content = preview
  try {
    content = Object.entries(JSON.parse(preview))
      .filter(([key]) => key !== 'description')
      .map(([key, value]) => `${key}: ${typeof value === 'string' ? value : JSON.stringify(value)}`)
      .join('\n')
  } catch {
    content += '\n(內容太長，這裡只有前面一段)'
  }
  if (content.length > 1400) content = content.slice(0, 1400) + '\n(內容太長，這裡只有前面一段)'
  return `🔐 [${session}] 要你同意：${tool}\n做什麼：${description.slice(0, 300)}\n內容：\n${content}`
}

"""


def change(path, mode):
    s = open(path, encoding="utf-8", newline="").read(); backup = path + ".orig"
    if mode == "--check":
        return MARK in s, "changed" if MARK in s else "original"
    if mode == "--undo":
        if MARK not in s: return True, "original already"
        shutil.move(backup, path); return True, "original again"
    if MARK in s: return True, "changed already"
    nl = "\r\n" if "\r\n" in s else "\n"; t = s.replace("\r\n", "\n")
    if len(OLD.findall(t)) != 1 or len(MORE.findall(t)) != 1 or t.count(HANDLER) != 1:
        return False, "NOT changed: this version of the plugin looks different"
    t = MORE.sub("", OLD.sub(lambda m: m[1] + "const text = permissionText(STATE_DIR, tool_name, description, input_preview)", t))
    t = t.replace(HANDLER, FUNCTION + HANDLER)
    shutil.copy2(path, backup)
    with open(path + ".new", "w", encoding="utf-8", newline="") as f: f.write(t.replace("\n", nl))
    os.replace(path + ".new", path)
    return True, "changed; it is used the next time a session starts"


if __name__ == "__main__":
    mode = next((a for a in sys.argv[1:] if a.startswith("--")), "")
    if mode not in ("", "--check", "--undo"): sys.exit(__doc__)
    files = [a for a in sys.argv[1:] if not a.startswith("--")] or glob.glob(os.path.join(os.path.expanduser("~"), ".claude", "plugins", "cache", "claude-plugins-official", "discord", "*", "server.ts"))
    if not files: sys.exit("The Discord plugin is not installed.")
    good = True
    for f in files:
        ok, text = change(f, mode); good &= ok; print(f"{f}: {text}")
    sys.exit(0 if good else 1)
