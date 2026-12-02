import Foundation

/// Prenda del catálogo para el probador virtual.
struct TryOnItem: Decodable, Identifiable {
    let id: String
    let name: String
    let slot: String
    let gender: String?
    let textured: Bool?
}

struct TryOnCatalog: Decodable {
    let ok: Bool
    let total: Int
    let items: [TryOnItem]
    let catalogVersion: Int?
}

struct TryOnResult: Decodable {
    let ok: Bool
    let avatarId: String?
    let key: String
    let glbUrl: String
    let sha256: String?
    let size: Int?
}

/// Probador virtual: consulta el catálogo de prendas, ensambla avatar+ropa
/// elegida en el servidor y descarga el GLB para verlo en el preview.
actor TryOnService {
    static let shared = TryOnService()

    private let client = APIClient.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    func catalog(slot: String, session: RemoteSession) async throws -> [TryOnItem] {
        let response = try await client.post(
            path: "/api/ff/tryon/catalog",
            payload: ["slot": slot, "limit": 400],
            cookies: AuthService.shared.cookies(for: session),
            csrf: session.csrf,
            timeout: 20
        )
        guard let out = try? decoder.decode(TryOnCatalog.self, from: response.data) else {
            throw FFError.server
        }
        return out.items
    }

    func assemble(avatarId: String?, clothes: [String], session: RemoteSession) async throws -> TryOnResult {
        var payload: [String: Any] = ["clothes": clothes]
        if let avatarId, !avatarId.isEmpty { payload["avatar_id"] = avatarId }
        let response = try await client.post(
            path: "/api/ff/tryon",
            payload: payload,
            cookies: AuthService.shared.cookies(for: session),
            csrf: session.csrf,
            timeout: 45
        )
        guard let out = try? decoder.decode(TryOnResult.self, from: response.data) else {
            throw FFError.server
        }
        return out
    }

    /// Descarga el GLB de la prueba a un fichero local cacheado.
    func downloadGLB(result: TryOnResult, session: RemoteSession) async throws -> URL {
        let tmp = try await client.download(
            path: "/api/ff/tryon.glb",
            queryItems: [URLQueryItem(name: "key", value: result.key)],
            cookies: AuthService.shared.cookies(for: session),
            maxBytes: 20 * 1024 * 1024,
            timeout: 45
        )
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("JARVIS/TryOn", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let dst = base.appendingPathComponent("tryon-\(result.key).glb")
        try? FileManager.default.removeItem(at: dst)
        try FileManager.default.moveItem(at: tmp, to: dst)
        return dst
    }
}
