#!/usr/bin/env python3
"""直播源"分片级"校验：判断一个 HLS 源是否真的能出流。

为什么不能只看 HTTP 200：
  1. 大量"空壳"镜像对 m3u8 首页返回 200 + #EXTM3U，但取变体或分片直接 404；
  2. 有些源的分片是"提前发布"的（列表里已经写了文件名，文件还没生成），
     播放器会不停 404 重连，电视上就表现为"频道名和 EPG 正常、画面一直转圈"。
  所以必须真的下载到 2~3 个分片，且体积/吞吐达标，才算通过。

校验链路：master.m3u8 → 选码率最高的变体 → 从末尾往前取分片（避开提前发布的头部）
通过标准：成功拿到 >=2 个分片，累计 >400KB

用法：
    python3 check-live-stream.py serve/list.txt                # 校验并输出结果
    python3 check-live-stream.py serve/list.txt -o passed.txt   # 通过的写入新文件
    python3 check-live-stream.py serve/list.txt --workers 4     # 降并发（防被限流）
"""

import argparse
import re
import ssl
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

UA = {"User-Agent": "okhttp/3.15"}          # 模拟 TVBox 内置播放器的 UA
CTX = ssl.create_default_context()
CTX.check_hostname = False
CTX.verify_mode = ssl.CERT_NONE              # 部分源证书链不完整

MIN_SEGMENTS = 2
MIN_TOTAL_BYTES = 400_000
MAX_SEG_BYTES = 3_000_000


def fetch(url: str, timeout: float = 8, limit: int | None = None) -> bytes:
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout, context=CTX) as r:
        return r.read(limit) if limit else r.read()


def playlist_uris(text: str, base: str) -> list[str]:
    """取出播放列表里的 URI（跳过 # 注释行）"""
    out = []
    for line in text.splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            out.append(urllib.parse.urljoin(base, line))
    return out


def best_variant(text: str, base: str) -> str | None:
    """从 master 列表里挑 BANDWIDTH 最高的变体"""
    best, best_bw = None, -1
    for block in re.split(r"#EXT-X-STREAM-INF", text)[1:]:
        m = re.search(r"BANDWIDTH=(\d+)", block)
        if not m:
            continue
        uris = playlist_uris(block, base)
        if uris and int(m.group(1)) > best_bw:
            best_bw, best = int(m.group(1)), uris[0]
    return best


def check(url: str) -> tuple[bool, str]:
    try:
        text = fetch(url, 8, 30_000).decode("utf-8", "ignore")
        if "#EXT" not in text:
            return False, "不是 m3u8"

        if "#EXTINF" not in text:                     # master 列表
            variant = best_variant(text, url)
            if not variant:
                return False, "无可用变体"
            url = variant
            text = fetch(url, 8, 60_000).decode("utf-8", "ignore")
            if "#EXTINF" not in text:
                return False, "变体还不是媒体列表"

        segs = playlist_uris(text, url)
        if not segs:
            return False, "没有分片"

        # 从末尾往前试，最多 9 个，凑够 3 个成功就停
        got = total = 0
        t0 = time.time()
        for seg in reversed(segs[-9:]):
            try:
                total += len(fetch(seg, 10, MAX_SEG_BYTES))
                got += 1
            except Exception:
                continue
            if got >= 3:
                break
        elapsed = max(time.time() - t0, 0.001)

        ok = got >= MIN_SEGMENTS and total > MIN_TOTAL_BYTES
        info = f"{got} 个分片 / {total // 1024}KB / {total / elapsed / 1024:.0f}KB/s"
        return ok, info
    except Exception as e:
        return False, f"{type(e).__name__}: {str(e)[:40]}"


def load_channels(path: str) -> list[tuple[str, str]]:
    rows, seen = [], set()
    with open(path, encoding="utf-8", errors="ignore") as f:
        for line in f:
            line = line.strip()
            if not line or "#genre#" in line or "," not in line:
                continue
            name, url = line.rsplit(",", 1)
            if not url.startswith("http") or url in seen:
                continue
            seen.add(url)
            rows.append((name.strip(), url.strip()))
    return rows


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("list", help="频道列表（每行 名称,http://...）")
    ap.add_argument("-o", "--output", help="把通过的频道写入该文件")
    ap.add_argument("--workers", type=int, default=6,
                    help="并发数，默认 6；太高会被 CDN 限流导致误判")
    args = ap.parse_args()

    channels = load_channels(args.list)
    if not channels:
        print(f"{args.list} 里没有解析到频道")
        return 1

    print(f"待校验 {len(channels)} 个源，并发 {args.workers} ...\n")
    passed, failed = [], []
    t0 = time.time()

    with ThreadPoolExecutor(max_workers=args.workers) as ex:
        futures = {ex.submit(check, url): (name, url) for name, url in channels}
        for fut in as_completed(futures):
            name, url = futures[fut]
            ok, info = fut.result()
            flag = "PASS" if ok else "fail"
            print(f"[{flag}] {name[:26]:<26} {info}", flush=True)
            (passed if ok else failed).append((name, url))

    if args.output:
        with open(args.output, "w", encoding="utf-8") as f:
            f.write("\n".join(f"{n},{u}" for n, u in passed) + "\n")
        print(f"\n通过的 {len(passed)} 个已写入 {args.output}")

    print(f"\n完成：通过 {len(passed)} / 共 {len(channels)}，耗时 {time.time() - t0:.0f}s")
    if failed:
        print("未通过：" + "、".join(n for n, _ in failed[:12]) + ("..." if len(failed) > 12 else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
