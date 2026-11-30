import CryptoKit
import Foundation

/// Outfit de Free Fire: consulta el descriptor (`POST /api/ff/outfit`), descarga
/// el GLB autenticado, verifica su SHA-256 y lo deja en `OutfitCache`.
///
/// **Descarga autenticada (B-FF1):** el endpoint real
/// `GET /api/ff/outfit.glb` exige sesión del Estudio y firma de dispositivo.
/// Por eso el GLB **no** se descarga con una `URLSession` anónima: se toma la
/// ruta + query del `glb_url` y se pide con `APIClient.download(...)`, que usa
/// el mismo pipeline que los POST (`__Host-ipa_session`/`__Host-ipa_device`,
/// `X-Device-Id`, `X-Jarvis-Signature`, pinning, host allowlist y timeouts).
/// Solo si el `glb_url` apunta a un CDN de `RemoteConfig.outfitCDNHosts` (hoy
/// vacío) se usa la descarga anónima de URL firmada.
///
/// Es un `actor` porque comparte estado mutable (descargas en vuelo) entre
/// instancias de vista: dos vistas que piden el mismo outfit comparten una sola
/// descarga.
actor OutfitService {
    static let shared = OutfitService()

    private let client = APIClient.shared
    private let cache = OutfitCache.shared
    private var inFlight: [String: Task<URL, Error>] = [:]
    private var previewInFlight: [String: Task<URL, Error>] = [:]

    /// Sesión exclusiva para un CDN allowlisted con URL firmada. Nunca se usa
    /// para el host del Estudio: esa ruta exige cookies/firma y va por
    /// `APIClient`.
    private let cdnSession: URLSession

    private init() {
        // Mismo endurecimiento que `APIClient`: efímera, sin cookies de sistema,
        // sin caché y sin proxies.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = OutfitLimits.requestTimeout
        config.timeoutIntervalForResource = OutfitLimits.resourceTimeout
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.httpCookieAcceptPolicy = .never
        config.connectionProxyDictionary = [:]
        config.waitsForConnectivity = false
        config.allowsConstrainedNetworkAccess = true
        cdnSession = URLSession(configuration: config)
    }

    // MARK: - Descriptor

    func fetchOutfit(
        uid rawUID: String,
        region: FFRegion,
        session: RemoteSession,
        refresh: Bool = false
    ) async throws -> FFOutfit {
        let uid = FFUID.normalize(rawUID)
        guard FFUID.isValid(uid) else { throw FFError.invalidUID }

        let payload: [String: Any] = [
            "uid": uid,
            "region": region.serverCode,
            "refresh": refresh
        ]

        var lastError: FFError = .network
        for attempt in 0..<2 {
            if attempt > 0 {
                try await Task.sleep(nanoseconds: 600_000_000)
            }
            do {
                let response = try await client.post(
                    path: RemoteConfig.ffOutfitPath,
                    payload: payload,
                    cookies: AuthService.shared.cookies(for: session),
                    csrf: session.csrf,
                    timeout: OutfitLimits.requestTimeout
                )
                try Task.checkCancellation()
                guard let outfit = try? JSONDecoder().decode(FFOutfit.self, from: response.data) else {
                    throw FFError.server
                }
                guard outfit.ok else { throw FFError.server }
                // El servidor debe devolver la misma cuenta que se pidió.
                guard FFUID.normalize(outfit.uid) == uid else { throw FFError.server }
                return outfit
            } catch is CancellationError {
                throw FFError.cancelled
            } catch let error as FFError {
                throw error
            } catch let remote as RemoteError {
                let mapped = FFError.from(remote: remote)
                lastError = mapped
                // Solo se reintentan fallos transitorios de red/timeout.
                guard mapped == .network || mapped == .timedOut else { throw mapped }
            } catch {
                throw FFError.server
            }
        }
        throw lastError
    }

    // MARK: - GLB

    /// Devuelve una URL local con un GLB verificado para ese outfit.
    /// Cache hit ⇒ sin red. Deduplica descargas concurrentes por
    /// `cacheKey + cuenta` (la caché está separada por cuenta).
    ///
    /// `session` es obligatoria cuando el `glb_url` apunta al host del Estudio
    /// (lo normal): sin cookies/firma el endpoint responde 401/403.
    func ensureGLB(for outfit: FFOutfit, session: RemoteSession? = nil) async throws -> URL {
        guard outfit.isGLBUsable else { throw FFError.glbUnavailable }
        if let cached = await cache.cachedModelURL(for: outfit) {
            return cached
        }
        let account = OutfitCache.accountDigest(uid: outfit.uid, region: outfit.region)
        let key = "\(outfit.cacheKey)|\(account)|\(session?.sessionId ?? "-")"
        if let running = inFlight[key] {
            return try await running.value
        }
        let task = Task<URL, Error> {
            try await self.downloadAndStore(outfit: outfit, session: session)
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }

    /// Último outfit cacheado para una cuenta (arranque sin red). Devuelve solo
    /// la URL local y la fecha: no hay UID, nickname, avatar ni prendas que
    /// puedan persistirse fuera de Keychain.
    /// El servidor devuelve glb_pending cuando hay catálogo de piezas pero el
    /// GLB de esa combinación todavía no se ha ensamblado. El ensamblado se
    /// dispara con GET /api/ff/outfit.glb (autenticado): este método lo pide
    /// una vez y descarta los bytes; después el descriptor se re-consulta y la
    /// descarga normal valida hash/tamaño y cachea. Best-effort: si aún no se
    /// puede ensamblar, devuelve false sin romper el preview.
    func triggerServerAssembly(session: RemoteSession?) async -> Bool {
        guard let session else { return false }
        do {
            let temporary = try await client.download(
                path: RemoteConfig.ffGLBPath,
                queryItems: [],
                cookies: AuthService.shared.cookies(for: session),
                accepts: APIClient.binaryAccept,
                maxBytes: OutfitLimits.maxGLBBytes,
                timeout: OutfitLimits.resourceTimeout
            )
            cleanUp(temporary)
            return true
        } catch {
            return false
        }
    }

    /// PNG 1024×1024 del outfit exacto cuando el proveedor no da mallas 3D.
    /// Se descarga por el mismo pipeline autenticado del GLB y se cachea en
    /// Caches/JARVIS-FF-PREVIEW con un nombre hash (sin UID en claro).
    func ensurePreviewImage(for outfit: FFOutfit, session: RemoteSession) async throws -> URL {
        guard outfit.isPreviewUsable, let path = outfit.previewImagePath else {
            throw FFError.glbUnavailable
        }
        let account = OutfitCache.accountDigest(uid: outfit.uid, region: outfit.region)
        let digest = SHA256.hash(data: Data("preview|\(account)|\(outfit.cacheKey)".utf8))
            .map { String(format: "%02x", $0) }.joined()
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("JARVIS-FF-PREVIEW", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent("\(digest).png")
        if FileManager.default.fileExists(atPath: destination.path) {
            return destination
        }
        if let running = previewInFlight[digest] {
            return try await running.value
        }
        let task = Task<URL, Error> {
            let temporary = try await self.client.download(
                path: path,
                queryItems: [],
                cookies: AuthService.shared.cookies(for: session),
                accepts: "image/png",
                maxBytes: 8 * 1024 * 1024,
                timeout: OutfitLimits.resourceTimeout
            )
            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    try? FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporary, to: destination)
                return destination
            } catch {
                self.cleanUp(temporary)
                throw FFError.cacheFailure("no se pudo guardar el preview")
            }
        }
        previewInFlight[digest] = task
        defer { previewInFlight[digest] = nil }
        return try await task.value
    }

    func lastCachedOutfit(uid: String, region: FFRegion) async -> CachedOutfit? {
        await cache.lastOutfit(uid: uid, region: region)
    }

    func purgeCache() async {
        for task in inFlight.values { task.cancel() }
        inFlight.removeAll()
        await cache.purge()
    }

    func cacheBytes() async -> Int {
        await cache.totalBytes()
    }

    // MARK: - Descarga + verificación

    private enum DownloadPlan {
        /// Host del Estudio: ruta + query del `glb_url` + auth de APIClient.
        case studio(path: String, queryItems: [URLQueryItem])
        /// CDN allowlisted: URL absoluta firmada, sin cookies de sesión.
        case cdn(URL)
    }

    private func downloadAndStore(outfit: FFOutfit, session: RemoteSession?) async throws -> URL {
        guard let remoteURL = outfit.glbURL,
              let expectedHash = outfit.glbSHA256?.lowercased() else {
            throw FFError.glbUnavailable
        }
        let plan = try Self.downloadPlan(for: remoteURL)

        var lastError: FFError = .network
        for attempt in 0..<2 {
            try Task.checkCancellation()
            if attempt > 0 {
                try await Task.sleep(nanoseconds: 700_000_000)
            }

            // 1) Descarga a un temporal del sistema.
            let temporary: URL
            do {
                switch plan {
                case .studio(let path, let queryItems):
                    guard let session else {
                        // Sin sesión no se puede pedir al Estudio; no se
                        // reintenta porque el resultado sería el mismo 401.
                        throw FFError.unauthorized
                    }
                    temporary = try await client.download(
                        path: path,
                        queryItems: queryItems,
                        cookies: AuthService.shared.cookies(for: session),
                        accepts: APIClient.binaryAccept,
                        maxBytes: OutfitLimits.maxGLBBytes,
                        timeout: OutfitLimits.resourceTimeout
                    )
                case .cdn(let url):
                    temporary = try await downloadFromCDN(url)
                }
            } catch is CancellationError {
                throw FFError.cancelled
            } catch let error as FFError {
                guard Self.isRetryable(error) else { throw error }
                lastError = error
                continue
            } catch let remote as RemoteError {
                let mapped = FFError.from(remote: remote)
                guard Self.isRetryable(mapped) else { throw mapped }
                lastError = mapped
                continue
            } catch {
                lastError = .network
                continue
            }

            // 2) Verificación en streaming (tamaño + magic + SHA-256) y caché.
            do {
                let size = try fileSize(of: temporary)
                guard size > 0 else {
                    cleanUp(temporary)
                    throw FFError.invalidModel("archivo vacío")
                }
                guard size <= OutfitLimits.maxGLBBytes else {
                    cleanUp(temporary)
                    throw FFError.tooLarge(size)
                }
                let validMagic = try hasGLBMagic(temporary)
                guard validMagic else {
                    cleanUp(temporary)
                    throw FFError.invalidModel("cabecera GLB no válida")
                }
                let digest = try sha256Hex(of: temporary)
                guard digest == expectedHash else {
                    cleanUp(temporary)
                    lastError = .hashMismatch
                    continue
                }
                let stored = await cache.store(downloadedFile: temporary, for: outfit)
                if stored.path != temporary.path {
                    cleanUp(temporary)
                }
                return stored
            } catch is CancellationError {
                cleanUp(temporary)
                throw FFError.cancelled
            } catch let error as FFError {
                cleanUp(temporary)
                lastError = error
                // Un hash que no cuadra se reintenta una vez (CDN frío); un
                // tamaño fuera de límite, un host no autorizado o un GLB
                // corrupto, no.
                if error == .hashMismatch { continue }
                throw error
            } catch {
                cleanUp(temporary)
                lastError = .cacheFailure("no se pudo verificar el archivo")
                continue
            }
        }
        throw lastError
    }

    /// Decide cómo descargar el `glb_url`.
    ///
    /// - Host del Estudio ⇒ solo `path` + `query`; el host y el esquema se
    ///   descartan y la URL se reconstruye contra `RemoteConfig.studioBase`.
    /// - Host allowlisted (`outfitCDNHosts`) ⇒ URL firmada completa, sin auth.
    /// - Cualquier otro host ⇒ `hostNotAllowed` (no se descarga).
    private static func downloadPlan(for url: URL) throws -> DownloadPlan {
        // Rutas del API del Estudio: el host/esquema que devuelva el servidor
        // no importan (puede ser una ruta relativa o 127.0.0.1 detrás del
        // túnel). Se descarta el host y se pide al Estudio con sesión/firma.
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           components.path.hasPrefix("/api/ff/") {
            return .studio(path: components.path, queryItems: components.queryItems ?? [])
        }
        // CDN allowlisted: URL absoluta firmada, sin cookies.
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              !host.isEmpty,
              RemoteConfig.isAllowedOutfitHost(host) else {
            throw FFError.hostNotAllowed
        }
        return .cdn(url)
    }

    /// Descarga anónima de una URL firmada de un CDN allowlisted. No manda
    /// cookies ni `X-Jarvis-Signature`: la URL es la autorización.
    private func downloadFromCDN(_ remoteURL: URL) async throws -> URL {
        do {
            let (downloaded, response) = try await cdnSession.download(from: remoteURL)
            guard let http = response as? HTTPURLResponse else {
                cleanUp(downloaded)
                throw FFError.network
            }
            guard (200...299).contains(http.statusCode) else {
                cleanUp(downloaded)
                throw FFError.server
            }
            // Redirección silenciosa a otro host: se descarta el fichero.
            if let finalHost = http.url?.host, !RemoteConfig.isAllowedOutfitHost(finalHost) {
                cleanUp(downloaded)
                throw FFError.hostNotAllowed
            }
            if let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
               contentType.contains("json")
                || contentType.contains("html")
                || contentType.hasPrefix("text/") {
                cleanUp(downloaded)
                throw FFError.invalidModel("contenido no binario")
            }
            if http.expectedContentLength > Int64(OutfitLimits.maxGLBBytes) {
                cleanUp(downloaded)
                throw FFError.tooLarge(Int(http.expectedContentLength))
            }
            return downloaded
        } catch let error as URLError {
            if error.code == .cancelled { throw FFError.cancelled }
            if error.code == .timedOut { throw FFError.timedOut }
            throw FFError.network
        }
    }

    private static func isRetryable(_ error: FFError) -> Bool {
        switch error {
        case .network, .server, .upstream, .timedOut, .rateLimited, .hashMismatch:
            return true
        default:
            return false
        }
    }

    // MARK: - Utilidades de fichero

    private func fileSize(of url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        guard let size = attributes[.size] as? Int else {
            throw FFError.invalidModel("tamaño desconocido")
        }
        return size
    }

    /// Un GLB 2.0 empieza por el magic ASCII `glTF`. Un 200 con JSON/HTML del
    /// WAF se detecta aquí antes de gastar SHA-256 y de intentar parsearlo.
    private func hasGLBMagic(_ url: URL) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let header = try handle.read(upToCount: 4), header.count == 4 else {
            return false
        }
        let magic: [UInt8] = [0x67, 0x6C, 0x54, 0x46] // "glTF"
        return Array(header) == magic
    }

    /// SHA-256 en streaming (bloques de 1 MB): no se cargan 20 MB en memoria.
    private func sha256Hex(of url: URL) throws -> String {
        var hasher = SHA256()
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            if Task.isCancelled { throw FFError.cancelled }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func cleanUp(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
