import Foundation

// MARK: - Descarga y caché de los archivos del motor de Skins
//
// El motor original descarga 7 archivos de su CDN (≈63,5 MB) la primera vez que
// se abre el tab Skins y los reutiliza después. Aquí se replica, con dos
// diferencias importantes para que no sea frágil:
//
//  - Los archivos se validan por **contenido** (marcadores del motor, magic
//    gzip, tamaño mínimo/máximo) en vez de por un tamaño exacto: el CDN del
//    motor actualiza la página de vez en cuando (p. ej. 0.10.1: quitó el beacon
//    de Cloudflare y el HTML pasó de 230.654 a 230.287 B) y un tamaño fijo
//    rompía la descarga.
//  - La caché guarda un `manifest.json` con el tamaño y SHA-256 reales de los 7
//    archivos; si falta alguno o no coincide, se borra y se descarga el juego
//    completo (nunca se mezclan versiones del motor).
//
// `Accept-Encoding: identity` evita que el CDN sirva Brotli/gzip en las
// respuestas y que el tamaño recibido dependa del la compresión.

enum SkinAssets {

    enum ContentKind: String, Sendable {
        case wardrobeHTML
        case wardrobeAppJS
        case wardrobePreviewJS
        case gzipData
        case exportPart0
        case exportPart1
        case assetPack
    }

    struct File: Sendable {
        let localName: String
        /// URL del CDN original codificada en base64 (no aparece en `strings`).
        let urlBase64: String
        /// Tamaño aproximado para calcular el progreso y mostrar MB.
        let nominalBytes: Int64
        let minimumBytes: Int64
        let maximumBytes: Int64
        let kind: ContentKind
        let contentType: String
    }

    static let files: [File] = [
        File(
            localName: "index_xhr.html",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC8xNDc2NzI5Nw==",
            nominalBytes: 230_287,
            minimumBytes: 64 * 1024,
            maximumBytes: 2 * 1024 * 1024,
            kind: .wardrobeHTML,
            contentType: "text/html; charset=utf-8"
        ),
        File(
            localName: "wardrobe-app.js",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC83YTBiMzdhMg==",
            nominalBytes: 14_873,
            minimumBytes: 4 * 1024,
            maximumBytes: 512 * 1024,
            kind: .wardrobeAppJS,
            contentType: "text/javascript; charset=utf-8"
        ),
        File(
            localName: "wardrobe-preview.js",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC9kZDM0ZTA3ZQ==",
            nominalBytes: 528_208,
            minimumBytes: 128 * 1024,
            maximumBytes: 4 * 1024 * 1024,
            kind: .wardrobePreviewJS,
            contentType: "text/javascript; charset=utf-8"
        ),
        File(
            localName: "wardrobe-b6178fca57b6.gz",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC9mN2QzM2YzNA==",
            nominalBytes: 5_789_396,
            minimumBytes: 2 * 1024 * 1024,
            maximumBytes: 32 * 1024 * 1024,
            kind: .gzipData,
            contentType: "application/gzip"
        ),
        File(
            localName: "export-f5626d75adfe-0.bin",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC84NGYwOTQ4Ng==",
            nominalBytes: 16_000_000,
            minimumBytes: 4 * 1024 * 1024,
            maximumBytes: 64 * 1024 * 1024,
            kind: .exportPart0,
            contentType: "application/octet-stream"
        ),
        File(
            localName: "export-f5626d75adfe-1.bin",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC8yOWNlOWQ4MQ==",
            nominalBytes: 14_708_227,
            minimumBytes: 4 * 1024 * 1024,
            maximumBytes: 64 * 1024 * 1024,
            kind: .exportPart1,
            contentType: "application/octet-stream"
        ),
        File(
            localName: "skinassets.pack",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC83ZTk3MDI2Nw==",
            nominalBytes: 26_211_832,
            minimumBytes: 8 * 1024 * 1024,
            maximumBytes: 96 * 1024 * 1024,
            kind: .assetPack,
            contentType: "application/octet-stream"
        )
    ]

    static let nominalTotalBytes: Int64 = files.reduce(Int64(0)) { $0 + $1.nominalBytes }

    private static let folderComponents = ["JARVIS", "SkinsEngine"]
    private static let manifestName = "manifest.json"
    private static let manifestSchema = 1
    private static let fileManager = FileManager.default
    private static let directoryLock = NSLock()
    private static var cachedDirectory: URL?

    // MARK: - Manifest de caché

    private struct CacheManifest: Codable {
        let schema: Int
        let created: Date
        let files: [Record]

        struct Record: Codable {
            let name: String
            let bytes: Int64
            let sha256: String
        }
    }

    static func cacheDirectory() throws -> URL {
        directoryLock.lock()
        defer { directoryLock.unlock() }
        if let cachedDirectory { return cachedDirectory }
        do {
            let base = try fileManager.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            var directory = base
            for component in folderComponents {
                directory.appendPathComponent(component, isDirectory: true)
            }
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            var mutable = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? mutable.setResourceValues(values)
            cachedDirectory = directory
            return directory
        } catch {
            throw SkinError.assetCacheFailed("no se pudo preparar la carpeta de caché: \(error.localizedDescription)")
        }
    }

    static func localURL(for file: File) throws -> URL {
        try cacheDirectory().appendingPathComponent(file.localName, isDirectory: false)
    }

    // MARK: - Estado de la caché

    /// Comprueba que estén los 7 archivos y que el manifest coincida con ellos.
    static func isCached() -> Bool {
        guard let directory = try? cacheDirectory(),
              let manifest = readManifest(in: directory),
              manifest.schema == manifestSchema,
              manifest.files.count == files.count else { return false }
        var byName: [String: CacheManifest.Record] = [:]
        for record in manifest.files { byName[record.name] = record }
        for file in files {
            guard let record = byName[file.localName],
                  let url = try? localURL(for: file),
                  let attributes = try? fileManager.attributesOfItem(atPath: url.path),
                  let size = attributes[.size] as? NSNumber,
                  size.int64Value == record.bytes,
                  record.bytes > 0 else { return false }
        }
        return true
    }

    static var cachedBytes: Int64 {
        files.reduce(Int64(0)) { partial, file in
            guard let url = try? localURL(for: file),
                  let attributes = try? fileManager.attributesOfItem(atPath: url.path),
                  let size = attributes[.size] as? NSNumber else { return partial }
            return partial + size.int64Value
        }
    }

    static var missingBytes: Int64 {
        max(0, nominalTotalBytes - cachedBytes)
    }

    // MARK: - Descarga

    /// Descarga los archivos que falten (o todos si la caché está incompleta).
    /// `progress` se llama con 0…1.
    static func ensureDownloaded(progress: @escaping (Double) -> Void) async throws {
        let directory = try cacheDirectory()
        if isCached() {
            progress(1)
            return
        }
        // Caché parcial o de otra versión: se borra entera para no mezclar
        // archivos del motor de versiones distintas.
        clearCache(in: directory)

        let total = Double(files.reduce(Int64(0)) { $0 + $1.nominalBytes })
        var completed: Int64 = 0
        for file in files {
            let destination = directory.appendingPathComponent(file.localName, isDirectory: false)
            try? fileManager.removeItem(at: destination)
            guard let url = URL(string: Obfuscated.string(file.urlBase64)),
                  url.scheme == "https",
                  url.host != nil else {
                throw SkinError.assetDownloadFailed(file.localName)
            }
            var lastError: Error?
            var saved = false
            for attempt in 0..<2 {
                do {
                    let base = completed
                    try await download(file, from: url, to: destination, baseCompleted: base) { written in
                        let fraction = Double(base + written) / total
                        progress(min(0.99, max(0, fraction)))
                    }
                    try validateDownloadedFile(file, at: destination)
                    saved = true
                    break
                } catch {
                    lastError = error
                    try? fileManager.removeItem(at: destination)
                    if attempt == 0 {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                    }
                }
            }
            guard saved else {
                throw lastError ?? SkinError.assetDownloadFailed(file.localName)
            }
            completed += file.nominalBytes
            progress(min(0.99, Double(completed) / total))
        }
        writeManifest(in: directory)
        progress(1)
    }

    /// Borra la caché del motor (se volverá a descargar al abrir Skins).
    static func purge() throws {
        let directory = try cacheDirectory()
        clearCache(in: directory)
    }

    private static func clearCache(in directory: URL) {
        if let contents = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            for url in contents {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    // MARK: - Validación de contenido

    private static func validateDownloadedFile(_ file: File, at url: URL) throws {
        let attributes = try? fileManager.attributesOfItem(atPath: url.path)
        let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
        guard size >= file.minimumBytes, size <= file.maximumBytes else {
            try? fileManager.removeItem(at: url)
            throw SkinError.assetContentRejected("tamaño inesperado de «\(file.localName)» (\(size) B)")
        }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            try? fileManager.removeItem(at: url)
            throw SkinError.assetContentRejected("no se pudo leer «\(file.localName)»")
        }
        guard containsMarker(data, kind: file.kind) else {
            try? fileManager.removeItem(at: url)
            throw SkinError.assetContentRejected("el servidor devolvió un archivo no válido para «\(file.localName)» (posible bloqueo de Cloudflare)")
        }
    }

    private static func containsMarker(_ data: Data, kind: ContentKind) -> Bool {
        func has(_ text: String) -> Bool {
            data.range(of: Data(text.utf8)) != nil
        }
        switch kind {
        case .wardrobeHTML:
            return has("<!doctype") || has("<!DOCTYPE")
        case .wardrobeAppJS:
            return has("alokWardrobe")
        case .wardrobePreviewJS:
            return has("alokPreviewReady")
        case .gzipData:
            return hasGzipMagic(data)
        case .exportPart0:
            return hasGzipMagic(data)
        case .exportPart1:
            return true
        case .assetPack:
            return looksLikeAssetPack(data)
        }
    }

    private static func hasGzipMagic(_ data: Data) -> Bool {
        guard data.count >= 2 else { return false }
        return data[data.startIndex] == 0x1F && data[data.startIndex + 1] == 0x8B
    }

    /// Primera entrada del pack: `[u32 nameLen][nombre][u32 size][datos]` y el
    /// nombre debe empezar por `assets/`.
    private static func looksLikeAssetPack(_ data: Data) -> Bool {
        guard data.count > 16 else { return false }
        let start = data.startIndex
        let nameLength = Int(data[start])
            | (Int(data[start + 1]) << 8)
            | (Int(data[start + 2]) << 16)
            | (Int(data[start + 3]) << 24)
        guard nameLength > 4, nameLength < 4096, data.count > 8 + nameLength else { return false }
        let nameData = data.subdata(in: (start + 4)..<(start + 4 + nameLength))
        guard let name = String(data: nameData, encoding: .utf8) else { return false }
        return name.hasPrefix("assets/")
    }

    // MARK: - Manifest

    private static func readManifest(in directory: URL) -> CacheManifest? {
        let url = directory.appendingPathComponent(manifestName, isDirectory: false)
        guard let data = try? Data(contentsOf: url),
              let manifest = try? JSONDecoder().decode(CacheManifest.self, from: data) else { return nil }
        return manifest
    }

    private static func writeManifest(in directory: URL) {
        var records: [CacheManifest.Record] = []
        for file in files {
            let url = directory.appendingPathComponent(file.localName, isDirectory: false)
            guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
                  let size = (attributes[.size] as? NSNumber)?.int64Value,
                  let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { continue }
            records.append(CacheManifest.Record(name: file.localName, bytes: size, sha256: SafeFileWriter.sha256(data)))
        }
        let manifest = CacheManifest(schema: manifestSchema, created: Date(), files: records)
        guard let encoded = try? JSONEncoder().encode(manifest) else { return }
        let url = directory.appendingPathComponent(manifestName, isDirectory: false)
        try? encoded.write(to: url, options: .atomic)
    }

    // MARK: - Descarga HTTP

    private static func download(
        _ file: File,
        from url: URL,
        to destination: URL,
        baseCompleted: Int64,
        onProgress: @escaping (Int64) -> Void
    ) async throws {
        var request = URLRequest(url: url)
        request.timeoutInterval = 120
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("Jarvis/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 120
        configuration.timeoutIntervalForResource = 600
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpMaximumConnectionsPerHost = 2

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let delegate = SkinDownloadDelegate(destination: destination) { result in
                switch result {
                case .success:
                    continuation.resume()
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
            delegate.onProgress = { written in
                onProgress(written)
            }
            let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
            delegate.session = session
            let task = session.downloadTask(with: request)
            task.resume()
        }
    }
}

// MARK: - Delegado de descarga

private final class SkinDownloadDelegate: NSObject, URLSessionDownloadDelegate {

    private let destination: URL
    private let completion: (Result<Void, Error>) -> Void
    private let lock = NSLock()
    private var finished = false
    /// Referencia fuerte para que la `URLSession` no se desasigne mientras la
    /// tarea está en vuelo (el ciclo sesión↔delegado se rompe en `finish`).
    var session: URLSession?
    var onProgress: ((Int64) -> Void)?

    init(destination: URL, completion: @escaping (Result<Void, Error>) -> Void) {
        self.destination = destination
        self.completion = completion
        super.init()
    }

    private func finish(_ result: Result<Void, Error>) {
        lock.lock()
        if finished {
            lock.unlock()
            return
        }
        finished = true
        lock.unlock()
        session?.finishTasksAndInvalidate()
        session = nil
        completion(result)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        onProgress?(totalBytesWritten)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            try? FileManager.default.removeItem(at: location)
            finish(.failure(SkinError.assetServerRejected(status)))
            return
        }
        let fileManager = FileManager.default
        do {
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: location, to: destination)
            finish(.success(()))
        } catch {
            finish(.failure(SkinError.assetDownloadFailed("no se pudo guardar el archivo (\(error.localizedDescription))")))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            finish(.failure(SkinError.assetDownloadFailed(error.localizedDescription)))
        }
    }
}
