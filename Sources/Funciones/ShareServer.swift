import Darwin
import Foundation
import Network

/// Servidor HTTP local para la transferencia de archivos por Wi-Fi.
/// Sirve el directorio compartido de JARVIS con autenticación básica por PIN.
/// Implementado con `Network.framework`: no se enlaza ningún socket manual.
final class ShareServer {
    private let root: URL
    private let queue = DispatchQueue(label: "jarvis.share.server")
    private var listener: NWListener?
    private(set) var port: Int = 0
    private(set) var pin: String = ""
    private(set) var downloads: Int = 0
    private(set) var uploads: Int = 0
    var onEvent: ((String) -> Void)?

    init(root: URL) {
        self.root = root
    }

    /// Arranca el servidor en el primer puerto libre entre 8080 y 8099.
    func start() throws -> Int {
        stop()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let generated = ShareServer.randomPIN()
        pin = generated
        guard let candidate = ShareServer.firstFreePort() else {
            throw ShareServerError.noPort
        }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        let listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: UInt16(candidate))!)
        listener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.onEvent?("Servidor listo en el puerto \(self.port)")
            case .failed(let error):
                self.onEvent?("Servidor detenido: \(error.localizedDescription)")
                self.listener?.cancel()
                self.listener = nil
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }
        listener.start(queue: queue)
        self.listener = listener
        self.port = candidate
        return candidate
    }

    func stop() {
        listener?.cancel()
        listener = nil
        port = 0
        pin = ""
    }

    static func randomPIN() -> String {
        var code = Int.random(in: 100000...999999)
        if code < 0 { code = 123456 }
        return String(code)
    }

    private static func firstFreePort() -> Int? {
        for candidate in 8080...8099 {
            if isPortFree(candidate) { return candidate }
        }
        return nil
    }

    private static func isPortFree(_ candidate: Int) -> Bool {
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = in_port_t(UInt16(candidate).bigEndian)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        if descriptor < 0 { return false }
        defer { close(descriptor) }
        let size = socklen_t(MemoryLayout<sockaddr_in>.size)
        let result = withUnsafePointer(to: &address) { pointer -> Int32 in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                bind(descriptor, socketAddress, size)
            }
        }
        return result == 0
    }

    static func localIPv4Address() -> String? {
        var address: String?
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let first = interfaces else { return nil }
        defer { freeifaddrs(first) }
        var pointer = first
        while true {
            let interface = pointer.pointee
            if let addressPointer = interface.ifa_addr,
               addressPointer.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let result = getnameinfo(
                        addressPointer,
                        socklen_t(addressPointer.pointee.sa_len),
                        &hostname,
                        socklen_t(hostname.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    if result == 0 {
                        address = String(cString: hostname)
                        break
                    }
                }
            }
            guard let next = interface.ifa_next else { break }
            pointer = next
        }
        return address
    }

    // MARK: - Conexiones

    private func handle(_ connection: NWConnection) {
        connection.stateUpdateHandler = { state in
            if case .failed = state { connection.cancel() }
        }
        connection.start(queue: queue)
        receive(on: connection, accumulated: Data())
    }

    private func receive(on connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] chunk, _, isComplete, error in
            guard let self else { return }
            if let error {
                self.onEvent?("Conexión cerrada: \(error.localizedDescription)")
                connection.cancel()
                return
            }
            var buffer = accumulated
            if let chunk { buffer.append(chunk) }
            if buffer.count > 96 * 1024 * 1024 {
                self.respond(connection, status: 413, reason: "Payload Too Large", body: Data("Archivo demasiado grande".utf8))
                return
            }
            if let request = self.parse(buffer) {
                self.route(request, on: connection)
                return
            }
            if isComplete {
                connection.cancel()
                return
            }
            self.receive(on: connection, accumulated: buffer)
        }
    }

    private struct Request {
        let method: String
        let path: String
        let headers: [String: String]
        let body: Data
    }

    private func parse(_ buffer: Data) -> Request? {
        let separator = Data("\r\n\r\n".utf8)
        guard let range = buffer.range(of: separator) else { return nil }
        let headerData = buffer.subdata(in: 0..<range.lowerBound)
        let bodyStart = range.upperBound
        guard let headerText = String(data: headerData, encoding: .utf8) else { return nil }
        let lines = headerText.components(separatedBy: "\r\n")
        guard let first = lines.first else { return nil }
        let parts = first.components(separatedBy: " ")
        guard parts.count >= 2 else { return nil }
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let index = line.firstIndex(of: ":") else { continue }
            let key = String(line[line.startIndex..<index]).trimmingCharacters(in: .whitespaces).lowercased()
            let value = String(line[line.index(after: index)...]).trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        let contentLength = Int(headers["content-length"] ?? "0") ?? 0
        let available = buffer.count - bodyStart
        if available < contentLength { return nil }
        let body = buffer.subdata(in: bodyStart..<(bodyStart + contentLength))
        return Request(method: parts[0], path: parts[1], headers: headers, body: body)
    }

    private func route(_ request: Request, on connection: NWConnection) {
        guard authorized(request) else {
            respond(
                connection,
                status: 401,
                reason: "Unauthorized",
                body: Data("PIN requerido".utf8),
                extraHeaders: ["WWW-Authenticate: Basic realm=\"JARVIS\""]
            )
            return
        }
        let rawPath = request.path.components(separatedBy: "?").first ?? "/"
        let decoded = rawPath.removingPercentEncoding ?? rawPath
        if request.method == "GET" {
            if decoded == "/" || decoded == "" {
                respond(connection, status: 200, reason: "OK", body: Data(htmlListing().utf8), contentType: "text/html; charset=utf-8")
                return
            }
            let relative = decoded.hasPrefix("/") ? String(decoded.dropFirst()) : decoded
            guard let fileURL = safeURL(relative), FileManager.default.fileExists(atPath: fileURL.path) else {
                respond(connection, status: 404, reason: "Not Found", body: Data("No existe".utf8))
                return
            }
            guard let data = try? Data(contentsOf: fileURL) else {
                respond(connection, status: 500, reason: "Read Error", body: Data("No se pudo leer".utf8))
                return
            }
            downloads += 1
            onEvent?("Descarga: \(relative)")
            respond(
                connection,
                status: 200,
                reason: "OK",
                body: data,
                contentType: "application/octet-stream",
                extraHeaders: ["Content-Disposition: attachment; filename=\"\(fileURL.lastPathComponent)\""]
            )
            return
        }
        if request.method == "PUT" || request.method == "POST" {
            let relative = decoded.hasPrefix("/") ? String(decoded.dropFirst()) : decoded
            guard !relative.isEmpty, let fileURL = safeURL(relative) else {
                respond(connection, status: 400, reason: "Bad Request", body: Data("Ruta no válida".utf8))
                return
            }
            do {
                try FileManager.default.createDirectory(
                    at: fileURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try request.body.write(to: fileURL)
                uploads += 1
                onEvent?("Subida: \(relative)")
                respond(connection, status: 201, reason: "Created", body: Data("Guardado".utf8))
            } catch {
                respond(connection, status: 500, reason: "Write Error", body: Data("No se pudo guardar".utf8))
            }
            return
        }
        respond(connection, status: 405, reason: "Method Not Allowed", body: Data("Método no permitido".utf8))
    }

    private func authorized(_ request: Request) -> Bool {
        guard !pin.isEmpty else { return false }
        guard let header = request.headers["authorization"], header.lowercased().hasPrefix("basic ") else { return false }
        let base64 = String(header.dropFirst(6))
        guard let data = Data(base64Encoded: base64),
              let credentials = String(data: data, encoding: .utf8) else { return false }
        let parts = credentials.components(separatedBy: ":")
        guard parts.count == 2 else { return false }
        return parts[1] == pin
    }

    private func safeURL(_ relative: String) -> URL? {
        if relative.contains("..") { return nil }
        let candidate = root.appendingPathComponent(relative).standardizedFileURL
        let base = root.standardizedFileURL
        guard candidate.path == base.path || candidate.path.hasPrefix(base.path + "/") else { return nil }
        return candidate
    }

    private func respond(
        _ connection: NWConnection,
        status: Int,
        reason: String,
        body: Data,
        contentType: String = "text/plain; charset=utf-8",
        extraHeaders: [String] = []
    ) {
        var header = "HTTP/1.1 \(status) \(reason)\r\n"
        header += "Content-Type: \(contentType)\r\n"
        header += "Content-Length: \(body.count)\r\n"
        header += "Cache-Control: no-store\r\n"
        for extra in extraHeaders { header += extra + "\r\n" }
        header += "Connection: close\r\n\r\n"
        var payload = Data(header.utf8)
        payload.append(body)
        connection.send(content: payload, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func htmlListing() -> String {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var rows = ""
        for item in contents.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let values = try? item.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            let isDirectory = values?.isDirectory ?? false
            let size = isDirectory ? "—" : Formatting.bytes(Int64(values?.fileSize ?? 0))
            let name = item.lastPathComponent.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? item.lastPathComponent
            rows += "<li><a href=\"/\(name)\">\(item.lastPathComponent)</a> <span>\(size)</span></li>"
        }
        if rows.isEmpty { rows = "<li class=\"empty\">Carpeta vacía</li>" }
        return """
        <!doctype html>
        <html lang="es"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>JARVIS · Transferencia</title>
        <style>
        body{background:#07050a;color:#f6f3f8;font:16px -apple-system,system-ui,sans-serif;margin:0;padding:24px}
        h1{font-size:20px;letter-spacing:.08em;text-transform:uppercase;color:#ff4d5e}
        p{color:#a9a3b4;font-size:13px}
        ul{list-style:none;padding:0;margin-top:18px}
        li{display:flex;justify-content:space-between;background:rgba(255,255,255,.055);border:1px solid rgba(255,255,255,.10);border-radius:14px;padding:14px 16px;margin-bottom:8px}
        li.empty{justify-content:center;color:#8f8899}
        a{color:#f6f3f8;text-decoration:none}
        span{color:#8f8899;font-size:13px}
        </style></head><body>
        <h1>JARVIS · Transferencia Wi-Fi</h1>
        <p>Descarga archivos de la app. Para enviar, usa <code>curl -T archivo http://IP:PUERTO/archivo</code>.</p>
        <ul>\(rows)</ul>
        </body></html>
        """
    }
}

enum ShareServerError: LocalizedError {
    case noPort

    var errorDescription: String? {
        switch self {
        case .noPort:
            return "No hay un puerto libre entre 8080 y 8099."
        }
    }
}
