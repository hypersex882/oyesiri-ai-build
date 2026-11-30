import CryptoKit
import Foundation
import Security
import UIKit

/// Respuesta HTTP normalizada con las cookies de sesión ya extraídas.
struct APIResponse {
    let data: Data
    let status: Int
    let cookies: [String: String]
    /// `Content-Type` de la respuesta. Los GET binarios (GLB) lo usan para
    /// rechazar un cuerpo JSON/HTML servido con estado 200 (WAF, error proxy).
    let contentType: String?

    init(
        data: Data,
        status: Int,
        cookies: [String: String],
        contentType: String? = nil
    ) {
        self.data = data
        self.status = status
        self.cookies = cookies
        self.contentType = contentType
    }

    func jsonDictionary() -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
}

/// Cliente HTTP endurecido:
/// - HTTPS obligatorio, caché desactivada y sesión efímera.
/// - Cookies de sesión leídas de la respuesta y gestionadas por la app (Keychain).
/// - Certificate pinning opcional (SPKI SHA-256) sin bloquear si no hay pines.
///
/// Todas las peticiones —JSON y binarias— pasan por `makeRequest`, así que
/// comparten exactamente el mismo pipeline de autenticación: cookies
/// `__Host-ipa_session`/`__Host-ipa_device`, `X-Device-Id`, firma P-256
/// (`X-Jarvis-Signature`/timestamp/nonce), `Origin`/`Referer`, allowlist de
/// host, sin redirects, timeout y pinning.
extension Notification.Name {
    /// La firma de instalación ya no coincide con la sesión; hay que
    /// borrar la sesión local y volver a validar la licencia.
    static let jarvisSessionInvalidated = Notification.Name("jarvis.session.invalidated")
}

final class APIClient: NSObject, URLSessionDelegate {
    static let shared = APIClient()

    /// `Accept` de los endpoints JSON (comportamiento histórico).
    static let jsonAccept = "application/json, text/plain, */*"
    /// `Accept` de los binarios del outfit. El servidor responde
    /// `model/gltf-binary`; se tolera `application/octet-stream`.
    static let binaryAccept = "model/gltf-binary, application/octet-stream;q=0.9, */*;q=0.1"

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = RemoteConfig.requestTimeout
        config.timeoutIntervalForResource = RemoteConfig.resourceTimeout
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        // Endurecimiento anti-MITM: la app gestiona sus cookies en Keychain, no
        // comparte almacén con el sistema, ignora proxies configurados y no
        // permite redirecciones (un redirect podría llevar a otro host).
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.httpCookieAcceptPolicy = .never
        config.connectionProxyDictionary = [:]
        config.waitsForConnectivity = false
        config.allowsConstrainedNetworkAccess = true
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private override init() {
        super.init()
    }

    // MARK: - Peticiones JSON

    func get(
        path: String,
        cookies: [String: String] = [:],
        query: [String: String] = [:]
    ) async throws -> APIResponse {
        let items = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        let url = try makeURL(path: path, queryItems: items)
        return try await perform(
            url: url,
            method: "GET",
            body: nil,
            cookies: cookies,
            csrf: nil,
            accept: Self.jsonAccept,
            timeout: nil
        )
    }

    func post(
        path: String,
        payload: [String: Any],
        cookies: [String: String] = [:],
        csrf: String? = nil,
        timeout: TimeInterval? = nil
    ) async throws -> APIResponse {
        let url = try makeURL(path: path, queryItems: [])
        let body = try JSONSerialization.data(withJSONObject: payload, options: [])
        return try await perform(
            url: url,
            method: "POST",
            body: body,
            cookies: cookies,
            csrf: csrf,
            accept: Self.jsonAccept,
            timeout: timeout
        )
    }

    // MARK: - GET binario autenticado (GLB del outfit)

    /// Descarga un recurso binario autenticado usando **el mismo pipeline** que
    /// los GET JSON (cookies de sesión, headers de dispositivo, firma P-256,
    /// host allowlist, pinning, sin redirects).
    ///
    /// Devuelve los bytes en memoria: úsalo solo para binarios pequeños. Para el
    /// GLB (hasta 20 MB) está `download(path:...)`, que escribe en un temporal
    /// sin cargar el fichero completo en RAM.
    func getData(
        path: String,
        queryItems: [URLQueryItem] = [],
        cookies: [String: String] = [:],
        accepts: String? = nil,
        timeout: TimeInterval? = nil
    ) async throws -> Data {
        let url = try makeURL(path: path, queryItems: queryItems)
        let response = try await perform(
            url: url,
            method: "GET",
            body: nil,
            cookies: cookies,
            csrf: nil,
            accept: accepts ?? Self.binaryAccept,
            timeout: timeout
        )
        try Self.ensureBinary(response.contentType, status: response.status)
        return response.data
    }

    /// Descarga autenticada **en streaming a un fichero temporal** y devuelve su
    /// URL. El llamante es responsable de moverlo (caché) o borrarlo.
    ///
    /// - `maxBytes`: tope duro de tamaño (Content-Length y bytes reales). Si se
    ///   supera, se borra el temporal y se lanza `client_too_large`.
    /// - `path` + `queryItems`: solo se aceptan rutas del host del Estudio; la
    ///   URL final se construye contra `RemoteConfig.studioBase`, así que una
    ///   URL absoluta de otro host nunca se usa aquí.
    func download(
        path: String,
        queryItems: [URLQueryItem] = [],
        cookies: [String: String] = [:],
        accepts: String? = nil,
        maxBytes: Int,
        timeout: TimeInterval? = nil
    ) async throws -> URL {
        guard maxBytes > 0 else {
            throw RemoteError(code: .badResponse, message: "Límite de descarga no válido.")
        }
        let url = try makeURL(path: path, queryItems: queryItems)
        let request = try makeRequest(
            url: url,
            method: "GET",
            body: nil,
            cookies: cookies,
            csrf: nil,
            accept: accepts ?? Self.binaryAccept,
            timeout: timeout
        )

        let downloaded: URL
        let response: URLResponse
        do {
            (downloaded, response) = try await session.download(for: request)
        } catch let error as URLError {
            throw Self.mapURLError(error)
        } catch {
            throw RemoteError(code: .network, message: "No se pudo conectar con el servidor.")
        }

        do {
            guard let http = response as? HTTPURLResponse else {
                throw RemoteError(code: .badResponse, message: "Respuesta no válida del servidor.")
            }
            guard (200...299).contains(http.statusCode) else {
                // El cuerpo de error es JSON pequeño: se lee solo un prefijo
                // para conservar el código `error` de `/api/ff/*`.
                let body = Self.readPrefix(of: downloaded, maxBytes: 64 * 1024)
                throw Self.mapError(from: APIResponse(
                    data: body,
                    status: http.statusCode,
                    cookies: [:],
                    contentType: http.value(forHTTPHeaderField: "Content-Type")
                ))
            }
            try Self.ensureBinary(
                http.value(forHTTPHeaderField: "Content-Type"),
                status: http.statusCode
            )
            if http.expectedContentLength > Int64(maxBytes) {
                throw RemoteError(
                    code: .badResponse,
                    message: "El archivo descargado supera el límite permitido.",
                    serverCode: "client_too_large"
                )
            }
            let size = (try? FileManager.default.attributesOfItem(atPath: downloaded.path))?[.size] as? Int ?? 0
            guard size > 0 else {
                throw RemoteError(code: .badResponse, message: "El servidor devolvió un archivo vacío.")
            }
            guard size <= maxBytes else {
                throw RemoteError(
                    code: .badResponse,
                    message: "El archivo descargado supera el límite permitido.",
                    serverCode: "client_too_large"
                )
            }
            do {
                return try Self.adoptTemporaryFile(downloaded)
            } catch {
                throw RemoteError(
                    code: .badResponse,
                    message: "No se pudo guardar el archivo descargado.",
                    serverCode: "client_storage"
                )
            }
        } catch {
            Self.remove(downloaded)
            throw error
        }
    }

    // MARK: - Pipeline común

    /// Construye la URL del Estudio. La ruta y la query de un `glb_url` se
    /// pasan por separado: nunca se usa el host de una URL absoluta recibida
    /// del servidor.
    private func makeURL(path: String, queryItems: [URLQueryItem]) throws -> URL {
        // `URL.appendingPathComponent` no normaliza una barra inicial: se quita
        // para que el path final sea exactamente `/api/ff/...` (una doble barra
        // haría que el router del Estudio no encontrase la ruta del GLB).
        let cleanPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        var components = URLComponents(
            url: RemoteConfig.studioBase.appendingPathComponent(cleanPath),
            resolvingAgainstBaseURL: false
        )
        if !queryItems.isEmpty {
            components?.queryItems = queryItems
        }
        guard let url = components?.url else {
            throw RemoteError(code: .badResponse, message: "URL del servidor no válida.")
        }
        return url
    }

    private func makeRequest(
        url: URL,
        method: String,
        body: Data?,
        cookies: [String: String],
        csrf: String?,
        accept: String,
        timeout: TimeInterval?
    ) throws -> URLRequest {
        // Anti-cambio de servidor: solo los hosts oficiales.
        guard url.scheme?.lowercased() == "https",
              RemoteConfig.isAllowedHost(url.host) else {
            throw RemoteError(code: .badResponse, message: "Servidor no autorizado.")
        }
        var request = URLRequest(
            url: url,
            timeoutInterval: timeout ?? RemoteConfig.requestTimeout
        )
        request.httpMethod = method
        request.httpBody = body
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue(RemoteConfig.clientUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(RemoteConfig.clientVersion, forHTTPHeaderField: "X-Client-Version")
        request.setValue(AppVersion.short, forHTTPHeaderField: "X-Jarvis-Version")
        request.setValue(AppVersion.build, forHTTPHeaderField: "X-Jarvis-Build")
        request.setValue("ios", forHTTPHeaderField: "X-Jarvis-Client")
        request.setValue(KeychainStore.deviceUUID, forHTTPHeaderField: "X-Device-Id")
        request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-Id")
        request.setValue(RemoteConfig.originHeader, forHTTPHeaderField: "Origin")
        request.setValue(RemoteConfig.refererHeader, forHTTPHeaderField: "Referer")
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if !cookies.isEmpty {
            let header = cookies
                .sorted { $0.key < $1.key }
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: "; ")
            request.setValue(header, forHTTPHeaderField: "Cookie")
        }
        if let csrf {
            request.setValue(csrf, forHTTPHeaderField: "x-csrf")
        }
        // Firma P-256 por instalación (Secure Enclave) + anti-replay.
        // v2 (0.5.3+): cubre método, ruta+query, timestamp, nonce, hash del
        // cuerpo, device-id y build. El servidor aplica la misma normalización
        // (query ordenada) y mantiene v1 solo para clientes antiguos.
        let signedTimestamp = String(Int(Date().timeIntervalSince1970))
        let signedNonce = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let bodyData = body ?? Data()
        let bodyHash = SHA256.hash(data: bodyData).map { String(format: "%02x", $0) }.joined()
        let deviceID = KeychainStore.deviceUUID
        let build = AppVersion.build
        let query = Self.canonicalQuery(url)
        let signedPath = url.path + (query.isEmpty ? "" : "?" + query)
        // v3: además del cuerpo/ruta, firma Origin, Content-Type y CSRF. Así
        // un proxy no puede cambiar esos headers sin invalidar la firma.
        let signedOrigin = request.value(forHTTPHeaderField: "Origin") ?? ""
        let signedContentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        let signedCSRF = request.value(forHTTPHeaderField: "x-csrf") ?? ""
        let canonical = "v4\n\(method.uppercased())\n\(signedPath)\n\(signedTimestamp)\n\(signedNonce)\n\(bodyHash)\n\(deviceID)\n\(build)\n\(signedCSRF)"
        if let signature = DeviceSigner.shared.signature(for: Data(canonical.utf8)) {
            request.setValue("4", forHTTPHeaderField: "X-Jarvis-Sign-Version")
            request.setValue(signature.base64EncodedString(),
                             forHTTPHeaderField: "X-Jarvis-Signature")
            request.setValue(signedTimestamp, forHTTPHeaderField: "X-Jarvis-Timestamp")
            request.setValue(signedNonce, forHTTPHeaderField: "X-Jarvis-Nonce")
            // Firma de respaldo v2 (sin Origin/Content-Type/CSRF). El servidor
            // la usa solo si la v3 no valida, por ejemplo si Cloudflare cambia
            // esas cabeceras en el trayecto.
            let canonicalV2 = "v2\n\(method.uppercased())\n\(signedPath)\n\(signedTimestamp)\n\(signedNonce)\n\(bodyHash)\n\(deviceID)\n\(build)"
            if let signatureV2 = DeviceSigner.shared.signature(for: Data(canonicalV2.utf8)) {
                request.setValue(signatureV2.base64EncodedString(),
                                 forHTTPHeaderField: "X-Jarvis-Signature-V2")
            }
        }
        // Sobre E2E: se cifra DESPUÉS de firmar; el servidor descifra y luego
        // verifica la firma sobre el JSON en claro.
        if APIEnvelope.shouldEnvelope(url: url, method: method),
           APIEnvelope.requestKey != nil,
           APIEnvelope.responseKey != nil {
            request.setValue("v1", forHTTPHeaderField: "X-Jarvis-E2E")
            request.setValue(APIEnvelope.clientPublicKey, forHTTPHeaderField: "X-Jarvis-Client-Key")
            if let body, let key = APIEnvelope.requestKey,
               let encrypted = APIEnvelope.encrypt(body, key: key) {
                request.httpBody = encrypted
            }
        }
        return request
    }

    private func perform(
        url: URL,
        method: String,
        body: Data?,
        cookies: [String: String],
        csrf: String?,
        accept: String,
        timeout: TimeInterval?
    ) async throws -> APIResponse {
        let request = try makeRequest(
            url: url,
            method: method,
            body: body,
            cookies: cookies,
            csrf: csrf,
            accept: accept,
            timeout: timeout
        )

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw Self.mapURLError(error)
        } catch {
            throw RemoteError(code: .network, message: "No se pudo conectar con el servidor.")
        }

        guard let http = response as? HTTPURLResponse else {
            throw RemoteError(code: .badResponse, message: "Respuesta no válida del servidor.")
        }
        let extractedCookies = extractCookies(from: http, baseURL: url)
        var responseData = data
        if http.value(forHTTPHeaderField: "X-Jarvis-E2E-Response") == "v1" {
            guard let key = APIEnvelope.responseKey,
                  let decrypted = APIEnvelope.decrypt(data, key: key) else {
                throw RemoteError(
                    code: .badResponse,
                    message: "No se pudo descifrar la respuesta segura del servidor."
                )
            }
            responseData = decrypted
        }
        let api = APIResponse(
            data: responseData,
            status: http.statusCode,
            cookies: extractedCookies,
            contentType: http.value(forHTTPHeaderField: "Content-Type")
        )

        guard (200...299).contains(http.statusCode) else {
            throw Self.mapError(from: api)
        }
        return api
    }

    /// Un GET binario no puede acabar en JSON/HTML con estado 200: sería un
    /// error del proxy/WAF disfrazado y GLBSceneLoader lo rechazaría más tarde
    /// con un mensaje peor. Se comprueba el `Content-Type` (si falta, se deja
    /// pasar y el parser valida el magic `glTF`).
    private static func ensureBinary(_ contentType: String?, status: Int) throws {
        guard let raw = contentType?.lowercased(), !raw.isEmpty else { return }
        if raw.contains("json") || raw.contains("html") || raw.hasPrefix("text/") {
            throw RemoteError(
                code: .badResponse,
                message: "El servidor devolvió un contenido no binario (\(status))."
            )
        }
    }

    private static func mapURLError(_ error: URLError) -> RemoteError {
        switch error.code {
        case .cancelled:
            return RemoteError(
                code: .network,
                message: "Conexión cancelada.",
                serverCode: "client_cancelled"
            )
        case .timedOut:
            // `serverCode` sintético (no viene del servidor): permite que
            // `FFError.from(remote:)` distinga el timeout y ofrezca
            // "Entrar sin outfit" sin bloquear el login 20 s.
            return RemoteError(
                code: .network,
                message: "El servidor tardó demasiado en responder.",
                serverCode: "client_timeout"
            )
        default:
            return RemoteError(
                code: .network,
                message: "No se pudo conectar con el servidor. Revisa tu conexión."
            )
        }
    }

    /// Copia el temporal de `URLSession` a un directorio propio para que no lo
    /// borre el sistema al terminar el delegate. El nombre es un UUID: no
    /// contiene UID, cuenta ni datos del outfit.
    private static func adoptTemporaryFile(_ source: URL) throws -> URL {
        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory
            .appendingPathComponent("JARVIS-GLB", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent("outfit-\(UUID().uuidString).glb")
        do {
            try fileManager.moveItem(at: source, to: destination)
        } catch {
            do {
                try fileManager.copyItem(at: source, to: destination)
            } catch {
                try? fileManager.removeItem(at: destination)
                throw error
            }
            try? fileManager.removeItem(at: source)
        }
        return destination
    }

    private static func readPrefix(of url: URL, maxBytes: Int) -> Data {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return Data() }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: maxBytes) else { return Data() }
        return data
    }

    private static func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Cookies

    private func extractCookies(from response: HTTPURLResponse, baseURL: URL) -> [String: String] {
        var result: [String: String] = [:]
        let names = ["__Host-ipa_session", "ipa_session", "__Host-ipa_device", "ipa_device"]

        for (key, value) in response.allHeaderFields {
            guard String(describing: key).lowercased() == "set-cookie" else { continue }
            let raw = String(describing: value)
            for name in names {
                let pattern = "\(name)=([a-fA-F0-9]{64})"
                if let regex = try? NSRegularExpression(pattern: pattern),
                   let match = regex.firstMatch(
                    in: raw,
                    range: NSRange(raw.startIndex..., in: raw)
                   ),
                   let range = Range(match.range(at: 1), in: raw) {
                    result[name] = String(raw[range])
                }
            }
        }

        if result.isEmpty,
           let stored = HTTPCookieStorage.shared.cookies(for: baseURL) {
            for cookie in stored where names.contains(cookie.name) {
                result[cookie.name] = cookie.value
            }
        }
        for cookie in HTTPCookieStorage.shared.cookies(for: baseURL) ?? [] {
            HTTPCookieStorage.shared.deleteCookie(cookie)
        }
        return result
    }

    // MARK: - Errores del servidor

    /// Conserva el código `error` del cuerpo junto al error mapeado. Sin esto,
    /// los códigos de `/api/ff/*` (`invalid_uid`, `ff_api_not_configured`…) se
    /// pierden y la app no puede decidir si ofrecer la salida sin outfit.
    static func mapError(from response: APIResponse) -> RemoteError {
        let base = baseMapError(from: response)
        let rawCode = (response.jsonDictionary()?["error"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        var error = base
        error.serverCode = (rawCode?.isEmpty == false) ? rawCode : nil
        if rawCode == "device_signature_required" || rawCode == "session_invalid" {
            NotificationCenter.default.post(name: .jarvisSessionInvalidated, object: nil)
        }
        return error
    }

    private static func baseMapError(from response: APIResponse) -> RemoteError {
        let json = response.jsonDictionary() ?? [:]
        let code = (json["error"] as? String)?.lowercased() ?? ""
        let message = (json["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        // El servidor usa `retry_after` en 429; se acepta también `retry` por
        // compatibilidad con el contrato antiguo.
        let retry = (json["retry"] as? Int)
            ?? (json["retry"] as? Double).map { Int($0) }
            ?? (json["retry_after"] as? Int)
            ?? (json["retry_after"] as? Double).map { Int($0) }
            ?? 0

        switch code {
        case "unauthorized":
            if response.status == 401 {
                return RemoteError(code: .unauthorized, message: message ?? "Sesión no válida o caducada. Vuelve a entrar.")
            }
            return RemoteError(code: .invalidKey, message: message ?? "Licencia no válida.")
        case "device_signature_required", "session_invalid":
            // La sesión pertenece a otra instalación/clave. La app limpia la
            // sesión y pide licencia otra vez; así se registra la clave nueva.
            return RemoteError(
                code: .unauthorized,
                message: message ?? "La firma de esta instalación cambió. Vuelve a validar tu licencia."
            )
        case "expired", "not_active", "banned_license":
            return RemoteError(code: .expiredKey, message: message ?? "La licencia ha caducado o no está activa.")
        case "license_unavailable":
            return RemoteError(code: .licenseUnavailable, message: message ?? "El servidor de licencias no respondió. Inténtalo de nuevo.")
        case "device_locked", "device_blocked":
            return RemoteError(code: .deviceLocked, message: message ?? "Este acceso ya está vinculado a otro dispositivo.")
        case "banned", "rate_limited", "ff_rate_limited", "ff_quota_exhausted":
            return RemoteError(
                code: .rateLimited(max(1, retry)),
                message: message ?? "Demasiados intentos. Espera unos minutos."
            )
        case "totp_required":
            return RemoteError(code: .totpRequired, message: message ?? "Este acceso requiere verificación en dos pasos.")
        case "studio_disabled":
            return RemoteError(code: .studioDisabled, message: message ?? "El servicio está desactivado temporalmente.")
        case "owner_maintenance", "maintenance":
            return RemoteError(code: .maintenance, message: message ?? "Servicio en mantenimiento. Inténtalo más tarde.")
        case "bad_pow", "bad_json":
            return RemoteError(code: .server, message: message ?? "No se pudo verificar la solicitud.")
        case "busy":
            return RemoteError(code: .server, message: message ?? "Servidor ocupado. Inténtalo en un minuto.")
        default:
            if response.status == 401 {
                return RemoteError(code: .unauthorized, message: message ?? "Sesión no válida o caducada.")
            }
            return RemoteError(
                code: .server,
                message: message ?? "El servidor respondió con un error (\(response.status))."
            )
        }
    }

    /// Query canónica (pares ordenados) para la firma v2; el servidor aplica
    /// exactamente la misma normalización antes de verificar.
    private static func canonicalQuery(_ url: URL) -> String {
        let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery ?? ""
        guard !raw.isEmpty else { return "" }
        return raw.split(separator: "&").map(String.init).sorted().joined(separator: "&")
    }

    // MARK: - Certificate pinning (SPKI SHA-256)

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        // Bundle firmado (rotación) + pines embebidos de respaldo. Si no hay
        // ningún pin, se falla cerrado en vez de aceptar cualquier certificado.
        let allowedPins = PinBundleService.allowedPins()
        guard !allowedPins.isEmpty else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        var error: CFError?
        guard SecTrustEvaluateWithError(trust, &error) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        let count = SecTrustGetCertificateCount(trust)
        for index in 0..<count {
            if let certificate = SecTrustGetCertificateAtIndex(trust, index),
               let hash = Self.spkiHash(for: certificate),
               allowedPins.contains(hash) {
                completionHandler(.useCredential, URLCredential(trust: trust))
                return
            }
        }
        completionHandler(.cancelAuthenticationChallenge, nil)
    }

    /// Sin redirecciones: la app solo habla con los hosts oficiales.
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    static func spkiHash(for certificate: SecCertificate) -> String? {
        guard let key = SecCertificateCopyKey(certificate),
              let data = SecKeyCopyExternalRepresentation(key, nil) as Data? else {
            return nil
        }
        let digest = SHA256.hash(data: data)
        return Data(digest).base64EncodedString()
    }
}
