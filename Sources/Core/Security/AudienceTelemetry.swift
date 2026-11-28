import CryptoKit
import Darwin
import Foundation
import Security
import UIKit

/// Telemetría de entorno y firmante que acompaña a los eventos de seguridad.
///
/// Objetivo: cuando alguien manipula la app, el Estudio debe poder identificar
/// *con qué certificado/team la re-firmaron* y *qué evidencias* había en el
/// dispositivo, no solo la IP. Todo es best-effort: si algo no se puede leer,
/// el campo se omite y el evento se envía igual.
///
/// Privacidad (deliberado):
/// - No se incluye licencia, UDID, tokens, ni el device-id (APIClient ya manda
///   `X-Device-Id` en la cabecera; no se duplica en el body).
/// - No se incluye nombre de usuario, contactos, fotos, ubicación GPS ni rutas
///   del contenedor del usuario. De las evidencias solo viajan nombres y
///   marcadores del propio sistema (p. ej. "/var/jb", "FridaGadget.dylib").
/// - El CN/team del certificado es la identidad del firmante (el atacante o el
///   reseller), que es justo el dato que el dueño quiere para bloquear certs.
struct AudienceTelemetry {

    /// Versión del esquema del objeto `telemetry`. Subir si cambian los campos.
    static let schemaVersion = 1

    // MARK: - Construcción

    /// Compone la telemetría para un evento concreto.
    ///
    /// - Parameters:
    ///   - action: acción bloqueada o sensible ("login", "activate", …).
    ///   - blockCode: código mostrado al usuario ("SEC-1"…"SEC-9").
    ///   - violations: contador persistido de intentos.
    ///   - evidence: evidencias por categoría de `SecurityGuard.Assessment`.
    static func make(
        action: String,
        blockCode: String,
        violations: Int,
        evidence: [String: [String]]
    ) -> AudienceTelemetry {
        var object: [String: Any] = [:]
        object["schema"] = schemaVersion
        object["ios"] = iOSPayload
        object["app"] = appPayload
        object["sig"] = signaturePayload
        let cleanEvidence = cleanedEvidence(evidence)
        if !cleanEvidence.isEmpty {
            object["ev"] = cleanEvidence
        }
        let state: [String: Any] = [
            "action": String(action.prefix(24)),
            "code": String(blockCode.prefix(12)),
            "violations": max(0, min(violations, 999))
        ]
        object["state"] = state
        return AudienceTelemetry(object: object)
    }

    let object: [String: Any]

    // MARK: - Serialización con tope de tamaño

    /// Devuelve el objeto listo para el body, recortado a `maxBytes` JSON.
    ///
    /// El servidor limita el detalle y el body debe quedar por debajo de 4 KB:
    /// si el plist del firmante trae campos largos, se recorta del más caro al
    /// más barato (firma → evidencias → resto intacto).
    func jsonObject(maxBytes: Int = 3_600) -> [String: Any] {
        var copy = object
        if Self.serializedSize(copy) <= maxBytes { return copy }

        // 1) La firma es lo más voluminoso; el evento sigue siendo útil sin ella.
        copy.removeValue(forKey: "sig")
        if Self.serializedSize(copy) <= maxBytes { return copy }

        // 2) Evidencias: como máximo 2 elementos por categoría.
        if let evidence = copy["ev"] as? [String: [String]] {
            copy["ev"] = evidence.mapValues { Array($0.prefix(2)) }
        }
        if Self.serializedSize(copy) <= maxBytes { return copy }

        // 3) Último recurso: sin evidencias.
        copy.removeValue(forKey: "ev")
        return copy
    }

    private static func serializedSize(_ object: [String: Any]) -> Int {
        (try? JSONSerialization.data(withJSONObject: object))?.count ?? Int.max
    }

    // MARK: - iOS / dispositivo

    /// SO, modelo real y si es simulador. `hw.machine` da el identificador de
    /// hardware (iPhone14,3…), no un dato personal.
    private static var iOSPayload: [String: Any] {
        let device = UIDevice.current
        var payload: [String: Any] = [
            "name": String(device.systemName.prefix(16)),
            "version": String(device.systemVersion.prefix(16)),
            "simulator": isSimulator,
            "physical": !isSimulator
        ]
        if let model = hardwareModel() {
            payload["model"] = String(model.prefix(32))
        }
        // Nombre REAL configurado en Ajustes → General → Información → Nombre.
        // Va SOLO en eventos de seguridad (tamper / manifest / kill-switch /
        // hardstop / panic), nunca en tráfico normal; sirve para identificar el
        // dispositivo del atacante.
        // 1) MobileGestalt (API privada, esta app solo se distribuye por
        //    sideload): devuelve el nombre real aunque iOS 16+ lo oculte a
        //    UIDevice.name. Si Apple bloquea la clave o el dylib no está, nil.
        // 2) Fallback público: UIDevice.current.name (en iOS 16+ sin el
        //    entitlement devuelve el genérico "iPhone").
        // Se limpia (sin control chars), se recorta a 64 y se omite si vacío.
        if let deviceName = userAssignedDeviceName()
            ?? cleanText(device.name, limit: 64) {
            payload["device_name"] = deviceName
        }
        return payload
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    private static func hardwareModel() -> String? {
        var size = 0
        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        var value = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.machine", &value, &size, nil, 0) == 0 else {
            return nil
        }
        return String(cString: value)
    }

    // MARK: - Nombre real del dispositivo (MobileGestalt, API privada)

    /// Handle de libMobileGestalt abierto una sola vez por proceso.
    ///
    /// Se deja abierto a propósito (no se hace dlclose): es una API privada de
    /// sistema, el dylib ya está cargado por iOS y cerrarlo podría afectar a
    /// otros consumidores. Si dlopen falla, nil y el fallback público sigue.
    private static let mobileGestaltHandle: UnsafeMutableRawPointer? = {
        if let handle = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY) {
            return handle
        }
        return dlopen("libMobileGestalt.dylib", RTLD_LAZY)
    }()

    /// `CFStringRef MGGetStringAnswer(CFStringRef)` / `MGCopyAnswer(CFStringRef)`
    /// — símbolos reales de libMobileGestalt. Mismo patrón ya usado por la app
    /// en FuncionesEngine (`@convention(c) (CFString) -> Unmanaged<CFString>?`).
    private typealias MGAnswerFn = @convention(c) (CFString) -> Unmanaged<CFString>?

    /// Nombre asignado por el usuario, leído por MobileGestalt.
    ///
    /// API PRIVADA: se usa SOLO en esta app de sideload y SOLO dentro de la
    /// telemetría de eventos de seguridad (identificar el dispositivo del
    /// atacante). No viaja en tráfico normal ni se persiste.
    ///
    /// Cadena de intentos, todo best-effort:
    /// 1. `MGGetStringAnswer` (Get ⇒ ref +0) con `UserAssignedDeviceName`.
    /// 2. misma función con `DeviceName` (variante de versiones antiguas).
    /// 3. si ese símbolo no está o no responde: `MGCopyAnswer` (Copy ⇒ ref +1,
    ///    ya usado en la app) con las dos claves.
    /// Si Apple bloquea la clave o el dylib no carga, devuelve nil y el llamador
    /// usa `UIDevice.current.name` (genérico en iOS 16+ sin entitlement). Esta
    /// función no puede crashear la app: todo va con guard.
    private static func userAssignedDeviceName() -> String? {
        guard let handle = mobileGestaltHandle else { return nil }
        let keys = ["UserAssignedDeviceName", "DeviceName"]

        if let symbol = dlsym(handle, "MGGetStringAnswer") {
            let getStringAnswer = unsafeBitCast(symbol, to: MGAnswerFn.self)
            for key in keys {
                guard let answer = getStringAnswer(key as CFString) else { continue }
                let raw = answer.takeUnretainedValue() as String
                if let clean = cleanText(raw, limit: 64) {
                    return clean
                }
            }
        }

        // Alternativa compilada ya en la app (0.3.6): MGCopyAnswer.
        if let symbol = dlsym(handle, "MGCopyAnswer") {
            let copyAnswer = unsafeBitCast(symbol, to: MGAnswerFn.self)
            for key in keys {
                guard let answer = copyAnswer(key as CFString) else { continue }
                let raw = answer.takeRetainedValue() as String
                if let clean = cleanText(raw, limit: 64) {
                    return clean
                }
            }
        }
        return nil
    }

    // MARK: - App

    /// Versión/build, idioma, zona horaria, memoria y CPU. Sirven para agrupar
    /// ataques por build y descartar saltos de reloj/zona.
    private static var appPayload: [String: Any] {
        [
            "version": String(AppVersion.text.prefix(24)),
            "build": String(AppVersion.build.prefix(12)),
            "locale": String(Locale.current.identifier.prefix(24)),
            "tz": String(TimeZone.current.identifier.prefix(48)),
            "mem_mb": Int(ProcessInfo.processInfo.physicalMemory / 1_048_576),
            "cpus": ProcessInfo.processInfo.processorCount,
            "arch": cpuArchitecture
        ]
    }

    private static var cpuArchitecture: String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #else
        return "unknown"
        #endif
    }

    // MARK: - Firmante (embedded.mobileprovision + certificado)

    /// Datos del perfil de firma y del primer certificado de desarrollador.
    ///
    /// En sideload el IPA re-firmado lleva `embedded.mobileprovision` dentro
    /// del bundle; en builds sin perfil simplemente no existe y se reporta
    /// `present = false`. Nunca lanza: cualquier fallo devuelve un objeto
    /// mínimo.
    /// Se calcula una sola vez por proceso: el perfil de firma no cambia en
    /// caliente y leer/parsear el CMS en cada evento sería desperdicio.
    private static let signaturePayload: [String: Any] = buildSignaturePayload()

    private static func buildSignaturePayload() -> [String: Any] {
        var payload: [String: Any] = ["present": false]
        guard let profile = embeddedProfile() else { return payload }
        payload["present"] = true

        if let name = profile["Name"] as? String,
           let clean = cleanText(name, limit: 80) {
            payload["name"] = clean
        }
        if let teamName = profile["TeamName"] as? String,
           let clean = cleanText(teamName, limit: 80) {
            payload["team"] = clean
        }
        if let teams = profile["TeamIdentifier"] as? [String],
           let teamID = teams.first,
           let clean = cleanText(teamID, limit: 24) {
            payload["team_id"] = clean
        }
        if let uuid = profile["UUID"] as? String,
           let clean = cleanText(uuid, limit: 40) {
            payload["uuid"] = clean
        }
        if let creation = profile["CreationDate"] as? Date {
            payload["created"] = isoDate(creation)
        }
        if let expiration = profile["ExpirationDate"] as? Date {
            payload["expires"] = isoDate(expiration)
        }
        if let certificates = profile["DeveloperCertificates"] as? [Data],
           let first = certificates.first,
           let commonName = certificateCommonName(from: first),
           let clean = cleanText(commonName, limit: 120) {
            payload["cert_cn"] = clean
            // Huella del DER: permite correlacionar certificados clonados sin
            // subir el certificado completo (solo SHA-256 en hex).
            payload["cert_sha256"] = sha256Hex(first)
        }
        let certificateCount = (profile["DeveloperCertificates"] as? [Any])?.count ?? 0
        payload["certs"] = min(certificateCount, 5)
        return payload
    }

    /// El `.mobileprovision` es un CMS: dentro va el plist XML. Se extrae el
    /// tramo `<?xml … </plist>` sin validar la firma CMS (no hace falta para
    /// leer los campos y una firma inválida no debe bloquear la app).
    private static func embeddedProfile() -> [String: Any]? {
        let url = Bundle.main.bundleURL.appendingPathComponent("embedded.mobileprovision")
        guard let data = try? Data(contentsOf: url), !data.isEmpty,
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else {
            return nil
        }
        let plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let object = try? PropertyListSerialization.propertyList(
            from: plistData, options: [], format: nil
        ), let dictionary = object as? [String: Any] else {
            return nil
        }
        return dictionary
    }

    /// CN del primer `DeveloperCertificates` (DER → SecCertificate). No valida
    /// la cadena ni pide entradas de confianza: solo lee el asunto.
    private static func certificateCommonName(from der: Data) -> String? {
        guard let certificate = SecCertificateCreateWithData(nil, der as CFData) else {
            return nil
        }
        guard let summary = SecCertificateCopySubjectSummary(certificate) else {
            return nil
        }
        return summary as String
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static let dateFormatterLock = NSLock()

    private static func isoDate(_ date: Date) -> String {
        dateFormatterLock.lock()
        defer { dateFormatterLock.unlock() }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    // MARK: - Evidencias

    /// Limpia y acota las evidencias: nombres y marcadores cortos, sin rutas de
    /// usuario ni contenido. Máximo 10 categorías × 6 elementos × 80 caracteres.
    private static func cleanedEvidence(_ evidence: [String: [String]]) -> [String: [String]] {
        let allowedCategories = [
            "tamper.identity", "tamper.assets", "tamper.binary", "tamper.decoy",
            "hook.dynamic", "hook.frida", "debugger", "jailbreak",
            "clock", "tamper.policy"
        ]
        var result: [String: [String]] = [:]
        for (key, values) in evidence where allowedCategories.contains(key) {
            let cleaned = values.compactMap { cleanText($0, limit: 80) }
            let unique = Array(Set(cleaned)).sorted()
            if !unique.isEmpty {
                result[key] = Array(unique.prefix(6))
            }
            if result.count >= 10 { break }
        }
        return result
    }

    /// Texto imprimible y corto: sin saltos de línea ni control, sin vacíos.
    private static func cleanText(_ raw: String, limit: Int) -> String? {
        var filtered = ""
        for character in raw where !character.isNewline {
            let hasControl = character.unicodeScalars.contains {
                CharacterSet.controlCharacters.contains($0)
            }
            if !hasControl {
                filtered.append(character)
            }
        }
        let trimmed = filtered.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(limit))
    }
}
