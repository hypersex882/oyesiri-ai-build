import CryptoKit
import Foundation

/// Resultado de una acción ejecutada en el servidor (no se guarda ningún parche).
struct RemoteApplyOutcome: Equatable {
    let title: String
    let detail: String
    let sha256: String?
}

/// Paquete .3106 generado por el servidor, SOLO en memoria.
struct RemotePreparedPackage {
    let label: String
    let data: Data
    let sha256: String
}

/// Catálogo AIM remoto (mínimo necesario para el cliente).
struct RemoteAimOption: Decodable {
    let token: String
    let label: String?
}

struct RemoteGameOption: Decodable {
    let token: String
    let label: String?
}

private struct AimOptionsResponse: Decodable {
    let ok: Bool
    let games: [RemoteGameOption]?
    let aims: [RemoteAimOption]?
    let message: String?
}

/// Genera AIM/Holo en el servidor del Estudio. La app NUNCA guarda el paquete
/// en disco: se solicita al servidor, se mantiene en memoria y se aplica con
/// el motor local; al desactivar se restaura el original.
final class RemoteControlService {
    static let shared = RemoteControlService()

    private let client = APIClient.shared
    private var cachedAimOptions: AimOptionsResponse?
    private let downloadSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    // MARK: - AIM

    func aimOptions(session: RemoteSession) async throws -> [RemoteAimOption] {
        if let cached = cachedAimOptions?.aims { return cached }
        let response = try await client.get(
            path: RemoteConfig.aimOptionsPath,
            cookies: AuthService.shared.cookies(for: session)
        )
        let decoded = try JSONDecoder().decode(AimOptionsResponse.self, from: response.data)
        guard decoded.ok else {
            throw RemoteError(
                code: .server,
                message: decoded.message ?? "El catálogo AIM no está disponible."
            )
        }
        cachedAimOptions = decoded
        return decoded.aims ?? []
    }

    func aimGameToken(session: RemoteSession) async -> String {
        if cachedAimOptions == nil {
            _ = try? await aimOptions(session: session)
        }
        if let games = cachedAimOptions?.games {
            if let preferred = games.first(where: { $0.token.lowercased().contains("th") }) {
                return preferred.token
            }
            if let first = games.first { return first.token }
        }
        return "ffth2026"
    }

    /// Genera el paquete AIM y lo devuelve en memoria (sin escribir en disco).
    func prepareAim(aim: String, game requestedGame: String? = nil,
                    session: RemoteSession, udid: String) async throws -> RemotePreparedPackage {
        let game: String
        if let requestedGame {
            game = requestedGame
        } else {
            game = await aimGameToken(session: session)
        }
        // El aim "Drag" del cliente usa internamente el token rotativo
        // drag_alt (mismo aim, firma distinta); los clientes viejos siguen con "drag".
        let apiAim = aim == "drag" ? "drag_alt" : aim
        let response = try await client.post(
            path: RemoteConfig.aimGeneratePath,
            payload: [
                "game": game,
                "aim": apiAim,
                "antenna": "sin",
                "name": "JARVIS",
                "label": ""
            ],
            cookies: AuthService.shared.cookies(for: session),
            csrf: session.csrf
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(
                code: .server,
                message: (json["message"] as? String) ?? "El servidor no pudo preparar el AIM."
            )
        }
        let label = (json["aim_label"] as? String) ?? aim.uppercased()
        let data = try await packageData(
            from: json,
            session: session,
            label: "AIM",
            udid: udid
        )
        return RemotePreparedPackage(
            label: label,
            data: data,
            sha256: (json["sha256"] as? String) ?? Self.sha256(data)
        )
    }

    // MARK: - HOLO ARMA

    func holoGameToken(for game: HoloGame) -> String {
        switch game {
        case .normal: return "ffth2026"
        case .max: return "ffmax2026"
        }
    }

    /// El generador AIM usa tokens distintos a Holo: ffth / ffmax.
    func aimGameToken(for game: HoloGame) -> String {
        switch game {
        case .normal: return "ffth"
        case .max: return "ffmax"
        }
    }

    /// Genera el paquete Holo Arma y lo descarga SOLO en memoria.
    func prepareHolo(art: HoloArt, game: HoloGame,
                     speed: Double = 1.0, intensity: Double = 1.0,
                     session: RemoteSession, udid: String) async throws -> RemotePreparedPackage {
        let payload: [String: Any] = [
            "game": holoGameToken(for: game),
            "art": art.remoteToken,
            "effect": "none",
            "color": "",
            "speed": speed,
            "intensity": intensity,
            "name": "JARVIS"
        ]
        let response = try await client.post(
            path: RemoteConfig.holoGeneratePath,
            payload: payload,
            cookies: AuthService.shared.cookies(for: session),
            csrf: session.csrf
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(
                code: .server,
                message: (json["message"] as? String) ?? "El servidor no pudo preparar el holograma."
            )
        }
        let label = (json["art_label"] as? String) ?? art.title
        let data = try await packageData(
            from: json,
            session: session,
            label: "HOLO",
            udid: udid
        )
        return RemotePreparedPackage(
            label: label,
            data: data,
            sha256: (json["sha256"] as? String) ?? Self.sha256(data)
        )
    }

    // MARK: - Paquete

    private func packageData(
        from json: [String: Any],
        session: RemoteSession,
        label: String,
        udid: String
    ) async throws -> Data {
        guard let sealedB64 = json["sealed_data_b64"] as? String,
              sealedB64.utf8.count <= RemoteConfig.maxEncodedPackageBytes,
              let combined = Data(base64Encoded: sealedB64),
              combined.count >= 13,
              combined.count <= RemoteConfig.maxPackageBytes,
              let binding = json["binding"] as? [String: Any],
              let watermark = binding["watermark"] as? [String: Any],
              let signatureB64 = json["signature"] as? String,
              let signature = Data(base64Encoded: signatureB64) else {
            throw packageCompromised(
                "Respuesta de paquete sin sobre/firma/marca o de tamaño excesivo.",
                "El servidor no entregó un paquete sellado válido para este dispositivo."
            )
        }
        guard let publicKeyData = Data(base64Encoded: RemoteConfig.packageSigningPublicKey),
              let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData) else {
            throw packageCompromised(
                "Clave pública de firma de paquetes inválida.",
                "No se pudo verificar la identidad del servidor."
            )
        }

        let scheme = (binding["scheme"] as? String) ?? "jarvis-aesgcm-v1"
        var replayPackageID: String?
        var replayExpiresAt: Int64 = 0
        let plain: Data

        if scheme == "jarvis-ecdh-p256-aesgcm-v2" {
            guard let epkB64 = binding["ephemeral_public_key"] as? String,
                  let epk = Data(base64Encoded: epkB64),
                  epk.count == 65,
                  let packageID = binding["package_id"] as? String,
                  packageID.count == 32,
                  packageID.unicodeScalars.allSatisfy({
                      CharacterSet(charactersIn: "0123456789abcdefABCDEF").contains($0)
                  }),
                  let issuedAt = int64(binding["issued_at"]),
                  let expiresAt = int64(binding["expires_at"]),
                  (binding["kind"] as? String) == label else {
                throw packageCompromised(
                    "Sobre v2 sin epk/package_id/ventana o tipo inválido.",
                    "El paquete anti-replay del servidor no es válido."
                )
            }
            let prefix = "jarvis-package-v2|\(scheme)|\(packageID)|\(issuedAt)|\(expiresAt)|\(label)\n"
            let signedData = Data(prefix.utf8) + epk + combined
            guard publicKey.isValidSignature(signature, for: signedData) else {
                throw packageCompromised(
                    "Firma Ed25519 v2 inválida.",
                    "El paquete no tiene una firma válida del servidor."
                )
            }
            let now = Int64(Date().timeIntervalSince1970)
            // Tolerancia alineada con la firma de peticiones del servidor
            // (±DEVICE_SIGN_WINDOW = 300 s): un reloj de dispositivo atrasado
            // no debe romper la preparación. La firma Ed25519, el anti-replay
            // por package_id y la marca de agua sesión/UDID siguen mandando.
            let windowInvalidDetail = "Paquete v2 fuera de ventana temporal "
                + "(issued_at=\(issuedAt), expires_at=\(expiresAt), "
                + "ahora=\(now), desfase=\(now - issuedAt) s)."
            guard issuedAt <= now + 300,
                  expiresAt >= now,
                  expiresAt > issuedAt,
                  expiresAt - issuedAt <= 600 else {
                throw packageCompromised(
                    windowInvalidDetail,
                    "La hora del dispositivo no coincide con la del servidor. "
                        + "Activa «Ajustar automáticamente» en Fecha y hora y vuelve a preparar."
                )
            }
            do {
                plain = try DeviceAgreement.shared.decryptPackage(
                    ephemeralPublicKey: epk,
                    sealed: combined,
                    kind: label
                )
            } catch {
                SecurityEventReporter.report(
                    "package_decrypt_failed",
                    detail: "No se pudo descifrar el paquete ECDH v2.",
                    severity: "critical"
                )
                throw RemoteError(
                    code: .compromised,
                    message: "No se pudo descifrar el paquete E2E de este dispositivo."
                )
            }
            replayPackageID = packageID
            replayExpiresAt = expiresAt
        } else if scheme == "jarvis-ecdh-p256-aesgcm-v1" {
            // Compatibilidad con servidores 0.7.0 y apps build 68.
            guard let epkB64 = binding["ephemeral_public_key"] as? String,
                  let epk = Data(base64Encoded: epkB64),
                  publicKey.isValidSignature(signature, for: epk + combined) else {
                throw packageCompromised(
                    "Firma Ed25519 ECDH v1 inválida o falta la clave efímera.",
                    "El paquete no tiene una firma válida del servidor."
                )
            }
            do {
                plain = try DeviceAgreement.shared.decryptPackage(
                    ephemeralPublicKey: epk,
                    sealed: combined,
                    kind: label
                )
            } catch {
                SecurityEventReporter.report(
                    "package_decrypt_failed",
                    detail: "No se pudo descifrar el paquete ECDH v1.",
                    severity: "critical"
                )
                throw RemoteError(
                    code: .compromised,
                    message: "No se pudo descifrar el paquete E2E de este dispositivo."
                )
            }
        } else if scheme == "jarvis-aesgcm-v1" {
            // Compatibilidad antigua: token de sesión + UDID.
            guard publicKey.isValidSignature(signature, for: combined) else {
                throw packageCompromised(
                    "Firma Ed25519 v1 inválida.",
                    "El paquete no tiene una firma válida del servidor."
                )
            }
            let cleanUDID = udid.uppercased().filter { $0.isHexDigit }
            guard !cleanUDID.isEmpty, !session.sessionToken.isEmpty else {
                throw packageCompromised(
                    "Paquete v1 sin UDID o sin token de sesión.",
                    "Paquete ligado sin UDID/sesión. Vuelve a iniciar sesión."
                )
            }
            do {
                let material = "jarvis-package-v1|" + session.sessionToken + "|" + cleanUDID + "|" + label + "|" + ((binding["nonce"] as? String) ?? "")
                let key = SymmetricKey(data: Data(SHA256.hash(data: Data(material.utf8))))
                let box = try AES.GCM.SealedBox(combined: combined)
                plain = try AES.GCM.open(box, using: key)
            } catch {
                SecurityEventReporter.report(
                    "package_decrypt_failed",
                    detail: "No se pudo descifrar el paquete v1.",
                    severity: "critical"
                )
                throw RemoteError(
                    code: .compromised,
                    message: "No se pudo descifrar el paquete ligado a esta sesión."
                )
            }
        } else {
            throw packageCompromised(
                "Esquema de paquete desconocido: \(scheme).",
                "El servidor usó un formato de paquete no soportado."
            )
        }

        guard plain.count <= RemoteConfig.maxPackageBytes else {
            throw packageCompromised(
                "El .3106 descifrado supera el límite permitido.",
                "El paquete es demasiado grande; se rechazó por seguridad."
            )
        }
        try validatePackageWatermark(plain, watermark: watermark, session: session, udid: udid)

        if let replayPackageID {
            guard PackageReplayGuard.shared.accept(packageID: replayPackageID,
                                                   expiresAt: replayExpiresAt) else {
                SecurityEventReporter.report(
                    "package_replay_rejected",
                    detail: "package_id ya aceptado: \(replayPackageID)",
                    severity: "critical"
                )
                throw RemoteError(
                    code: .compromised,
                    message: "Este paquete ya se usó (anti-replay). Vuelve a preparar."
                )
            }
        }
        return plain
    }

    private func int64(_ value: Any?) -> Int64? {
        switch value {
        case let number as NSNumber:
            return number.int64Value
        case let text as String:
            return Int64(text)
        case let int as Int:
            return Int64(int)
        default:
            return nil
        }
    }

    /// Comprueba la marca de agua externa e interna (dentro del .3106). Sin
    /// ella no se acepta el paquete: evita reutilizar paquetes de otra sesión.
    private func validatePackageWatermark(
        _ plain: Data,
        watermark: [String: Any],
        session: RemoteSession,
        udid: String
    ) throws {
        let cleanUDID = udid.uppercased().filter { $0.isHexDigit }
        guard !cleanUDID.isEmpty, !session.sessionToken.isEmpty else {
            throw packageCompromised(
                "Marca de agua sin UDID/sesión.",
                "Paquete ligado sin UDID/sesión. Vuelve a iniciar sesión."
            )
        }
        let expected = String(Self.sha256(Data(cleanUDID.utf8)).prefix(32))
        let actual = (watermark["udid_hash"] as? String) ?? ""
        guard actual == expected else {
            throw packageCompromised(
                "La marca de agua externa no corresponde al UDID.",
                "La marca de agua no corresponde a este UDID."
            )
        }
        let expectedSession = String(Self.sha256(Data(session.sessionToken.utf8)).prefix(12))
        if let sessionHash = watermark["session_hash"] as? String, !sessionHash.isEmpty {
            guard sessionHash == expectedSession else {
                throw packageCompromised(
                    "La marca de agua externa pertenece a otra sesión.",
                    "El paquete pertenece a otra sesión."
                )
            }
        }
        let innerWatermark: [String: String]? = {
            if let decoded = try? PatchPackageCodec.decode(plain, password: nil) {
                return decoded.watermark
            }
            return (try? PatchPackageCodec.inspect(plain))?.watermark
        }()
        guard let innerWatermark,
              innerWatermark["udid_hash"] == expected,
              innerWatermark["session_hash"] == expectedSession else {
            throw packageCompromised(
                "El .3106 no contiene la marca de agua interna de esta sesión.",
                "El paquete no contiene la marca de agua de esta sesión."
            )
        }
    }

    private func packageCompromised(_ detail: String, _ message: String) -> RemoteError {
        SecurityEventReporter.report(
            "package_integrity_failed",
            detail: detail,
            severity: "critical"
        )
        return RemoteError(code: .compromised, message: message)
    }

    private func download(url: URL, session: RemoteSession, label: String) async throws -> Data {
        func perform(with cookies: [String: String]) async throws -> Data {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue(RemoteConfig.clientUserAgent, forHTTPHeaderField: "User-Agent")
            if !cookies.isEmpty {
                let header = cookies.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
                request.setValue(header, forHTTPHeaderField: "Cookie")
            }
            let (data, response) = try await downloadSession.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw RemoteError(code: .network, message: "No se pudo descargar el paquete \(label).")
            }
            guard (200...299).contains(http.statusCode) else {
                throw RemoteError(
                    code: .server,
                    message: "El servidor rechazó la descarga del paquete \(label) (\(http.statusCode))."
                )
            }
            guard data.count > 32, data.count < 80 * 1024 * 1024 else {
                throw RemoteError(code: .server, message: "Paquete \(label) inválido o demasiado grande.")
            }
            return data
        }

        do {
            return try await perform(with: AuthService.shared.cookies(for: session))
        } catch {
            // El enlace firmado puede no necesitar cookies; reintento limpio.
            return try await perform(with: [:])
        }
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

extension HoloArt {
    /// Token que entiende el generador del servidor.
    var remoteToken: String {
        switch self {
        case .verde: return "VERDE"
        case .fuego: return "FUEGO"
        case .calavera: return "CALAVERA"
        case .sangre: return "SANGRE"
        case .halowen: return "HALOWEN"
        }
    }
}
