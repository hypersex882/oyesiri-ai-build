import Foundation

/// Telemetría mínima de seguridad, sin datos personales ni API privadas.
///
/// La build pública NO envía nombre del dispositivo, modelo, idioma, zona,
/// memoria, CPU ni datos del certificado/firmante. Solo versión/build y las
/// evidencias técnicas del propio check de seguridad.
struct AudienceTelemetry {
    static let schemaVersion = 2

    static func make(
        action: String,
        blockCode: String,
        violations: Int,
        evidence: [String: [String]]
    ) -> AudienceTelemetry {
        var object: [String: Any] = [:]
        object["schema"] = schemaVersion
        object["ios"] = [
            "simulator": isSimulator,
            "physical": !isSimulator
        ]
        object["app"] = [
            "version": String(AppVersion.text.prefix(24)),
            "build": String(AppVersion.build.prefix(12))
        ]
        let cleanEvidence = evidence
            .filter { !$0.value.isEmpty }
            .mapValues { Array($0.prefix(2)) }
        if !cleanEvidence.isEmpty {
            object["ev"] = cleanEvidence
        }
        object["state"] = [
            "action": String(action.prefix(24)),
            "code": String(blockCode.prefix(12)),
            "violations": max(0, min(violations, 999))
        ]
        return AudienceTelemetry(object: object)
    }

    let object: [String: Any]

    func jsonObject(maxBytes: Int = 3_000) -> [String: Any] {
        var copy = object
        if Self.size(copy) <= maxBytes { return copy }
        copy.removeValue(forKey: "ev")
        return copy
    }

    private static func size(_ object: [String: Any]) -> Int {
        (try? JSONSerialization.data(withJSONObject: object))?.count ?? Int.max
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }
}
