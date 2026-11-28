import Foundation

/// Resultado de la cadena kernel (solo build privada).
enum KernelUnlockOutcome: Equatable {
    case success(seconds: Double)
    case notNeeded
    case refused(String)
    case failed(String)
}

/// La build pública NO incluye la cadena kernel ni los exploits de kernel.
/// Esta implementación mantiene la API para que la app compile y muestre
/// "no disponible" en los iOS que usarían kernel (17.x/18.x).
enum KernelSupport {
    static var isKernelBackend: Bool { false }
    static var hasAccess: Bool { false }
    static var isRunning: Bool { false }
    static var lastDuration: Double? { nil }
    static var isA10: Bool { false }

    static var blockedReason: String? {
        "El motor kernel no está incluido en la build pública. Usa iOS 26+ o la build privada."
    }

    static func run() -> KernelUnlockOutcome {
        .refused("El motor kernel no está incluido en la build pública.")
    }
}
