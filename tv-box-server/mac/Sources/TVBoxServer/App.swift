import SwiftUI

@main
struct TVBoxServerApp: App {
    @StateObject private var model: ServerModel

    init() {
        let serverModel = ServerModel()
        _model = StateObject(wrappedValue: serverModel)
        if CommandLine.arguments.contains("--serve") {
            DispatchQueue.main.async { serverModel.start() }
        }
    }

    var body: some Scene {
        MenuBarExtra("TVBoxServer", systemImage: model.isRunning ? "server.rack" : "server.rack" ) {
            MenuBarView(model: model)
        }
        .menuBarExtraStyle(.window)

        Window("TVBoxServer", id: "main") {
            MainView(model: model)
                .frame(minWidth: 760, minHeight: 540)
        }
        .defaultSize(width: 900, height: 620)
    }
}

struct MenuBarView: View {
    @ObservedObject var model: ServerModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(model.isRunning ? "服务运行中" : "服务已停止", systemImage: model.isRunning ? "checkmark.circle.fill" : "pause.circle")
                .foregroundStyle(model.isRunning ? .green : .secondary)
            if let url = model.configURL { Text(url.absoluteString).font(.caption).textSelection(.enabled) }
            Divider()
            Button(model.isRunning ? "停止服务" : "启动服务") { model.toggle() }
            Button("复制配置地址") { model.copyURL() }.disabled(model.configURL == nil)
            Button("打开控制台") { openWindow(id: "main") }
            Divider()
            Button("退出 TVBoxServer") { NSApplication.shared.terminate(nil) }
        }.padding(14).frame(width: 320)
    }
}

struct MainView: View {
    @ObservedObject var model: ServerModel
    @State private var selection = "总览"
    private let sections = ["总览", "配置", "网络", "日志"]

    var body: some View {
        NavigationSplitView {
            List(sections, id: \.self, selection: $selection) { item in
                Label(item, systemImage: icon(item)).tag(item)
            }
            .navigationTitle("TVBoxServer")
        } detail: {
            Group {
                switch selection {
                case "配置": ConfigurationView(model: model)
                case "网络": NetworkView(model: model)
                case "日志": LogView(model: model)
                default: OverviewView(model: model)
                }
            }.padding(28).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func icon(_ name: String) -> String {
        switch name { case "配置": "doc.text"; case "网络": "wifi"; case "日志": "list.bullet.rectangle"; default: "rectangle.3.group" }
    }
}

struct OverviewView: View {
    @ObservedObject var model: ServerModel
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("服务总览").font(.largeTitle.bold())
                    Text(model.isRunning ? "电视可以通过局域网加载配置。" : "启动服务后，电视即可加载本机配置。").foregroundStyle(.secondary)
                }
                Spacer()
                Button(model.isRunning ? "停止服务" : "启动服务") { model.toggle() }.buttonStyle(.borderedProminent)
            }
            HStack(spacing: 14) {
                StatusCard(title: "服务", value: model.isRunning ? "运行中" : "已停止", detail: "HTTP · 端口 \(model.port)", icon: "server.rack")
                StatusCard(title: "局域网地址", value: model.localIP, detail: model.interfaceName, icon: "wifi")
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("电视配置地址").font(.headline)
                HStack {
                    Text(model.configURL?.absoluteString ?? "服务启动后生成").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                    Spacer()
                    Button("复制") { model.copyURL() }.disabled(model.configURL == nil)
                }.padding(14).background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                Text("在 TVBox 设置中填入此地址，然后重新加载配置。").font(.caption).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("诊断").font(.headline)
                Label(model.configExists ? "config.json 已就绪" : "缺少 config.json", systemImage: model.configExists ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                Label("资源目录：\(model.dataDirectory.path)", systemImage: "folder").font(.caption).textSelection(.enabled)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
            Spacer()
        }
    }
}

struct StatusCard: View {
    let title: String; let value: String; let detail: String; let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold())
            Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ConfigurationView: View {
    @ObservedObject var model: ServerModel
    var body: some View {
        Form {
            Section("服务资源") {
                LabeledContent("资源目录", value: model.dataDirectory.path).textSelection(.enabled)
                LabeledContent("配置文件", value: model.configExists ? "config.json" : "未找到")
                Button("在 Finder 中显示") { NSWorkspace.shared.activateFileViewerSelecting([model.serveDirectory]) }
            }
            Section("默认内容") { Text("首次运行时，应用会将当前 TVBox 配置、直播列表及 JS 资源复制到用户数据目录。你可以直接编辑这些文件，应用更新不会覆盖已有内容。") }
            Section("后续扩展") { Text("配置导入导出、多个配置档案和直播源管理将基于独立资源目录扩展。") }
        }.formStyle(.grouped).navigationTitle("配置")
    }
}

struct NetworkView: View {
    @ObservedObject var model: ServerModel
    var body: some View {
        Form {
            Section("监听设置") {
                LabeledContent("绑定方式", value: "默认路由网卡 · 自动")
                LabeledContent("网络接口", value: model.interfaceName)
                Stepper("HTTP 端口：\(model.port)", value: $model.port, in: 1024...65535).onChange(of: model.port) { _ in model.portChanged() }
            }
            Section("连接") {
                LabeledContent("本机 IPv4", value: model.localIP)
                LabeledContent("配置 URL", value: model.configURL?.absoluteString ?? "服务未运行").textSelection(.enabled)
                Text("自动选择当前默认路由对应的网卡，适用于 Wi-Fi 接口名称变化的情况。电视需与本机处于同一局域网。")
            }
        }.formStyle(.grouped).navigationTitle("网络")
    }
}

struct LogView: View {
    @ObservedObject var model: ServerModel
    var body: some View {
        VStack(alignment: .leading) {
            HStack { Text("访问日志").font(.largeTitle.bold()); Spacer(); Button("清空") { model.clearLogs() } }
            Text("最近请求与服务事件").foregroundStyle(.secondary)
            List(model.logs.reversed(), id: \.self) { Text($0).font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
        }.navigationTitle("日志")
    }
}
