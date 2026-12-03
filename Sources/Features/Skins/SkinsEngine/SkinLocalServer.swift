import Darwin
import Foundation
import Network

// MARK: - Servidor HTTP local del motor de Skins
//
// Réplica del SkinFileServer de la app original: escucha SOLO en 127.0.0.1 en un
// puerto efímero y sirve los 6 archivos del motor (descargados en la caché) con
// las rutas relativas que pide `index_xhr.html`. Sin este servidor la página no
// puede cargar su payload de ~38 MB ni generar el ZIP del skin; el pack de
// texturas (`skinassets.pack`, 26,2 MB) se sirve por `/assets/**`.

final class SkinLocalServer {

    private let root: URL
    private let queue = DispatchQueue(label: "jarvis.skins.local-server")
    private var listener: NWListener?
    private(set) var port: UInt16 = 0

    init() throws {
        self.root = try SkinAssets.cacheDirectory()
    }

    // MARK: - Arranque / parada

    /// Arranca el servidor en 127.0.0.1 con un puerto libre y lo devuelve.
    func start() throws -> UInt16 {
        stop()
        guard FileManager.default.fileExists(atPath: root.path) else {
            throw SkinError.serverFailed("la caché del motor no existe")
        }
        let candidate = SkinLocalServer.freeLoopbackPort() ?? 0
        var lastError: Error?
        if let listener = makeListener(on: candidate, preferLoopback: true, error: &lastError) {
            return try activate(listener, candidate: candidate)
        }
        if let listener = makeListener(on: candidate, preferLoopback: false, error: &lastError) {
            return try activate(listener, candidate: candidate)
        }
        throw SkinError.serverFailed(lastError?.localizedDescription ?? "no se pudo abrir el puerto local")
    }

    func stop() {
        listener?.cancel()
        listener = nil
        port = 0
    }

    private func makeListener(on candidate: UInt16, preferLoopback: Bool, error: inout Error?) -> NWListener? {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.includePeerToPeer = false
        if preferLoopback,
           let loopback = IPv4Address("127.0.0.1"),
           let endpointPort = NWEndpoint.Port(rawValue: candidate) {
            parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(loopback), port: endpointPort)
        }
        do {
            let listener: NWListener
            if let endpointPort = NWEndpoint.Port(rawValue: candidate) {
                listener = try NWListener(using: parameters, on: endpointPort)
            } else {
                listener = try NWListener(using: parameters)
            }
            return listener
        } catch let thrown {
            error = thrown
            return nil
        }
    }

    private func activate(_ listener: NWListener, candidate: UInt16) throws -> UInt16 {
        let semaphore = DispatchSemaphore(value: 0)
        var failure: Error?
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready:
                semaphore.signal()
            case .failed(let error):
                failure = error
                semaphore.signal()
            case .cancelled:
                semaphore.signal()
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection)
        }
        listener.start(queue: queue)
        let result = semaphore.wait(timeout: .now() + 5)
        if result == .timedOut {
            listener.cancel()
            throw SkinError.serverFailed("tiempo de espera agotado al abrir el puerto local")
        }
        if let failure {
            listener.cancel()
            throw SkinError.serverFailed(failure.localizedDescription)
        }
        let boundPort = listener.port?.rawValue ?? candidate
        guard boundPort > 0 else {
            listener.cancel()
            throw SkinError.serverFailed("puerto local no asignado")
        }
        self.listener = listener
        self.port = boundPort
        return boundPort
    }

    // MARK: - HTTP

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        receive(connection, buffer: Data())
    }

    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            var buffer = buffer
            if let data { buffer.append(data) }
            if buffer.count > 262_144 {
                self.respond(connection, status: 413, contentType: "text/plain; charset=utf-8", body: Data("solicitud demasiado grande".utf8), method: "GET")
                return
            }
            if let headerRange = buffer.range(of: Data("\r\n\r\n".utf8)) {
                let head = buffer.subdata(in: 0..<headerRange.lowerBound)
                self.handleRequest(connection, head: head)
                return
            }
            if isComplete || error != nil {
                connection.cancel()
                return
            }
            self.receive(connection, buffer: buffer)
        }
    }

    private func handleRequest(_ connection: NWConnection, head: Data) {
        let text = String(decoding: head, as: UTF8.self)
        let firstLine = text.components(separatedBy: "\r\n").first ?? ""
        let parts = firstLine.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard parts.count >= 2 else {
            respond(connection, status: 400, contentType: "text/plain; charset=utf-8", body: Data("petición inválida".utf8), method: "GET")
            return
        }
        let method = parts[0].uppercased()
        var target = parts[1]
        if let queryIndex = target.firstIndex(of: "?") {
            target = String(target[..<queryIndex])
        }
        if target == "/" { target = "/index_xhr.html" }

        if method == "POST" {
            // Beacon de Cloudflare que la página intenta enviar; no hace falta.
            if target == "/cdn-cgi/rum" || target.hasPrefix("/cdn-cgi/") {
                respond(connection, status: 204, contentType: "text/plain; charset=utf-8", body: Data(), method: method)
                return
            }
            respond(connection, status: 404, contentType: "text/plain; charset=utf-8", body: Data(), method: method)
            return
        }
        if method == "OPTIONS" {
            respond(connection, status: 204, contentType: "text/plain; charset=utf-8", body: Data(), method: method)
            return
        }
        guard method == "GET" || method == "HEAD" else {
            respond(connection, status: 405, contentType: "text/plain; charset=utf-8", body: Data(), method: method)
            return
        }

        if target.hasPrefix("/assets/") {
            // El original descomprime `skinassets.pack` en el directorio raíz;
            // aquí se sirve directamente desde el pack en memoria. Sin estas
            // texturas WebP la preview 3D no renderiza y `alokPreviewReady`
            // no se activa.
            let name = String(target.dropFirst())
            if let entries = assetPack(), let data = entries[name] {
                respond(connection, status: 200, contentType: "image/webp", body: data, method: method)
            } else {
                respond(connection, status: 404, contentType: "text/plain; charset=utf-8", body: Data(), method: method)
            }
            return
        }

        guard let file = SkinAssets.files.first(where: { "/" + $0.localName == target }),
              let fileURL = try? SkinAssets.localURL(for: file),
              let body = try? Data(contentsOf: fileURL) else {
            respond(connection, status: 404, contentType: "text/plain; charset=utf-8", body: Data(), method: method)
            return
        }
        respond(connection, status: 200, contentType: file.contentType, body: body, method: method)
    }

    private func respond(
        _ connection: NWConnection,
        status: Int,
        contentType: String,
        body: Data,
        method: String
    ) {
        let reason: String
        switch status {
        case 200: reason = "OK"
        case 204: reason = "No Content"
        case 400: reason = "Bad Request"
        case 404: reason = "Not Found"
        case 405: reason = "Method Not Allowed"
        case 413: reason = "Payload Too Large"
        default: reason = "Error"
        }
        var header = "HTTP/1.1 \(status) \(reason)\r\n"
        header += "Content-Type: \(contentType)\r\n"
        header += "Content-Length: \(body.count)\r\n"
        header += "Access-Control-Allow-Origin: *\r\n"
        header += "Access-Control-Allow-Methods: GET, HEAD, POST, OPTIONS\r\n"
        header += "Access-Control-Allow-Headers: *\r\n"
        header += "Cache-Control: no-store\r\n"
        header += "Connection: close\r\n\r\n"
        var payload = Data(header.utf8)
        if method != "HEAD" && status != 204 {
            payload.append(body)
        }
        connection.send(content: payload, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    // MARK: - skinassets.pack

    private let packLock = NSLock()
    private var cachedPackEntries: [String: Data]?

    /// Entradas del pack `[u32 len][nombre][u32 tamaño][datos]…` indexadas por
    /// su ruta (p. ej. `assets/runtime/<hash>.webp`). Se parsea una sola vez.
    private func assetPack() -> [String: Data]? {
        packLock.lock()
        defer { packLock.unlock() }
        if let cachedPackEntries { return cachedPackEntries }
        guard let file = SkinAssets.files.first(where: { $0.localName == "skinassets.pack" }),
              let fileURL = try? SkinAssets.localURL(for: file),
              let raw = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else {
            return nil
        }
        var entries: [String: Data] = [:]
        var offset = 0
        let count = raw.count
        while offset + 8 <= count {
            let nameLength = Int(SkinLocalServer.readUInt32(raw, at: offset))
            offset += 4
            guard nameLength > 0, nameLength < 4096, offset + nameLength + 4 <= count else { break }
            let nameData = raw.subdata(in: offset..<(offset + nameLength))
            offset += nameLength
            let size = Int(SkinLocalServer.readUInt32(raw, at: offset))
            offset += 4
            guard size >= 0, offset + size <= count else { break }
            let data = raw.subdata(in: offset..<(offset + size))
            offset += size
            if let name = String(data: nameData, encoding: .utf8) {
                entries[name] = data
            }
        }
        cachedPackEntries = entries.isEmpty ? nil : entries
        return cachedPackEntries
    }

    private static func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        let b0 = UInt32(data[offset])
        let b1 = UInt32(data[offset + 1])
        let b2 = UInt32(data[offset + 2])
        let b3 = UInt32(data[offset + 3])
        return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
    }

    // MARK: - Puerto libre

    private static func freeLoopbackPort() -> UInt16? {
        for _ in 0..<80 {
            let candidate = UInt16.random(in: 45_000...45_999)
            if isLoopbackPortFree(candidate) { return candidate }
        }
        return nil
    }

    private static func isLoopbackPortFree(_ port: UInt16) -> Bool {
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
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
}
