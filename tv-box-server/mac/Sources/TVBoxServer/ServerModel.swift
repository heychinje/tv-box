import AppKit
import Foundation
import Network

@MainActor
final class ServerModel: ObservableObject {
    @Published var isRunning = false
    @Published var port: Int = UserDefaults.standard.integer(forKey: "httpPort") == 0 ? 8000 : UserDefaults.standard.integer(forKey: "httpPort")
    @Published private(set) var localIP = "检测中…"
    @Published private(set) var interfaceName = "自动选择"
    @Published private(set) var logs: [String] = []
    let dataDirectory: URL
    var serveDirectory: URL { dataDirectory.appendingPathComponent("serve", isDirectory: true) }
    var configExists: Bool { FileManager.default.fileExists(atPath: serveDirectory.appendingPathComponent("config.json").path) }
    var configURL: URL? { guard isRunning, let ip = IPv4Address(localIP) else { return nil }; return URL(string: "http://\(ip):\(port)/config.json") }
    private var listener: NWListener?

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        dataDirectory = base.appendingPathComponent("TVBoxServer", isDirectory: true)
        do { try Self.installDefaults(at: serveDirectory) } catch { append("初始化资源失败：\(error.localizedDescription)") }
        refreshNetwork()
        append("TVBoxServer 已就绪")
    }

    func toggle() { isRunning ? stop() : start() }
    func portChanged() {
        UserDefaults.standard.set(port, forKey: "httpPort")
        if isRunning { stop(); start() }
    }
    func start() {
        guard !isRunning else { return }
        refreshNetwork()
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(port)) else { append("端口无效"); return }
        do {
            let newListener = try NWListener(using: .tcp, on: nwPort)
            newListener.service = NWListener.Service(
                name: "TVBoxServer",
                type: "_tvboxserver._tcp",
                domain: nil,
                txtRecord: NWTXTRecord(["path": "config.json"])
            )
            newListener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in self?.handle(connection) }
            }
            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    switch state {
                    case .ready: self?.isRunning = true; self?.append("HTTP 服务已启动，端口 \(self?.port ?? 0)")
                    case .failed(let error): self?.isRunning = false; self?.append("服务启动失败：\(error.localizedDescription)"); self?.listener?.cancel(); self?.listener = nil
                    default: break
                    }
                }
            }
            listener = newListener
            newListener.start(queue: .global(qos: .userInitiated))
        } catch { append("无法监听端口 \(port)：\(error.localizedDescription)") }
    }
    func stop() {
        listener?.cancel(); listener = nil; isRunning = false; append("HTTP 服务已停止")
    }
    func copyURL() { if let url = configURL { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(url.absoluteString, forType: .string); append("已复制配置地址") } }
    func clearLogs() { logs.removeAll() }

    private func handle(_ connection: NWConnection) {
        let rootDirectory = serveDirectory.standardizedFileURL
        connection.start(queue: .global(qos: .utility))
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, _, _ in
            guard let data, !data.isEmpty else { connection.cancel(); return }
            let request = String(decoding: data, as: UTF8.self)
            let firstLine = request.components(separatedBy: "\r\n").first ?? ""
            let pieces = firstLine.split(separator: " ")
            let method = pieces.first.map(String.init) ?? "GET"
            let rawPath = pieces.dropFirst().first.map(String.init) ?? "/"
            let path = String(rawPath.split(separator: "?", maxSplits: 1).first ?? "/")
            let safePath = path.removingPercentEncoding ?? path
            let root = rootDirectory
            let file = root.appendingPathComponent(String(safePath.drop(while: { $0 == "/" }))).standardizedFileURL
            var status = "200 OK", body = Data(), type = "application/octet-stream"
            if method != "GET" && method != "HEAD" { status = "405 Method Not Allowed" }
            else if file.path.hasPrefix(root.path + "/"), let contents = try? Data(contentsOf: file) {
                body = contents
                switch file.pathExtension.lowercased() {
                case "json": type = "application/json; charset=utf-8"
                case "txt", "js": type = "text/plain; charset=utf-8"
                case "html": type = "text/html; charset=utf-8"
                default: break
                }
            } else { status = "404 Not Found"; body = Data("Not Found".utf8); type = "text/plain; charset=utf-8" }
            let contentLength = body.count
            if method == "HEAD" { body = Data() }
            let header = "HTTP/1.1 \(status)\r\nContent-Length: \(contentLength)\r\nContent-Type: \(type)\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n\r\n"
            var response = Data(header.utf8); response.append(body)
            connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
            Task { @MainActor in self?.append("\(status)  \(method) \(safePath)") }
        }
    }

    private func refreshNetwork() {
        let process = Process(); process.executableURL = URL(fileURLWithPath: "/sbin/route"); process.arguments = ["-n", "get", "default"]
        let pipe = Pipe(); process.standardOutput = pipe
        do {
            try process.run(); let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""; process.waitUntilExit()
            let iface = output.split(separator: "\n").first(where: { $0.contains("interface:") })?.split(separator: ":").last.map { $0.trimmingCharacters(in: .whitespaces) }
            if let iface { interfaceName = iface }
        } catch { interfaceName = "未知" }
        var address: String?
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&interfaces) == 0, let first = interfaces {
            for item in sequence(first: first, next: { $0.pointee.ifa_next }) {
                let entry = item.pointee
                guard let name = entry.ifa_name, String(cString: name) == interfaceName, let addr = entry.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) else { continue }
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 { address = String(cString: host) }
            }
            freeifaddrs(interfaces)
        }
        localIP = address ?? "未连接"
    }
    private func append(_ text: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logs.append("[\(stamp)] \(text)"); if logs.count > 500 { logs.removeFirst(logs.count - 500) }
    }
    private static func installDefaults(at destination: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard !fm.fileExists(atPath: destination.path), let bundled = Bundle.module.resourceURL?.appendingPathComponent("DefaultServe") else { return }
        try fm.copyItem(at: bundled, to: destination)
    }
}
