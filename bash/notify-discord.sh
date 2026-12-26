#!/usr/bin/env bash
# Usage: notify-discord.sh [-q "user's original question"] "message (Discord markdown)" [file ...]
# Real work is in notify_discord.py in the folder python (adds ====== separators, timestamp, question, splits >2000 chars).
qargs=(); tmpq=""
if [ "$1" = "-q" ]; then tmpq=$(mktemp); printf '%s' "$2" > "$tmpq"; qargs=(--qfile "$(cygpath -w "$tmpq")"); shift 2; fi
msg=${1:-"Claude Code 工作完成"}; shift
files=(); for f in "$@"; do files+=("$(cygpath -w "$f")"); done
printf '%s' "$msg" | PYTHONUTF8=1 python -I "$(cygpath -w "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../python/notify_discord.py")" "${qargs[@]}" - "${files[@]}"
[ -n "$tmpq" ] && rm -f "$tmpq"
exit 0
