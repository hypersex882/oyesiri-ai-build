import CryptoKit
import Foundation

/// Errores públicos del catálogo de armas 3D (sin detalles internos).
enum WeaponServiceError: LocalizedError {
    case unauthorized
    case badResponse
    case hashMismatch
    case tooLarge
    case unavailable

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Conecta el Estudio para descargar el arma 3D."
        case .badResponse:
            return "El servidor no devolvió un catálogo válido."
        case .hashMismatch:
            return "El modelo del arma llegó alterado (hash distinto)."
        case .tooLarge:
            return "El modelo del arma supera el límite permitido."
        case .unavailable:
            return "El arma 3D no está disponible ahora."
        }
    }
}

/// Servicio del catálogo de armas reales para el preview HOLO 3D.
///
/// - `GET /api/ff/weapons` pide el catálogo (JSON, sesión del Estudio).
/// - `GET /api/ff/weapons/<id>.glb` se descarga con `APIClient.download`
///   (cookies + firma de dispositivo, mismo pipeline que el outfit).
/// - Verifica magic `glTF`, tamaño y SHA-256 antes de cachear.
///
/// `actor` para deduplicar descargas concurrentes entre vistas.
actor WeaponService {
    static let shared = WeaponService()

    static let catalogPath = "/api/ff/weapons"
    static let maxGLBBytes = 1_500_000
    private static let catalogTTL: TimeInterval = 600

    private let client = APIClient.shared
    private let cacheDirectory: URL
    private var inFlight: [String: Task<URL, Error>] = [:]
    private var cachedCatalog: HoloWeaponCatalog?
    private var cachedCatalogAt: TimeInterval = 0

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        cacheDirectory = base.appendingPathComponent("JARVIS-Weapons", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    // MARK: - Catálogo

    func fetchCatalog(session: RemoteSession, force: Bool = false) async throws -> HoloWeaponCatalog {
        let age = Date().timeIntervalSince1970 - cachedCatalogAt
        if !force, let cached = cachedCatalog, age < Self.catalogTTL {
            return cached
        }
        let response: APIResponse
        do {
            response = try await client.get(
                path: Self.catalogPath,
                cookies: AuthService.shared.cookies(for: session)
            )
        } catch let remote as RemoteError {
            if remote.code == .unauthorized { throw WeaponServiceError.unauthorized }
            throw WeaponServiceError.unavailable
        } catch {
            throw WeaponServiceError.unavailable
        }
        guard response.status == 200 else { throw WeaponServiceError.badResponse }
        guard let catalog = try? JSONDecoder().decode(HoloWeaponCatalog.self, from: response.data),
              catalog.ok,
              !catalog.weapons.isEmpty else {
            throw WeaponServiceError.badResponse
        }
        cachedCatalog = catalog
        cachedCatalogAt = Date().timeIntervalSince1970
        return catalog
    }

    // MARK: - GLB

    /// Devuelve una URL local verificada del GLB del arma (cache hit sin red).
    func ensureGLB(for weapon: HoloWeapon, session: RemoteSession) async throws -> URL {
        if let cached = cachedModelURL(for: weapon) {
            return cached
        }
        let key = "\(weapon.id)|\(weapon.sha256.lowercased())"
        if let running = inFlight[key] {
            return try await running.value
        }
        let task = Task<URL, Error> {
            try await self.downloadAndStore(weapon: weapon, session: session)
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }

    // MARK: - Descarga + verificación

    private func downloadAndStore(weapon: HoloWeapon, session: RemoteSession) async throws -> URL {
        let expected = weapon.sha256.lowercased()
        guard expected.count == 64 else { throw WeaponServiceError.badResponse }
        let destination = cacheDirectory.appendingPathComponent(
            "\(safeName(weapon.id))-\(expected.prefix(16)).glb"
        )

        var lastError: WeaponServiceError = .unavailable
        for attempt in 0..<2 {
            try Task.checkCancellation()
            if attempt > 0 {
                try await Task.sleep(nanoseconds: 600_000_000)
            }
            let temporary: URL
            do {
                temporary = try await client.download(
                    path: weapon.glb,
                    cookies: AuthService.shared.cookies(for: session),
                    accepts: APIClient.binaryAccept,
                    maxBytes: Self.maxGLBBytes,
                    timeout: RemoteConfig.resourceTimeout
                )
            } catch let remote as RemoteError {
                if remote.code == .unauthorized { throw WeaponServiceError.unauthorized }
                lastError = .unavailable
                continue
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = .unavailable
                continue
            }

            do {
                let size = try fileSize(of: temporary)
                guard size > 0 else {
                    cleanUp(temporary)
                    throw WeaponServiceError.badResponse
                }
                guard size <= Self.maxGLBBytes else {
                    cleanUp(temporary)
                    throw WeaponServiceError.tooLarge
                }
                guard try hasGLBMagic(temporary) else {
                    cleanUp(temporary)
                    throw WeaponServiceError.badResponse
                }
                let digest = try sha256Hex(of: temporary)
                guard digest == expected else {
                    cleanUp(temporary)
                    lastError = .hashMismatch
                    continue
                }
                if FileManager.default.fileExists(atPath: destination.path) {
                    try? FileManager.default.removeItem(at: destination)
                }
                do {
                    try FileManager.default.moveItem(at: temporary, to: destination)
                } catch {
                    try? FileManager.default.removeItem(at: temporary)
                    throw WeaponServiceError.unavailable
                }
                return destination
            } catch let error as WeaponServiceError {
                cleanUp(temporary)
                throw error
            } catch is CancellationError {
                cleanUp(temporary)
                throw CancellationError()
            } catch {
                cleanUp(temporary)
                lastError = .badResponse
                continue
            }
        }
        throw lastError
    }

    private func cachedModelURL(for weapon: HoloWeapon) -> URL? {
        let expected = weapon.sha256.lowercased()
        guard expected.count == 64 else { return nil }
        let url = cacheDirectory.appendingPathComponent(
            "\(safeName(weapon.id))-\(expected.prefix(16)).glb"
        )
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let digest = try? sha256Hex(of: url), digest == expected else {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        return url
    }

    private func safeName(_ raw: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-_")
        let lowered = raw.lowercased()
        let filtered = lowered.unicodeScalars.filter { allowed.contains($0) }
        let value = String(String.UnicodeScalarView(filtered))
        return value.isEmpty ? "weapon" : String(value.prefix(40))
    }

    // MARK: - Ficheros

    private func fileSize(of url: URL) throws -> Int {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        return values.fileSize ?? 0
    }

    private func hasGLBMagic(_ url: URL) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: 4) ?? Data()
        return data == Data([0x67, 0x6C, 0x54, 0x46]) // "glTF"
    }

    private func sha256Hex(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 1 << 20) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func cleanUp(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
