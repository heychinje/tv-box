#!/usr/bin/env python3
"""扫描局域网网段，找出开了 5555 端口（adb）的设备。

为什么需要它：电视用的是 DHCP，路由器重启或租约到期后 IP 会变
（本机实测就从 192.168.2.110 变成了 192.168.2.109）。写死 IP 的
adb connect 会一直超时，看起来像"电视关机了"，其实只是地址变了。

用法：
    python3 find-tv-adb.py                 # 扫 192.168.2.0/24
    python3 find-tv-adb.py 192.168.1       # 扫指定前三段
    python3 find-tv-adb.py 192.168.2 --connect   # 扫到后直接 adb connect
"""

import socket
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

PORT = 5555
TIMEOUT = 0.6


def probe(ip: str):
    s = socket.socket()
    s.settimeout(TIMEOUT)
    try:
        return ip if s.connect_ex((ip, PORT)) == 0 else None
    except Exception:
        return None
    finally:
        s.close()


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    do_connect = "--connect" in sys.argv

    prefix = args[0] if args else "192.168.2"
    if prefix.count(".") != 2:
        print(f"网段格式应为三段，如 192.168.2，收到：{prefix}")
        return 2

    ips = [f"{prefix}.{i}" for i in range(1, 255)]
    print(f"扫描 {prefix}.1-254 的 {PORT} 端口 ...")

    hits = []
    with ThreadPoolExecutor(max_workers=128) as ex:
        for r in ex.map(probe, ips):
            if r:
                hits.append(r)

    if not hits:
        print("没有找到开放 adb 端口的设备。")
        print("可能原因：电视处于待机、电视上「ADB/网络调试」被关闭、或 TV 与电脑不在同一网段。")
        return 1

    print(f"找到 {len(hits)} 台：")
    for ip in hits:
        print(f"  {ip}:{PORT}")

    if do_connect:
        for ip in hits:
            print(f"\n$ adb connect {ip}:{PORT}")
            subprocess.run(["adb", "connect", f"{ip}:{PORT}"], check=False)

    return 0


if __name__ == "__main__":
    sys.exit(main())
