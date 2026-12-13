# 旧版 README（归档快照）

本文保留重组前的说明；路径和启动入口可能已过时。请优先阅读 [`tv-box/README.md`](../../README.md) 与 [`doc/README.md`](../README.md)。

---

# tvbox-server —— TVBox 服务端资料包

一套在本机 Mac mini 上跑起来的 TVBox 后端：把 `heychinje/tvbox` 的配置（含 86 个点播站点、直播源）镜像到局域网，电视端的 TVBox 只认一个地址 `http://<本机IP>:8000/config.json`，从此不依赖 GitHub 的连通性。

同时打包了从源码编译出的 APK、编译环境说明、直播源分片级校验工具，以及排障时踩过的所有坑。

## 目录结构

```
tvbox-server/
├── README.md                      # 本文档：总览 / 快速开始 / 排障
├── start-server.sh                # 启动配置镜像服务（自动识别网卡、检查端口占用）
├── stop-server.sh                 # 停止服务（SIGTERM 不退则 SIGKILL）
├── verify-server.sh               # 一键自检：服务 / 地址 / 端点 / 电视连接
├── serve/                         # ★ 配置镜像根目录（36 个文件，2.1M）
│   ├── config.json                #   电视端要填的就是 .../config.json
│   ├── list.txt                   #   直播频道表，55 个频道（浙江 14 / 卫视 9 / 地方台 32）
│   ├── jar/fan.txt                #   spider 主程序（1.4M，TVBox 核心解析引擎）
│   ├── js/*.js                    #   33 个 JS 站点规则
│   ├── json/alist.json            #   alist 站点数据
│   └── lib/drpy2.min.js           #   drpy 运行时
├── apk/TVBox_debug-java.apk       # 从 TVBoxOS 源码编译的成品（38M，java flavor）
├── docs/
│   ├── 构建与部署说明.md           # 工具链、编译、部署、App 内改配置的完整记录
│   └── 直播源说明.md               # 55 个频道的来源、可用性依据、失效源清单
├── tools/
│   ├── check-live-stream.py       # 直播源分片级校验（判断"真能播"）
│   └── find-tv-adb.py             # 扫网段找电视 adb 端口（电视 IP 会变）
├── screenshots/                   # 7 张验收截图（含资料包自检后的电视首页）
└── optional/
    └── com.tvbox.configserver.plist  # LaunchAgent 模板：登录自启 + 挂了自动拉起（默认不装）
```

## 快速开始

1. 起服务：

```bash
cd ~/Desktop/tvbox-server
./start-server.sh
```

屏幕会打印本机 IP 和电视端该填的地址，例如：

```
本机网卡 : en1
配置地址 : http://192.168.2.105:8000/config.json
```

2. 电视上填地址：TVBox 首页 →「设置」→「配置地址」→ 输入框里填上面那串 `http://.../config.json` →「确定」→ 重启 App。

3. 自检（服务端和电视都正常时，这一步全 OK）：

```bash
./verify-server.sh
```

## 已验证

这套文件不是"打包完就交"，是从本目录实际起服务跑通的：

- `./start-server.sh 8000` 从本目录启动，`config.json` / `list.txt` / `jar/fan.txt` 均 HTTP 200；
- 电视（`192.168.2.109`）重开 App 后主动拉取 `config.json`，首页海报墙完整加载；
- 端口 8000 现在跑的就是本目录，可以随时 `./verify-server.sh` 复核。

## 工作原理

```
Mac mini (192.168.2.105:8000)
   serve/config.json ──┬─ ./jar/fan.txt   spider，负责解析各站点
                       ├─ ./js/*.js      JS 站点规则
                       └─ ./list.txt     直播频道表
                              │
                              │  局域网 HTTP（不经过公网）
                              ▼
                   电视 TVBox  http://192.168.2.105:8000/config.json
```

**为什么必须本地镜像**：`config.json` 里的爬虫和大部分资源都是**相对路径**（`./jar/fan.txt`、`./js/xxx.js`、`./list.txt`），相对的是"配置文件 URL 的 base"。电视直接拉 `raw.githubusercontent.com` 在国内经常超时/被 reset，配置加载不出来就是一片空白。把整份配置搬到局域网后，电视只跟 Mac 通信，稳定性完全不同。

**服务本体就是一条命令**：`python3 -m http.server 8000 --bind <本机IP>`，工作目录 `serve/`。没有数据库、没有依赖，坏处是它不会开机自启——这就是下面第 1 个坑的由来。

## 日常运维

```bash
./start-server.sh                 # 启动（默认 8000，可传端口：./start-server.sh 8080）
./start-server.sh > /tmp/tvbox-server.log 2>&1 &   # 后台启动并留日志
./stop-server.sh                  # 停止
./stop-server.sh 8080             # 停指定端口
./verify-server.sh                # 自检
tail -f /tmp/tvbox-server.log     # 看谁在请求（出现电视 IP 说明链路通）
```

想让它**开机自启、崩了自动拉起**，用 `optional/` 里的 LaunchAgent：

```bash
cp optional/com.tvbox.configserver.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.tvbox.configserver.plist
launchctl list | grep tvbox        # 第二列是 pid，说明在跑
tail -f /tmp/tvbox-server.log
```

⚠️ Desktop 是 macOS 受保护目录，launchd 拉起桌面里的脚本可能被 TCC 拦。若 `launchctl list` 显示在跑但端口没监听，把整个目录移到 `~/tvbox-server` 后同步修改 plist 里的路径。

## 故障排查

按症状查，全是实际踩过的：

**1. 电视上一片空白 / 提示配置加载失败**
先确认服务在不在。**这是最高频原因**：`python3 -m http.server` 是普通用户进程，没有开机项，系统更新或重启后就被清掉了（本机 2026-12 系统更新后正是这个情况）。
```bash
lsof -nP -iTCP:8000 -sTCP:LISTEN   # 没输出 = 服务没起
./start-server.sh
```
再让电视重载配置：App →「设置」→ 确认配置地址 → 强制停止后重开 App。

**2. 服务明明起了，电视还是打不开**
先看地址对不对——**本机网卡名会变**。系统更新后 Wi-Fi 从 `en0` 变成 `en1`，写死 `ipconfig getifaddr en0` 会取到空值，服务就 bind 到了错的地方。`start-server.sh` 已经改成跟随默认路由取网卡，`verify-server.sh` 会打印当前网卡和 IP。核对电视里填的 IP 与脚本打印的一致。

**3. adb 连不上电视（Operation timed out）**
电视走 DHCP，IP 会变（`.110` → `.109` 这么变过）。ping 通也不代表 adb 端口通，RTT 抖动到 1.9s 时 `adb connect` 一样超时。别猜，直接扫：
```bash
python3 tools/find-tv-adb.py 192.168.2 --connect
```

**4. 直播间显示频道名和 EPG，画面一直转圈**
不是 App 的问题，是那个源不通。可能是移动 CDN 超时（`ottrrs.hl.chinamobile.com`）、空壳镜像（m3u8 首页 200 但变体 404）、或分片"提前发布"导致播放器反复重连。用校验工具筛：
```bash
python3 tools/check-live-stream.py serve/list.txt
```
替换 `serve/list.txt` 里失效的行即可，不用重编 APK。

**5. 直播只剩一个"测试频道"**
`list.txt` 缺失或被改了。检查 `serve/list.txt` 是否存在、`config.json` 里直播项的 `url` 是否指向 `./list.txt`。

**6. 点播搜索有结果，点开报错**
spider 的 md5 对不上时，TVBox 会拒绝加载 `fan.txt`。核对 `config.json` 里 `spider` 字段的 md5 与 `serve/jar/fan.txt` 实际 md5 一致：
```bash
md5 -q serve/jar/fan.txt      # 应为 76e9565340e6d28c363b914ca2d506ed
```

**7. 用 adb 往电视输入配置地址，变成了全角乱码**
小米电视默认输入法是搜狗（`com.sohu.inputmethod.sogou.tv`），`adb shell input text` 会被它转成全角标点，URL 直接失效。绕过办法：临时禁用输入法 → 输入 → 再启用，完整坐标流程见 `docs/构建与部署说明.md`。最省事的还是用遥控器手输。

**8. 防火墙**
确认过 `Firewall is disabled`，不是原因。若你开过防火墙，需要放行 python3 的入站连接。

## 直播源现状

`serve/list.txt` 里 55 个频道是**逐个下载分片验证过**的，不是从网上抄的清单：

- **浙江（14 个）**：全走 `ali-m-l.cztv.com`，阿里系 CDN，稳定、起播快，频道 1 是浙江卫视国际（实测 6MB/s+）。
- **卫视（9 个）**：湖南 / 安徽 / 辽宁 / 四川 / 广东 / 河北等。
- **地方台（32 个）**：上虞、绍兴等地方台。

**没有央视（CCTV2–CCTV17）**：移动 CDN 在非移动网络下不通，境内镜像多是空壳，`cdn4.skygo.mn` 返回 403，北邮的源全线失效。东方/北京/江苏/深圳卫视同样没找到可播源。这是当前清单最大的缺口，详见 `docs/直播源说明.md`。

**会过期的**：湖南卫视那条 URL 带超长 base64 票据，属于点播式票据，过期后需要重新抓。

## 重新编译 / 升级 APK

源码工程在 `~/Doubao/chats/2026-11-14/new-chat-1/TVBoxOS`（不在本资料包内，430M）。工具链装在 `~/android-dev`，`~/.android_env.sh` 已让 zsh/bash 全局可用 `java` / `adb` / `gradle` / `sdkmanager`。

```bash
cd ~/Doubao/chats/2026-11-14/new-chat-1/TVBoxOS
gradle assembleJavaDebug        # 走 java flavor，已含 quickjs，可跑 jar/drpy 站点
adb connect 192.168.2.109:5555
adb install -r app/build/outputs/apk/java/debug/TVBox_debug-java.apk
```

两个必须知道的点：
- 走 **java flavor**。python flavor 依赖 `com.chaquo.python`，且 `pyramid/build.gradle` 里写死了 Windows 的 Python 路径，Mac 上跑不通。
- `app/build.gradle` 里加了一行 `annotationProcessor 'org.xerial:sqlite-jdbc:3.46.1.3'`，否则 Apple Silicon 上 Room 注解处理器报 `No native library is found ... os.arch=aarch64`。这是对源码唯一的改动。

完整环境搭建过程（JDK/SDK/Gradle 版本选择的坑）见 `docs/构建与部署说明.md`。

## 已知限制

1. 无央视、无东方/北京/江苏/深圳卫视（缺可用源）。
2. 湖南卫视票据会过期。
3. 服务无开机自启（除非装上 `optional/` 的 LaunchAgent）。
4. 依赖本机 DHCP 地址稳定；若路由器重新分配 IP，电视端配置地址要跟着改。建议在路由器上给 Mac 做静态绑定。
5. `serve/` 是从上游 `heychinje/tvbox` 的 `0821.json` 派生的快照，上游更新不会自动同步。

## 版本

- 2026-11：首次部署。TVBoxOS 编译部署、0821 配置镜像、直播源换成 55 频道验证版、全局 Java/adb 环境。
- 2026-12：系统更新后电视白屏，定位为配置服务未自启（且网卡 en0→en1、电视 IP 变更），已修并补充脚本与文档。
