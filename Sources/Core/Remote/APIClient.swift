import CryptoKit
import Foundation
import Security
import UIKit

/// Respuesta HTTP normalizada con las cookies de sesión ya extraídas.
struct APIResponse {
    let data: Data
    let status: Int
    let cookies: [String: String]

    func jsonDictionary() -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
}

/// Cliente HTTP endurecido:
/// - HTTPS obligatorio, caché desactivada y sesión efímera.
/// - Cookies de sesión leídas de la respuesta y gestionadas por la app (Keychain).
/// - Certificate pinning opcional (SPKI SHA-256) sin bloquear si no hay pines.
final class APIClient: NSObject, URLSessionDelegate {
    static let shared = APIClient()

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = RemoteConfig.requestTimeout
        config.timeoutIntervalForResource = RemoteConfig.requestTimeout + 12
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

    // MARK: - Peticiones

    func get(
        path: String,
        cookies: [String: String] = [:],
        query: [String: String] = [:]
    ) async throws -> APIResponse {
        var components = URLComponents(
            url: RemoteConfig.studioBase.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        )
        if !query.isEmpty {
            components?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components?.url else {
            throw RemoteError(code: .badResponse, message: "URL del servidor no válida.")
        }
        return try await perform(url: url, method: "GET", body: nil, cookies: cookies, csrf: nil)
    }

    func post(
        path: String,
        payload: [String: Any],
        cookies: [String: String] = [:],
        csrf: String? = nil
    ) async throws -> APIResponse {
        let url = RemoteConfig.studioBase.appendingPathComponent(path)
        let body = try JSONSerialization.data(withJSONObject: payload, options: [])
        return try await perform(url: url, method: "POST", body: body, cookies: cookies, csrf: csrf)
    }

    private func perform(
        url: URL,
        method: String,
        body: Data?,
        cookies: [String: String],
        csrf: String?
    ) async throws -> APIResponse {
        // Anti-cambio de servidor: solo los hosts oficiales.
        guard url.scheme?.lowercased() == "https",
              RemoteConfig.isAllowedHost(url.host) else {
            throw RemoteError(code: .badResponse, message: "Servidor no autorizado.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue(RemoteConfig.clientUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(RemoteConfig.clientVersion, forHTTPHeaderField: "X-Client-Version")
        request.setValue(AppVersion.short, forHTTPHeaderField: "X-Jarvis-Version")
        request.setValue(AppVersion.build, forHTTPHeaderField: "X-Jarvis-Build")
        request.setValue("ios", forHTTPHeaderField: "X-Jarvis-Client")
        request.setValue(KeychainStore.deviceUUID, forHTTPHeaderField: "X-Device-Id")
        request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-Id")
        request.setValue("https://estudio.hypersexresellers.com", forHTTPHeaderField: "Origin")
        request.setValue("https://estudio.hypersexresellers.com/", forHTTPHeaderField: "Referer")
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
        // Firma P-256 por instalación (Secure Enclave) + timestamp/nonce.
        let signedTimestamp = String(Int(Date().timeIntervalSince1970))
        let signedNonce = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let bodyData = body ?? Data()
        let bodyHash = SHA256.hash(data: bodyData).map { String(format: "%02x", $0) }.joined()
        let canonical = "\(method.uppercased())\n\(url.path)\n\(signedTimestamp)\n\(signedNonce)\n\(bodyHash)"
        if let signature = DeviceSigner.shared.signature(for: Data(canonical.utf8)) {
            request.setValue(signature.base64EncodedString(),
                             forHTTPHeaderField: "X-Jarvis-Signature")
            request.setValue(signedTimestamp, forHTTPHeaderField: "X-Jarvis-Timestamp")
            request.setValue(signedNonce, forHTTPHeaderField: "X-Jarvis-Nonce")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            if error.code == .cancelled {
                throw RemoteError(code: .network, message: "Conexión cancelada.")
            }
            throw RemoteError(
                code: .network,
                message: "No se pudo conectar con el servidor. Revisa tu conexión."
            )
        } catch {
            throw RemoteError(code: .network, message: "No se pudo conectar con el servidor.")
        }

        guard let http = response as? HTTPURLResponse else {
            throw RemoteError(code: .badResponse, message: "Respuesta no válida del servidor.")
        }
        let extractedCookies = extractCookies(from: http, baseURL: url)
        let api = APIResponse(data: data, status: http.statusCode, cookies: extractedCookies)

        guard (200...299).contains(http.statusCode) else {
            throw Self.mapError(from: api)
        }
        return api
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

    static func mapError(from response: APIResponse) -> RemoteError {
        let json = response.jsonDictionary() ?? [:]
        let code = (json["error"] as? String)?.lowercased() ?? ""
        let message = (json["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let retry = (json["retry"] as? Int) ?? (json["retry"] as? Double).map { Int($0) } ?? 0

        switch code {
        case "unauthorized":
            if response.status == 401 {
                return RemoteError(code: .unauthorized, message: message ?? "Sesión no válida o caducada. Vuelve a entrar.")
            }
            return RemoteError(code: .invalidKey, message: message ?? "Licencia no válida.")
        case "expired", "not_active", "banned_license":
            return RemoteError(code: .expiredKey, message: message ?? "La licencia ha caducado o no está activa.")
        case "license_unavailable":
            return RemoteError(code: .licenseUnavailable, message: message ?? "El servidor de licencias no respondió. Inténtalo de nuevo.")
        case "device_locked", "device_blocked":
            return RemoteError(code: .deviceLocked, message: message ?? "Este acceso ya está vinculado a otro dispositivo.")
        case "banned", "rate_limited":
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
        guard !RemoteConfig.pinnedSPKI.isEmpty else {
            completionHandler(.performDefaultHandling, nil)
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
               RemoteConfig.pinnedSPKI.contains(hash) {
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
