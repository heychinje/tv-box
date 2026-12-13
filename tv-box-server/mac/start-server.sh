#!/bin/bash
# TVBox 配置镜像服务 —— 给电视端提供 config.json 及其引用的所有资源
#
# 用法：
#   ./start-server.sh            # 默认 8000 端口
#   ./start-server.sh 8080       # 指定端口
#
# 电视端配置地址：http://<本机IP>:<端口>/config.json

set -u

PORT="${1:-8000}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DIR="$SCRIPT_DIR/serve"

# ---------- 前置检查 ----------
if [ ! -f "$DIR/config.json" ]; then
  echo "错误：找不到 $DIR/config.json，配置镜像目录不完整。"
  exit 1
fi

# ---------- 取本机局域网 IP ----------
# 系统更新或切换 Wi-Fi 后网卡名会变（en0 ↔ en1），所以不写死，
# 优先跟随默认路由所在网卡，再兜底遍历。
default_if=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
IP=""
[ -n "${default_if:-}" ] && IP=$(ipconfig getifaddr "$default_if" 2>/dev/null)

if [ -z "$IP" ]; then
  for i in en0 en1 en2 en3; do
    cand=$(ipconfig getifaddr "$i" 2>/dev/null)
    if [ -n "$cand" ]; then IP="$cand"; default_if="$i"; break; fi
  done
fi

if [ -z "$IP" ]; then
  echo "警告：没取到局域网 IP，改用 0.0.0.0 监听（所有网卡）。"
  echo "      服务能起来，但你需要自己确认电视能不能访问本机。"
  IP="0.0.0.0"
fi

# ---------- 端口占用检查 ----------
# 不做这个检查的话，端口被占时 python 会直接报错退出，
# 而电视端只会表现为"打不开"，很难定位。
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "端口 $PORT 已被占用，先停掉占用进程（可执行 ./stop-server.sh）："
  lsof -nP -iTCP:"$PORT" -sTCP:LISTEN
  exit 1
fi

echo "配置目录 : $DIR"
echo "本机网卡 : ${default_if:-未知}"
echo "配置地址 : http://$IP:$PORT/config.json"
echo "停止服务 : Ctrl+C  或  另开终端执行 ./stop-server.sh"
echo "--------------------------------------------------------"

cd "$DIR" || exit 1
exec python3 -m http.server "$PORT" --bind "$IP"
