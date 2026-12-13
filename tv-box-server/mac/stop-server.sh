#!/bin/bash
# 停止占用指定端口的配置服务（默认 8000）
#
# 之所以单独成脚本：python3 -m http.server 有时对普通 kill（SIGTERM）
# 不响应，需要退化成 SIGKILL，手工查 pid 很容易搞错进程。

set -u
PORT="${1:-8000}"

PIDS=$(lsof -nP -t -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null)

if [ -z "$PIDS" ]; then
  echo "端口 $PORT 没有进程在监听，无需停止。"
  exit 0
fi

for pid in $PIDS; do
  echo "停止 pid=${pid} (端口 ${PORT})..."
  kill "$pid" 2>/dev/null
done

sleep 1

# 仍未退出就强制结束
REST=$(lsof -nP -t -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null)
if [ -n "$REST" ]; then
  echo "普通终止无效，改用 SIGKILL..."
  for pid in $REST; do kill -9 "$pid" 2>/dev/null; done
  sleep 1
fi

if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "停止失败，端口 $PORT 仍被占用："
  lsof -nP -iTCP:"$PORT" -sTCP:LISTEN
  exit 1
fi

echo "已停止，端口 $PORT 已释放。"
