import Foundation

// MARK: - Región de Free Fire
//
// La lista es de interfaz: la autoridad es el servidor, que puede responder
// `region_invalid` (422) y obligar a corregir la elección. Solo se ofrecen las
// tres regiones confirmadas para el Estudio (sg / ind / br); el código `id` se
// acepta como alias heredado de Indonesia para no romper respuestas antiguas.

enum FFRegion: String, Codable, CaseIterable, Identifiable {
    case br
    case sg
    case ind

    var id: String { rawValue }

    /// Código canónico que viaja al servidor (`uid` + `region` en el body JSON).
    var serverCode: String { rawValue }

    /// Etiqueta corta del grupo de servidores.
    var shortTitle: String {
        switch self {
        case .br: return "AM"
        case .sg: return "ASIA"
        case .ind: return "IND"
        }
    }

    /// Nombre legible del grupo (la API solo distingue 3 grupos).
    var title: String {
        switch self {
        case .br: return "Brasil y América"
        case .sg: return "Singapur y Asia"
        case .ind: return "India"
        }
    }

    /// Cobertura real del grupo según la documentación del API Hub.
    var detail: String {
        switch self {
        case .br: return "Brasil · EE. UU. · Norteamérica · Sudamérica"
        case .sg: return "Singapur · Indonesia · Asia · Europa · Oriente Medio"
        case .ind: return "Solo cuentas de India"
        }
    }

    /// Normaliza el código que llega del servidor, de `Preferences` o de una
    /// posible elección geográfica del usuario (EE. UU., Norteamérica, etc.).
    static func from(_ raw: String?) -> FFRegion? {
        guard let raw else { return nil }
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return nil }
        if let direct = FFRegion(rawValue: clean) { return direct }
        switch clean {
        case "bra", "brazil", "brasil", "us", "usa", "na", "north", "latam", "sa",
             "south", "mx", "ar", "cl", "co", "pe", "bo", "ec", "py", "uy", "ve",
             "do", "gt", "hn", "sv", "ni", "cr", "pa":
            return .br
        case "sgp", "singapore", "singapur", "id", "ina", "indonesia", "me", "eu",
             "vn", "th", "my", "pk", "bd", "cis", "tw":
            return .sg
        case "in", "india":
            return .ind
        default:
            return nil
        }
    }
}

/// Opción visible del selector de región. Varias opciones geográficas comparten
/// el mismo grupo de la API (`br`, `sg`, `ind`); al servidor solo viaja
/// `region.serverCode`, y en preferencias se guarda `id` para conservar lo que
/// eligió el usuario (p. ej. "Estados Unidos" o "Sudamérica").
struct FFRegionChoice: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let region: FFRegion

    static let all: [FFRegionChoice] = [
        FFRegionChoice(id: "br", title: "Brasil", detail: "Servidor americano", region: .br),
        FFRegionChoice(id: "us", title: "Estados Unidos", detail: "Usa el servidor americano (BR)", region: .br),
        FFRegionChoice(id: "na", title: "Norteamérica", detail: "Usa el servidor americano (BR)", region: .br),
        FFRegionChoice(id: "latam", title: "Sudamérica y LATAM", detail: "Usa el servidor americano (BR)", region: .br),
        FFRegionChoice(id: "sg", title: "Singapur y Asia", detail: "Servidor asiático", region: .sg),
        FFRegionChoice(id: "id", title: "Indonesia", detail: "Usa el servidor asiático (SG)", region: .sg),
        FFRegionChoice(id: "eu", title: "Europa y Oriente Medio", detail: "Usa el servidor asiático (SG)", region: .sg),
        FFRegionChoice(id: "ind", title: "India", detail: "Servidor de India", region: .ind),
    ]

    static let fallback = FFRegionChoice(id: "br", title: "Brasil",
                                         detail: "Servidor americano", region: .br)

    static func choice(for id: String?) -> FFRegionChoice? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    static func first(for region: FFRegion?) -> FFRegionChoice? {
        guard let region else { return nil }
        return all.first { $0.region == region }
    }
}

// MARK: - Prenda del outfit

struct FFClothing: Codable, Equatable, Identifiable {
    let id: String
    let type: String
    let name: String
    let imageURL: URL?
    /// El servidor sabe si esta prenda tiene malla 3D disponible. Por defecto
    /// `true` para respuestas antiguas que no traían el campo.
    let renderable: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case type
        case name
        case imageURL = "image_url"
        case renderable
    }

    init(id: String, type: String, name: String, imageURL: URL?, renderable: Bool = true) {
        self.id = id
        self.type = type
        self.name = name
        self.imageURL = imageURL
        self.renderable = renderable
    }

    /// Decodificación tolerante: los `id` del catálogo pueden llegar como número
    /// y `image_url` puede ser null o una URL no válida. Nunca se lanza por eso:
    /// una prenda sin imagen sigue siendo útil (nombre y tipo).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = FFDecode.string(container, .id) ?? ""
        type = FFDecode.string(container, .type) ?? ""
        name = FFDecode.string(container, .name) ?? ""
        imageURL = FFDecode.url(container, .imageURL)
        renderable = FFDecode.bool(container, .renderable, default: true)
    }
}

// MARK: - Respuesta de POST /api/ff/outfit

struct FFOutfit: Codable, Equatable {
    let ok: Bool
    let uid: String
    let region: String
    let nickname: String?
    let avatarID: String
    let outfitAvailable: Bool
    let clothes: [FFClothing]
    /// Cuántas prendas del outfit tienen malla 3D en el catálogo del servidor.
    let renderableCount: Int
    /// `true` cuando hay alguna prenda equipada sin malla 3D.
    let partial: Bool
    /// PNG 1024×1024 del outfit exacto (proveedor centralizado).
    let previewAvailable: Bool
    let previewImagePath: String?
    let glbURL: URL?
    let glbSHA256: String?
    let glbSize: Int?
    /// El servidor tiene catálogo pero aún no el GLB de esta combinación.
    let glbPending: Bool
    let updatedAt: TimeInterval?
    /// Modo DEMO explícito del servidor (`"demo": true`). No es un error: la UI
    /// lo muestra como `DEMO · OUTFIT` y el outfit se renderiza igual.
    let demo: Bool

    enum CodingKeys: String, CodingKey {
        case ok
        case uid
        case region
        case nickname
        case clothes
        case renderableCount = "renderable_count"
        case partial
        case avatarID = "avatar_id"
        case outfitAvailable = "outfit_available"
        case glbURL = "glb_url"
        case glbSHA256 = "glb_sha256"
        case glbSize = "glb_size"
        case glbPending = "glb_pending"
        case previewAvailable = "preview_available"
        case previewImagePath = "preview_image_url"
        case updatedAt = "updated_at"
        case demo
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        ok = FFDecode.bool(container, .ok, default: false)
        uid = FFDecode.string(container, .uid) ?? ""
        region = FFDecode.string(container, .region) ?? ""
        nickname = FFDecode.string(container, .nickname)
        avatarID = FFDecode.string(container, .avatarID) ?? ""
        outfitAvailable = FFDecode.bool(container, .outfitAvailable, default: false)
        if let list = try? container.decodeIfPresent([FFClothing].self, forKey: .clothes) {
            clothes = list
        } else {
            clothes = []
        }
        renderableCount = FFDecode.int(container, .renderableCount) ?? 0
        partial = FFDecode.bool(container, .partial, default: false)
        glbURL = FFDecode.url(container, .glbURL)
        glbSHA256 = FFDecode.string(container, .glbSHA256)?.lowercased()
        glbSize = FFDecode.int(container, .glbSize)
        glbPending = FFDecode.bool(container, .glbPending, default: false)
        previewAvailable = FFDecode.bool(container, .previewAvailable, default: false)
        previewImagePath = FFDecode.string(container, .previewImagePath)
        updatedAt = FFDecode.double(container, .updatedAt)
        demo = FFDecode.bool(container, .demo, default: false)
    }

    /// Clave estable de caché: avatar + conjunto exacto de prendas. No incluye el
    /// UID. En disco solo se guarda su SHA-256 (`OutfitCache.cacheKeyDigest`),
    /// nunca el `avatar_id` ni las prendas en claro.
    var cacheKey: String {
        let ids = clothes.map(\.id).filter { !$0.isEmpty }.sorted().joined(separator: ",")
        return "v1|\(avatarID)|\(ids)"
    }

    /// El servidor puede ensamblar el GLB bajo demanda (glb_pending).
    var awaitsServerAssembly: Bool { ok && !outfitAvailable && glbPending }

    /// Solo se descarga un GLB si el descriptor es coherente y seguro.
    var isGLBUsable: Bool {
        guard ok, outfitAvailable else { return false }
        guard let url = glbURL else { return false }
        let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?.path ?? url.path
        guard path.hasPrefix("/api/ff/") || url.scheme?.lowercased() == "https" else { return false }
        guard let hash = glbSHA256, hash.count == 64,
              hash.allSatisfy({ $0.isHexDigit }) else { return false }
        guard let size = glbSize, size > 0, size <= OutfitLimits.maxGLBBytes else { return false }
        return true
    }

    /// PNG de outfit válido para la vista 2D cuando no hay malla 3D.
    var isPreviewUsable: Bool {
        guard ok, previewAvailable else { return false }
        guard let path = previewImagePath, path.hasPrefix("/api/ff/") else { return false }
        return true
    }

    var displayName: String {
        if let nickname, !nickname.isEmpty { return nickname }
        return "Cuenta FF"
    }
}

// MARK: - Respuesta de POST /api/ff/link

struct FFAccountLink: Codable, Equatable {
    let ok: Bool
    let uid: String
    let region: String
    let nickname: String?
    let avatarID: String?
    let linkedAt: TimeInterval?
    /// Modo DEMO explícito del servidor (`"demo": true`). La app lo muestra en
    /// el chip y **no** persiste la identidad demo en Keychain.
    let demo: Bool
    /// Región real que reporta el proveedor (p. ej. "US", "ID", "IND").
    let accountRegion: String?
    /// Cómo se obtuvo el grupo: `upstream`, `cache`, `demo` o `manual`.
    let regionSource: String?

    enum CodingKeys: String, CodingKey {
        case ok
        case uid
        case region
        case nickname
        case avatarID = "avatar_id"
        case linkedAt = "linked_at"
        case demo
        case accountRegion = "account_region"
        case regionSource = "region_source"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        ok = FFDecode.bool(container, .ok, default: false)
        uid = FFDecode.string(container, .uid) ?? ""
        region = FFDecode.string(container, .region) ?? ""
        nickname = FFDecode.string(container, .nickname)
        avatarID = FFDecode.string(container, .avatarID)
        linkedAt = FFDecode.double(container, .linkedAt)
        demo = FFDecode.bool(container, .demo, default: false)
        accountRegion = FFDecode.string(container, .accountRegion)
        regionSource = FFDecode.string(container, .regionSource)
    }
}

// MARK: - UID

/// Reglas del identificador de Free Fire: 5...15 dígitos, sin letras.
/// `normalize` NO borra letras en silencio (un `12a345` debe fallar, no
/// convertirse en `12345`); `digitsOnly` sí filtra, pero solo para el campo de
/// texto mientras el usuario escribe.
enum FFUID {
    static let minLength = 5
    static let maxLength = 15

    static func normalize(_ raw: String) -> String {
        raw.filter { !$0.isWhitespace && $0 != "-" && $0 != "_" && $0 != "." }
    }

    static func digitsOnly(_ raw: String) -> String {
        let digits = raw.filter { $0.isASCII && $0.isNumber }
        return String(digits.prefix(maxLength))
    }

    static func isValid(_ uid: String) -> Bool {
        let clean = normalize(uid)
        guard clean.count >= minLength, clean.count <= maxLength else { return false }
        return clean.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Solo para UI y logs: nunca el UID completo.
    static func masked(_ uid: String) -> String {
        let clean = normalize(uid)
        guard clean.count > 4 else {
            return String(repeating: "•", count: max(1, clean.count))
        }
        return "•••••" + clean.suffix(4)
    }
}

// MARK: - Límites

enum OutfitLimits {
    /// 20 MB: por encima el coste de parsear/mantener el GLB en un iPhone no
    /// compensa y el servidor puede devolver un `glb_size` mayor.
    static let maxGLBBytes = 20 * 1024 * 1024
    static let maxCacheEntries = 6
    static let maxCacheBytes = 120 * 1024 * 1024
    static let requestTimeout: TimeInterval = 20
    static let resourceTimeout: TimeInterval = 45
    /// El vínculo ocurre dentro del login: no puede alargarlo como una descarga.
    static let linkTimeout: TimeInterval = 12
}

// MARK: - Errores tipados
//
// Un único enum para vínculo y outfit. `typealias OutfitError` conserva el
// nombre que usa el diseño de integración para no duplicar tipos.

enum FFError: LocalizedError, Equatable {
    case notLinked
    case invalidUID
    case regionInvalid
    case notFound
    case alreadyLinked
    case unauthorized
    /// El gate del servidor exige UDID/otra identidad que la app no pudo
    /// aportar (403 `ff_udid_required`): es un problema del servidor, no del UID.
    case udidRequired
    case rateLimited(Int)
    case network
    /// Timeout de cliente (12 s en el link): no es un UID inválido y no debe
    /// atrapar al usuario en el paso 3.
    case timedOut
    case server
    case upstream
    /// 503 `ff_api_not_configured`: la API key de Free Fire aún no está puesta.
    case apiNotConfigured
    /// 503 `ff_unavailable`: el proveedor de Free Fire no responde.
    case unavailable
    /// 404 `catalog_pending`: el catálogo de prendas aún no está poblado.
    case catalogPending
    case glbUnavailable
    case tooLarge(Int)
    case hashMismatch
    case invalidModel(String)
    case cacheFailure(String)
    case hostNotAllowed
    case cancelled

    var errorDescription: String? {
        switch self {
        case .notLinked:
            return "Vincula tu cuenta de Free Fire para ver tu outfit."
        case .invalidUID:
            return "El UID no es válido. Debe tener entre 5 y 15 dígitos."
        case .regionInvalid:
            return "Esa región no está disponible. Elige otra."
        case .notFound:
            return "No encontramos ese UID en la región seleccionada."
        case .alreadyLinked:
            return "Esta cuenta ya está vinculada con otro UID. Contacta con soporte."
        case .unauthorized:
            return "La sesión no autoriza esta operación. Vuelve a entrar."
        case .udidRequired:
            return "El servidor no pudo verificar este dispositivo para Free Fire. Contacta con soporte."
        case .rateLimited:
            return "Demasiadas consultas. Espera unos minutos."
        case .network:
            return "No se pudo conectar. Revisa tu conexión."
        case .timedOut:
            return "El servidor tardó demasiado en responder. Inténtalo de nuevo."
        case .server, .upstream:
            return "El servicio de Free Fire no responde. Inténtalo más tarde."
        case .apiNotConfigured:
            return "El servidor de Free Fire aún no está configurado."
        case .unavailable:
            return "El servicio de Free Fire no está disponible ahora mismo."
        case .catalogPending:
            return "Tu catálogo de prendas aún se está preparando."
        case .glbUnavailable:
            return "Tu outfit no está disponible en 3D todavía."
        case .tooLarge:
            return "El outfit supera el tamaño permitido."
        case .hashMismatch:
            return "El outfit descargado no es válido."
        case .invalidModel:
            return "El outfit no se pudo interpretar."
        case .cacheFailure:
            return "No se pudo guardar el outfit en caché."
        case .hostNotAllowed:
            return "El servidor envió una dirección de descarga no autorizada."
        case .cancelled:
            return nil
        }
    }

    /// ¿Se puede ofrecer "Entrar sin outfit" **con este error**?
    ///
    /// Regla de producto (B-FF2): todo estado degradado del servidor FF habilita
    /// la salida, porque el outfit es un extra y no puede bloquear el acceso.
    /// **Nunca** se ofrece para un rechazo de la cuenta: UID inválido,
    /// `uid_not_found`, `region_invalid` o `409 already_linked` con otro UID.
    ///
    /// `network` y `server` no están aquí a propósito: se habilitan cuando
    /// `AppState.ffLinkTransientFailures >= 2` (dos fallos consecutivos).
    var allowsOfflineSkip: Bool {
        switch self {
        case .apiNotConfigured,
             .unavailable,
             .upstream,
             .rateLimited,
             .catalogPending,
             .timedOut,
             .udidRequired:
            return true
        default:
            return false
        }
    }

    /// Fallos genéricos que no habilitan el skip al primer intento, pero sí
    /// tras dos consecutivos (contador en `AppState`).
    var countsTowardSkipEscalation: Bool {
        self == .network || self == .server
    }

    var isCancellation: Bool { self == .cancelled }

    /// Traduce el error HTTP del Estudio usando el `error` del cuerpo JSON
    /// (`serverCode`), que es el único sitio donde llegan los códigos `ff_*`.
    ///
    /// **Mapa único app↔servidor (M-FF1):** el servidor emite `ff_uid_invalid`,
    /// `ff_region_invalid`, `ff_not_found`… mientras el contrato antiguo de la
    /// app hablaba de `invalid_uid`, `region_invalid`, `uid_not_found`. Aquí se
    /// aceptan ambos alias, además de todos los estados degradados.
    static func from(remote: RemoteError) -> FFError {
        switch (remote.serverCode ?? "").lowercased() {
        // --- Rechazos de la cuenta: NO permiten entrar sin vincular. ---
        case "invalid_uid", "ff_uid_invalid":
            return .invalidUID
        case "uid_not_found", "ff_uid_not_found", "ff_not_found":
            return .notFound
        case "region_invalid", "ff_region_invalid":
            return .regionInvalid
        case "ff_already_linked", "already_linked":
            return .alreadyLinked
        case "ff_link_required", "link_required":
            return .notLinked
        // --- Estados degradados del servidor: sí permiten "Entrar sin outfit". ---
        case "rate_limited", "ff_rate_limited":
            if case .rateLimited(let retry) = remote.code { return .rateLimited(max(1, retry)) }
            return .rateLimited(60)
        case "ff_quota_exhausted":
            if case .rateLimited(let retry) = remote.code { return .rateLimited(max(1, retry)) }
            return .rateLimited(3600)
        case "catalog_pending", "ff_catalog_pending":
            return .catalogPending
        case "ff_api_not_configured":
            return .apiNotConfigured
        case "ff_unavailable",
             "ff_disabled",
             "ff_secure_storage_unavailable",
             "ff_circuit_open",
             "ff_budget_cache_only",
             "glb_build_unavailable":
            return .unavailable
        case "ff_upstream_error",
             "ff_upstream_timeout",
             "ff_upstream_bad_json",
             "ff_upstream_bad_asset",
             "ff_firewall_block",
             "ff_key_invalid",
             "ff_key_inactive":
            return .upstream
        case "ff_udid_required":
            return .udidRequired
        // --- Códigos sintéticos del cliente (no vienen del servidor). ---
        case "client_timeout":
            return .timedOut
        case "client_cancelled":
            return .cancelled
        case "client_too_large":
            return .tooLarge(OutfitLimits.maxGLBBytes)
        case "client_storage":
            return .cacheFailure("no se pudo guardar el temporal")
        default:
            break
        }
        switch remote.code {
        case .network:
            return .network
        case .unauthorized:
            return .unauthorized
        case .rateLimited(let retry):
            return .rateLimited(max(1, retry))
        case .server, .badResponse, .unknown:
            return .server
        default:
            return .server
        }
    }
}

typealias OutfitError = FFError

/// Texto corto para banners. Nunca incluye datos del usuario.
enum FFErrorText {
    static func message(for error: Error) -> String {
        if let ff = error as? FFError, let text = ff.errorDescription {
            return text
        }
        if let remote = error as? RemoteError {
            return FFError.from(remote: remote).errorDescription
                ?? "No se pudo vincular la cuenta. Inténtalo de nuevo."
        }
        if error is CancellationError {
            return "Operación cancelada."
        }
        return "No se pudo vincular la cuenta. Inténtalo de nuevo."
    }
}

// MARK: - Decodificación tolerante

/// Helpers privados del archivo: el contrato puede devolver números donde el
/// diseño espera strings (`avatar_id`, `id` de prenda, `linked_at`).
private enum FFDecode {
    static func string<K: CodingKey>(
        _ container: KeyedDecodingContainer<K>,
        _ key: K
    ) -> String? {
        if let value = try? container.decodeIfPresent(String.self, forKey: key) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
            return String(value)
        }
        if let value = try? container.decodeIfPresent(Double.self, forKey: key),
           value.isFinite {
            return String(Int(value))
        }
        return nil
    }

    static func bool<K: CodingKey>(
        _ container: KeyedDecodingContainer<K>,
        _ key: K,
        default fallback: Bool
    ) -> Bool {
        if let value = try? container.decodeIfPresent(Bool.self, forKey: key) {
            return value
        }
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
            return value != 0
        }
        return fallback
    }

    static func int<K: CodingKey>(
        _ container: KeyedDecodingContainer<K>,
        _ key: K
    ) -> Int? {
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
            return value
        }
        if let value = try? container.decodeIfPresent(Double.self, forKey: key),
           value.isFinite {
            return Int(value)
        }
        if let value = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(value)
        }
        return nil
    }

    static func double<K: CodingKey>(
        _ container: KeyedDecodingContainer<K>,
        _ key: K
    ) -> Double? {
        if let value = try? container.decodeIfPresent(Double.self, forKey: key),
           value.isFinite {
            return value
        }
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
            return Double(value)
        }
        if let value = try? container.decodeIfPresent(String.self, forKey: key) {
            return Double(value)
        }
        return nil
    }

    static func url<K: CodingKey>(
        _ container: KeyedDecodingContainer<K>,
        _ key: K
    ) -> URL? {
        guard let raw = string(container, key) else { return nil }
        guard let url = URL(string: raw) else { return nil }
        // El servidor puede responder con ruta relativa (`/api/ff/outfit.glb`)
        // o con un host interno/luci (http://127.0.0.1:8791) cuando está detrás
        // del túnel. En ambos casos la descarga se reconstruye contra
        // `RemoteConfig.studioBase` con la sesión; solo los CDN allowlisted
        // usan URL absoluta (y se exige https en `OutfitService.downloadPlan`).
        guard let scheme = url.scheme?.lowercased() else {
            return url.path.hasPrefix("/") ? url : nil
        }
        return (scheme == "https" || scheme == "http") ? url : nil
    }
}
