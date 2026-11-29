import CryptoKit
import Foundation

/// Bundle firmado de pines SPKI con rotación y pin de respaldo.
///
/// - Pines embebidos en la app = arranque/bootstrap.
/// - Bundle firmado por el servidor = pins activos + respaldo; permite rotar
///   sin recompilar y retirar un pin comprometido.
/// - La app verifica Ed25519, valida fechas y guarda el último bundle válido.
enum PinBundleService {
    private static let lock = NSLock()
    private static let storageKey = "pin.bundle.signed.v1"
    private static let maxLifetime: TimeInterval = 400 * 24 * 3600
    private static var cachedPins: Set<String>?
    private static var cachedExpiry: Date?
    private static var lastChecked: Date?

    private struct Bundle {
        let pins: [String]
        let backupPins: [String]
        let issuedAt: Date
        let expiresAt: Date
    }

    /// Pines que acepta el delegate TLS. Sin bundle válido usa los embebidos.
    static func allowedPins() -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        if let cachedPins { return cachedPins }
        if let bundle = loadStoredLocked() {
            let pins = Set(bundle.pins + bundle.backupPins)
            cachedPins = pins
            cachedExpiry = bundle.expiresAt
            return pins
        }
        return RemoteConfig.pinnedSPKI
    }

    /// Descarga y valida el bundle si está ausente o pasó más de 1 h desde la
    /// última comprobación. Se comprueba en cada arranque para recoger una
    /// rotación publicada ANTES del cambio de certificado.
    static func refreshIfStale() async {
        lock.lock()
        if let lastChecked, Date().timeIntervalSince(lastChecked) < 3600 {
            lock.unlock()
            return
        }
        lock.unlock()

        do {
            let response = try await APIClient.shared.get(path: RemoteConfig.pinBundlePath)
            guard response.status == 200,
                  let root = response.jsonDictionary(),
                  root["ok"] as? Bool == true,
                  let bundleB64 = root["bundle_b64"] as? String,
                  let signatureB64 = root["signature"] as? String,
                  let raw = Data(base64Encoded: bundleB64),
                  let signature = Data(base64Encoded: signatureB64) else {
                return
            }
            guard let bundle = parseBundle(raw: raw, signature: signature) else {
                SecurityEventReporter.report(
                    "pin_bundle_rejected",
                    detail: "Firma o formato del bundle de pines inválidos.",
                    severity: "critical"
                )
                return
            }
            storeLocked(bundleB64: bundleB64, signatureB64: signatureB64)
            lock.lock()
            cachedPins = Set(bundle.pins + bundle.backupPins)
            cachedExpiry = bundle.expiresAt
            lastChecked = Date()
            lock.unlock()
        } catch {
            // Sin red o bundle inválido: se mantiene el último válido/embebido.
        }
    }

    private static func parseBundle(raw: Data, signature: Data) -> Bundle? {
        guard let publicKeyData = Data(base64Encoded: RemoteConfig.packageSigningPublicKey),
              let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData),
              publicKey.isValidSignature(signature, for: raw) else {
            return nil
        }
        guard let object = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              let version = object["version"] as? Int, version >= 1,
              let pins = object["pins"] as? [String],
              let backups = object["backup_pins"] as? [String],
              let issued = object["issued_at"] as? Int,
              let expires = object["expires_at"] as? Int else {
            return nil
        }
        let all = pins + backups
        guard !pins.isEmpty, !all.isEmpty, all.count <= 16,
              Set(all).count == all.count,
              all.allSatisfy({ isValidPin($0) }) else {
            return nil
        }
        let now = Date()
        let issuedDate = Date(timeIntervalSince1970: TimeInterval(issued))
        let expiresDate = Date(timeIntervalSince1970: TimeInterval(expires))
        guard issuedDate.timeIntervalSinceNow < 300,
              expiresDate > now,
              expiresDate.timeIntervalSince(issuedDate) <= maxLifetime else {
            return nil
        }
        return Bundle(pins: pins, backupPins: backups,
                      issuedAt: issuedDate, expiresAt: expiresDate)
    }

    private static func isValidPin(_ value: String) -> Bool {
        guard let data = Data(base64Encoded: value), data.count == 32 else { return false }
        return true
    }

    private static func loadStoredLocked() -> Bundle? {
        guard let data = KeychainStore.data(for: storageKey),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let bundleB64 = object["bundle_b64"],
              let signatureB64 = object["signature"],
              let raw = Data(base64Encoded: bundleB64),
              let signature = Data(base64Encoded: signatureB64) else {
            return nil
        }
        return parseBundle(raw: raw, signature: signature)
    }

    private static func storeLocked(bundleB64: String, signatureB64: String) {
        let object = ["bundle_b64": bundleB64, "signature": signatureB64]
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return }
        _ = KeychainStore.set(data, for: storageKey)
    }
}
