#!/usr/bin/env bash
# 每 INTERVAL 秒（預設 20 分鐘）發一張進度卡片到 Discord（不用 Claude 的用量，純 shell）。
# 用法：progress-heartbeat.sh start | stop | status
# Claude 跑長工作時把目前進度寫進 ~/.claude/progress/current.md；
# 檔案存在才發；工作結束 Claude 刪掉檔案（或 stop）就不再發。
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
DIR="$HOME/.claude/progress"; CUR="$DIR/current.md"; PID="$DIR/heartbeat.pid"
ROOT="${PROGRESS_ROOT:-$PWD}"; INTERVAL=${INTERVAL:-1200}
case "$1" in
  start)
    if [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null; then echo "already running $(cat "$PID")"; exit 0; fi
    ( cd "$ROOT" || exit 1
      while :; do
        sleep "$INTERVAL"
        [ -f "$CUR" ] || continue
        age=$(( $(date +%s) - $(stat -c %Y "$CUR") ))
        body=$(cat "$CUR")
        DISCORD_WEBHOOK_FILE=_progress.txt bash "$HERE/notify-discord.sh" "## 🔄 【進度】每 $((INTERVAL/60)) 分鐘自動回報
${body}

> 這份進度 $((age/60)) 分鐘前更新" >/dev/null 2>&1
      done ) &
    echo $! > "$PID"; echo "started $!" ;;
  stop) [ -f "$PID" ] && kill "$(cat "$PID")" 2>/dev/null; rm -f "$PID"; echo stopped ;;
  status) if [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null; then echo "running $(cat "$PID")"; else echo "not running"; fi
          [ -f "$CUR" ] && echo "current.md exists" || echo "no current.md (no task)";;
  *) echo "usage: $0 start|stop|status" ;;
esac
