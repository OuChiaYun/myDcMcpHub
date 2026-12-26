"""Send a Discord webhook message (per-project channel).

Usage: python -I notify_discord.py [-q QUESTION | --qfile FILE] (MSGFILE | -) [ATTACH ...]

- Webhook: ~/.claude/discord_webhooks/<project>.txt (project = git top-level folder name), fallback default.txt
- Layout: ======, timestamp + project, (user's original question), body, ======
- Bodies over Discord's 2000-char limit are split on line boundaries; an open ``` block is closed and reopened.
- Attachments (max 10, 10 MB each) go on the last message.
- Optional own additions: ~/.claude/notify_extra.py with start(), footer() -> str and finish(post, project, title)
"""
import importlib.util, json, os, subprocess, sys, time, uuid, urllib.request, mimetypes
from datetime import datetime

LIMIT = 1750
SEP = '=' * 30
# Colour bar by message type, picked from the title's leading emoji.
BARS = [('▶️', '🟦'), ('💭', '🟪'), ('🟢', '🟩'), ('🟡', '🟨'), ('🔴', '🟥')]


def project_name():
    try:
        top = subprocess.run(['git', 'rev-parse', '--show-toplevel'], capture_output=True, text=True, check=True).stdout.strip()
    except Exception:
        top = os.getcwd()
    return os.path.basename(top.rstrip('/\\'))


def webhook(proj):
    d = os.path.join(os.path.expanduser('~'), '.claude', 'discord_webhooks')
    o = os.environ.get('DISCORD_WEBHOOK_FILE')  # e.g. _progress.txt (progress heartbeat channel)
    if o and os.path.isfile(os.path.join(d, o)):
        return open(os.path.join(d, o), encoding='utf-8').read().strip()
    for name in (proj + '.txt', 'default.txt'):
        p = os.path.join(d, name)
        if os.path.isfile(p):
            return open(p, encoding='utf-8').read().strip()
    return None


def extra(name, *args):
    """Calls a function of ~/.claude/notify_extra.py, if there is one. A failure there never stops the message."""
    p = os.path.join(os.path.expanduser('~'), '.claude', 'notify_extra.py')
    if not os.path.isfile(p):
        return ''
    try:
        spec = importlib.util.spec_from_file_location('notify_extra', p)
        m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
        return getattr(m, name)(*args) or '' if hasattr(m, name) else ''
    except Exception as e:
        print(f'notify_extra.{name}: {type(e).__name__}: {e}', file=sys.stderr)
        return ''


def split(text):
    chunks, cur, fence = [], '', None
    for line in text.split('\n'):
        add = line + '\n'
        if len(cur) + len(add) > LIMIT and cur:
            if fence is not None:
                cur += '```\n'
            chunks.append(cur.rstrip('\n'))
            cur = (fence + '\n') if fence is not None else ''
        cur += add
        s = line.strip()
        if s.startswith('```'):
            fence = None if fence is not None else s
    if cur.strip():
        chunks.append(cur.rstrip('\n'))
    return chunks


def post(url, content, files):
    url += ('&' if '?' in url else '?') + 'wait=true'
    payload = json.dumps({'content': content, 'allowed_mentions': {'parse': []}}).encode('utf-8')
    if not files:
        req = urllib.request.Request(url, data=payload, headers={'Content-Type': 'application/json', 'User-Agent': 'notify-script'})
    else:
        b = uuid.uuid4().hex
        body = [f'--{b}\r\nContent-Disposition: form-data; name="payload_json"\r\nContent-Type: application/json\r\n\r\n'.encode(), payload, b'\r\n']
        for i, f in enumerate(files):
            name = os.path.basename(f)
            ctype = mimetypes.guess_type(name)[0] or 'application/octet-stream'
            body.append(f'--{b}\r\nContent-Disposition: form-data; name="files[{i}]"; filename="{name}"\r\nContent-Type: {ctype}\r\n\r\n'.encode('utf-8'))
            body.append(open(f, 'rb').read())
            body.append(b'\r\n')
        body.append(f'--{b}--\r\n'.encode())
        req = urllib.request.Request(url, data=b''.join(body), headers={'Content-Type': f'multipart/form-data; boundary={b}', 'User-Agent': 'notify-script'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            got = json.loads(r.read().decode('utf-8')).get('content', '')
            return r.status if got == content else f'{r.status} MISMATCH: Discord 收到的內容和原文不同'
    except urllib.error.HTTPError as e:
        return f'{e.code} {e.read()[:300]!r}'


def main(argv):
    q = None
    if argv[:1] == ['-q']:
        q, argv = argv[1], argv[2:]
    elif argv[:1] == ['--qfile']:
        q, argv = open(argv[1], encoding='utf-8').read().strip(), argv[2:]
    if not argv:
        print(__doc__); return 2
    body = sys.stdin.buffer.read().decode('utf-8') if argv[0] == '-' else open(argv[0], encoding='utf-8').read()
    files = [f for f in argv[1:] if os.path.isfile(f) or print(f'skip (not found): {f}', file=sys.stderr)]
    proj = project_name()
    extra('start')
    url = webhook(proj)
    if not url:
        print(f'no webhook for project {proj!r}', file=sys.stderr); return 0
    body = body.strip()
    # Title = first line if it is a markdown heading; promoted to the largest heading (#).
    first, _, rest = body.partition('\n')
    if first.startswith('#'):
        title, body = first.lstrip('#').strip(), rest.strip()
    else:
        title = 'Claude Code 通知'
    bar = next((b for k, b in BARS if k in title), '⬛') * 12
    head = f'{SEP}\n{bar}\n# {title}\n🕒 `{datetime.now():%Y-%m-%d %H:%M}`｜{proj}\n\n'
    if q:
        head += '💬 **你的問題**\n' + '\n'.join('> ' + l for l in q.strip().split('\n')) + '\n\n'
    text = head + body + extra('footer') + f'\n{bar}\n{SEP}'
    chunks = split(text)
    if len(chunks) > 1:
        n = len(chunks)
        chunks = [(c if i == 1 else f'{bar}\n### （續 {i}/{n}）{title}\n' + c) + ('' if i == n else f'\n`（{i}/{n}，下一則繼續）`')
                  for i, c in enumerate(chunks, 1)]
    for i, c in enumerate(chunks):
        st = post(url, c, files if i == len(chunks) - 1 else [])
        print(st, flush=True)
        if i < len(chunks) - 1:
            time.sleep(0.6)
    extra('finish', post, proj, title)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
