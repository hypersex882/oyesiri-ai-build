import Foundation

// MARK: - Descarga y caché de los archivos del motor de Skins
//
// El motor original descarga 7 archivos desde su servidor (≈63,5 MB) la primera
// vez que se abre el tab Skins y los reutiliza después. Aquí se replica: se
// guardan en Application Support (excluidos de backup) y se verifican por
// tamaño exacto antes de usarlos. `skinassets.pack` (26,2 MB) contiene las
// texturas WebP que la preview 3D necesita para renderizar el personaje.

enum SkinAssets {

    struct File: Sendable {
        let localName: String
        /// URL del servidor original codificada en base64 (no aparece en `strings`).
        let urlBase64: String
        let expectedBytes: Int64
        let contentType: String
    }

    static let files: [File] = [
        File(
            localName: "index_xhr.html",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC8xNDc2NzI5Nw==",
            expectedBytes: 230_654,
            contentType: "text/html; charset=utf-8"
        ),
        File(
            localName: "wardrobe-app.js",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC83YTBiMzdhMg==",
            expectedBytes: 14_873,
            contentType: "text/javascript; charset=utf-8"
        ),
        File(
            localName: "wardrobe-preview.js",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC9kZDM0ZTA3ZQ==",
            expectedBytes: 528_208,
            contentType: "text/javascript; charset=utf-8"
        ),
        File(
            localName: "wardrobe-b6178fca57b6.gz",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC9mN2QzM2YzNA==",
            expectedBytes: 5_789_396,
            contentType: "application/gzip"
        ),
        File(
            localName: "export-f5626d75adfe-0.bin",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC84NGYwOTQ4Ng==",
            expectedBytes: 16_000_000,
            contentType: "application/octet-stream"
        ),
        File(
            localName: "export-f5626d75adfe-1.bin",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC8yOWNlOWQ4MQ==",
            expectedBytes: 14_708_227,
            contentType: "application/octet-stream"
        ),
        File(
            localName: "skinassets.pack",
            urlBase64: "aHR0cHM6Ly91cGRhdGUud2FyaHlwZXguc3RvcmUvZC83ZTk3MDI2Nw==",
            expectedBytes: 26_211_832,
            contentType: "application/octet-stream"
        )
    ]

    static let totalBytes: Int64 = files.reduce(Int64(0)) { $0 + $1.expectedBytes }

    private static let folderComponents = ["JARVIS", "SkinsEngine"]
    private static let fileManager = FileManager.default
    private static let directoryLock = NSLock()
    private static var cachedDirectory: URL?

    // MARK: - Caché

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

    static func isCached(_ file: File) -> Bool {
        guard let url = try? localURL(for: file),
              let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber else { return false }
        return size.int64Value == file.expectedBytes
    }

    static func isCached() -> Bool {
        files.allSatisfy { isCached($0) }
    }

    static var cachedBytes: Int64 {
        files.reduce(Int64(0)) { $0 + (isCached($1) ? $1.expectedBytes : 0) }
    }

    static var missingBytes: Int64 {
        max(0, totalBytes - cachedBytes)
    }

    // MARK: - Descarga

    /// Descarga los archivos que falten. `progress` se llama con 0…1 (bytes).
    static func ensureDownloaded(progress: @escaping (Double) -> Void) async throws {
        let directory = try cacheDirectory()
        let total = Double(totalBytes)
        var completed: Int64 = 0
        for file in files {
            if isCached(file) {
                completed += file.expectedBytes
                progress(min(1, Double(completed) / total))
                continue
            }
            let destination = directory.appendingPathComponent(file.localName, isDirectory: false)
            try? fileManager.removeItem(at: destination)
            guard let url = URL(string: Obfuscated.string(file.urlBase64)),
                  url.scheme == "https",
                  url.host != nil else {
                throw SkinError.assetDownloadFailed(file.localName)
            }
            let base = completed
            try await download(file, from: url, to: destination, baseCompleted: base) { written in
                let fraction = Double(base + written) / total
                progress(min(1, max(0, fraction)))
            }
            // Verifica el tamaño exacto: el motor asume los bytes del original.
            guard let attributes = try? fileManager.attributesOfItem(atPath: destination.path),
                  let size = attributes[.size] as? NSNumber,
                  size.int64Value == file.expectedBytes else {
                try? fileManager.removeItem(at: destination)
                throw SkinError.assetCacheFailed(file.localName)
            }
            completed += file.expectedBytes
            progress(min(1, Double(completed) / total))
        }
    }

    /// Borra la caché del motor (se volverá a descargar al abrir Skins).
    static func purge() throws {
        let directory = try cacheDirectory()
        for file in files {
            try? fileManager.removeItem(at: directory.appendingPathComponent(file.localName, isDirectory: false))
        }
        progressReset()
    }

    private static func progressReset() {
        // Sin estado que reiniciar: el progreso se deriva de los archivos.
    }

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
