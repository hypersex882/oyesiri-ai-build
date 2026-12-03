import CryptoKit
import Foundation

/// Servicio de autenticación contra el servidor del Estudio.
/// Protocolo: challenge anti-bot (PoW SHA-256) + auth con licencia `Jrv-...` (o `Hyp-` antigua).
/// La clave nunca se guarda: solo el resultado de la sesión en Keychain.
final class AuthService {
    static let shared = AuthService()

    private let client = APIClient.shared

    // MARK: - Login

    func login(key rawKey: String, udid: String? = nil) async throws -> RemoteSession {
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard RemoteConfig.isValidLicenseFormat(trimmed) else {
            // Mensaje genérico: nunca revelar prefijo, longitud ni estructura.
            throw RemoteError(
                code: .invalidKey,
                message: "Clave incorrecta. Revísala en el panel."
            )
        }
        let key = trimmed.uppercased()

        let challengeResponse = try await client.get(path: RemoteConfig.challengePath)
        let challengeJSON = challengeResponse.jsonDictionary() ?? [:]
        guard let challenge = challengeJSON["challenge"] as? String,
              let difficulty = challengeJSON["difficulty"] as? Int else {
            throw RemoteError(code: .badResponse, message: "El servidor no devolvió un desafío válido.")
        }
        // El challenge puede anunciar el 2FA del owner, pero NO aplica a las
        // licencias: el servidor solo exige TOTP al código maestro. Antes se
        // abortaba aquí y bloqueaba cualquier login con licencia.

        let nonce = try await Task.detached(priority: .userInitiated) {
            try Self.solveProofOfWork(challenge: challenge, difficulty: difficulty)
        }.value

        var payload: [String: Any] = [
            "code": key, "challenge": challenge, "nonce": nonce, "totp": "",
            "device_public_key": DeviceSigner.shared.publicKeyBase64,
            "device_agreement_public_key": DeviceAgreement.shared.publicKeyBase64
        ]
        if let udid, !udid.isEmpty {
            payload["udid"] = udid
        }
        let authResponse = try await client.post(
            path: RemoteConfig.sessionPath,
            payload: payload
        )
        let authJSON = authResponse.jsonDictionary() ?? [:]
        guard authJSON["ok"] as? Bool == true,
              let csrf = authJSON["csrf"] as? String,
              !csrf.isEmpty else {
            throw RemoteError(code: .badResponse, message: "Respuesta de autenticación no válida.")
        }

        let session = try makeSession(
            from: authJSON,
            cookies: authResponse.cookies,
            key: key,
            udid: udid
        )
        guard session.deviceKeyBound else {
            throw RemoteError(code: .compromised,
                              message: "El servidor no registró la clave Secure Enclave de esta instalación.")
        }
        SessionStore.shared.save(session)
        await registerAgreement(session: session)
        return session
    }

    // MARK: - Acceso por UDID

    struct UDIDAccessState {
        let status: String
        let required: Bool
        let name: String
    }

    func requestUDIDAccess(udid: String, name: String = "Cliente JARVIS", key: String) async throws -> UDIDAccessState {
        let response = try await client.post(
            path: RemoteConfig.udidRequestPath,
            payload: ["udid": udid, "name": name, "code": key]
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(
                code: .server,
                message: (json["message"] as? String) ?? "No se pudo registrar el UDID."
            )
        }
        return UDIDAccessState(
            status: (json["status"] as? String) ?? "pending",
            required: (json["require_udid_access"] as? Bool) ?? false,
            name: name
        )
    }

    func fetchUDIDAccessStatus(udid: String, key: String) async throws -> UDIDAccessState {
        // POST: la licencia no viaja en la query string (no queda en logs/proxies).
        let response = try await client.post(
            path: RemoteConfig.udidStatusPath,
            payload: ["udid": udid, "code": key]
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(
                code: .server,
                message: (json["message"] as? String) ?? "No se pudo consultar el UDID."
            )
        }
        return UDIDAccessState(
            status: (json["status"] as? String) ?? "unknown",
            required: (json["require_udid_access"] as? Bool) ?? false,
            name: (json["name"] as? String) ?? ""
        )
    }

    // MARK: - Sesión

    func restore() -> RemoteSession? {
        SessionStore.shared.load()
    }

    /// Revalida la sesión contra el servidor. Si caduca lanza `.unauthorized`.
    func refresh(session: RemoteSession) async throws -> RemoteSession {
        let response = try await client.get(
            path: RemoteConfig.authPath,
            cookies: cookies(for: session)
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(code: .unauthorized, message: "La sesión ya no es válida. Vuelve a entrar.")
        }
        let refreshed = try makeSession(
            from: json, cookies: response.cookies, key: nil,
            previous: session, udid: session.udid
        )
        guard refreshed.deviceKeyBound else {
            throw RemoteError(code: .unauthorized,
                              message: "La sesión no está ligada a una clave Secure Enclave.")
        }
        SessionStore.shared.save(refreshed)
        await registerAgreement(session: refreshed)
        return refreshed
    }

    /// Registra en el servidor la clave pública de acuerdo P-256 de esta
    /// instalación. La petición va firmada con la clave de dispositivo y CSRF:
    /// sin ellas, el servidor no cambia la clave (evita secuestro de sesión).
    func registerAgreement(session: RemoteSession) async {
        let key = DeviceAgreement.shared.publicKeyBase64
        guard !key.isEmpty else { return }
        _ = try? await client.post(
            path: RemoteConfig.agreementPath,
            payload: ["device_agreement_public_key": key],
            cookies: cookies(for: session),
            csrf: session.csrf
        )
    }

    func logout(session: RemoteSession?) async {
        if let session {
            _ = try? await client.post(
                path: RemoteConfig.logoutPath,
                payload: [:],
                cookies: cookies(for: session),
                csrf: session.csrf
            )
        }
        SessionStore.shared.clear()
    }

    // MARK: - Interno

    func cookies(for session: RemoteSession) -> [String: String] {
        var result: [String: String] = ["__Host-ipa_session": session.sessionToken]
        if !session.deviceToken.isEmpty {
            result["__Host-ipa_device"] = session.deviceToken
        }
        return result
    }

    private func makeSession(
        from json: [String: Any],
        cookies: [String: String],
        key: String?,
        previous: RemoteSession? = nil,
        udid: String? = nil
    ) throws -> RemoteSession {
        let sessionToken = cookies["__Host-ipa_session"]
            ?? cookies["ipa_session"]
            ?? previous?.sessionToken
        guard let sessionToken, !sessionToken.isEmpty else {
            throw RemoteError(code: .badResponse, message: "El servidor no entregó una sesión válida.")
        }
        let deviceToken = cookies["__Host-ipa_device"]
            ?? cookies["ipa_device"]
            ?? previous?.deviceToken
            ?? ""
        let csrf = (json["csrf"] as? String) ?? previous?.csrf ?? ""
        guard !csrf.isEmpty else {
            throw RemoteError(code: .badResponse, message: "El servidor no entregó el token CSRF.")
        }
        let expiresIn = (json["expires_in"] as? Double) ?? Double(json["expires_in"] as? Int ?? 0)
        let previousLicense = previous?.license
        let license = Self.makeLicense(
            from: json["license"] as? [String: Any],
            key: key,
            previous: previousLicense
        )
        let deviceKeyBound = (json["device_key_bound"] as? Bool) ?? previous?.deviceKeyBound ?? false
        let role = (json["role"] as? String) ?? previous?.role ?? "user"
        let owner = (json["owner"] as? Bool) ?? previous?.owner ?? false
        let name = (json["name"] as? String) ?? previous?.name ?? "Cliente"
        let sessionId = (json["session"] as? String) ?? previous?.sessionId ?? ""

        return RemoteSession(
            sessionToken: sessionToken,
            deviceToken: deviceToken,
            csrf: csrf,
            role: role,
            owner: owner,
            name: name,
            license: license,
            expiresAt: expiresIn > 0 ? Date().addingTimeInterval(expiresIn).timeIntervalSince1970 : (previous?.expiresAt ?? 0),
            sessionId: sessionId,
            savedAt: Date().timeIntervalSince1970,
            studioAvailable: true,
            udid: udid ?? previous?.udid,
            deviceKeyBound: deviceKeyBound
        )
    }

    private static func makeLicense(
        from raw: [String: Any]?,
        key: String?,
        previous: RemoteLicense?
    ) -> RemoteLicense? {
        guard let raw else { return previous }
        let plan = (raw["plan"] as? String) ?? previous?.plan ?? ""
        let note = (raw["note"] as? String) ?? previous?.note ?? ""
        let expires = (raw["expires_at"] as? Double) ?? Double(raw["expires_at"] as? Int ?? 0)
        let masked: String
        if let key {
            masked = RemoteConfig.maskLicenseKey(key)
        } else {
            // Máscaras antiguas guardadas en la sesión podían incluir el
            // prefijo de la clave: se normalizan al leerlas.
            masked = RemoteConfig.sanitizedLicenseMask(previous?.keyMasked ?? "")
        }
        return RemoteLicense(
            plan: plan,
            note: note,
            expiresAt: expires,
            keyMasked: masked
        )
    }

    // MARK: - Proof of work

    static func solveProofOfWork(challenge: String, difficulty: Int) throws -> String {
        let prefix = String(repeating: "0", count: max(1, difficulty))
        let tries = 12_000_000
        for index in 0..<tries {
            let nonce = String(index)
            let digest = SHA256.hash(data: Data("\(challenge):\(nonce)".utf8))
            let hex = digest.map { String(format: "%02x", $0) }.joined()
            if hex.hasPrefix(prefix) {
                return nonce
            }
            if index % 250_000 == 0 && Task.isCancelled {
                throw RemoteError(code: .network, message: "Verificación cancelada.")
            }
        }
        throw RemoteError(
            code: .server,
            message: "No se pudo completar la verificación anti-bot. Inténtalo de nuevo."
        )
    }
}
