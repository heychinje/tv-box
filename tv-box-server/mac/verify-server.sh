#!/bin/bash
# 一键自检：服务是否在跑、配置能否访问、电视是否连得上
#
# 用法：./verify-server.sh [端口]

set -u
PORT="${1:-8000}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

ADB="$HOME/android-dev/sdk/platform-tools/adb"
[ -x "$ADB" ] || ADB="$(command -v adb 2>/dev/null || true)"

line() { printf '%s\n' "--------------------------------------------------------"; }

line
echo "1) 服务进程"
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "   [OK] 端口 $PORT 正在监听"
  lsof -nP -iTCP:"$PORT" -sTCP:LISTEN | awk 'NR==2{print "        " $1 "  pid=" $2 "  " $9}'
else
  echo "   [NG] 端口 $PORT 没有进程监听 —— 执行 ./start-server.sh $PORT"
fi

line
echo "2) 本机地址"
default_if=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
IP=$(ipconfig getifaddr "${default_if:-en0}" 2>/dev/null)
echo "   默认路由网卡: ${default_if:-未知}"
echo "   本机 IP     : ${IP:-未取到}"
[ -n "${IP:-}" ] && echo "   电视端应填  : http://$IP:$PORT/config.json"

line
echo "3) 配置端点（本机自测）"
if [ -n "${IP:-}" ]; then
  for p in config.json list.txt jar/fan.txt; do
    code=$(curl -s -o /dev/null -m 5 -w '%{http_code}' "http://$IP:$PORT/$p" 2>/dev/null)
    size=$(curl -s -o /dev/null -m 5 -w '%{size_download}' "http://$IP:$PORT/$p" 2>/dev/null)
    if [ "$code" = "200" ]; then
      echo "   [OK] /$p  HTTP $code  ${size}B"
    else
      echo "   [NG] /$p  HTTP ${code:-超时}"
    fi
  done
else
  echo "   跳过（未取到 IP）"
fi

line
echo "4) 电视连接（adb）"
if [ -z "${ADB:-}" ]; then
  echo "   [--] 未找到 adb，跳过"
else
  # 已知设备直连
  if $ADB devices 2>/dev/null | grep -q "device$"; then
    echo "   [OK] 已连接设备："
    $ADB devices 2>/dev/null | awk 'NR>1 && $2=="device"{print "        " $1}'
  else
    echo "   [NG] 没有已连接的设备，扫描网段 5555 端口..."
    python3 "$SCRIPT_DIR/tools/find-tv-adb.py" 2>/dev/null || echo "        扫描脚本不可用"
  fi
fi

line
echo "5) 最近的服务端请求（有电视 IP 出现说明链路通）"
if [ -f /tmp/tvbox-server.log ]; then
  tail -5 /tmp/tvbox-server.log
else
  echo "   /tmp/tvbox-server.log 不存在（可能不是用 LaunchAgent/nohup 方式启动的）"
fi
line
