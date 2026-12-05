import Foundation

/// Resultado de la cadena kernel (solo build privada/enterprise).
enum KernelUnlockOutcome: Equatable {
    case success(seconds: Double)
    case notNeeded
    case refused(String)
    case failed(String)
}

/// Build sin `KERNEL_BUILD` (variantes antiguas): sin cadena kernel.
/// Build `KERNEL_BUILD` (build única 0.10.25+): implementación real basada en
/// kexploit_opa334 + sandbox_escape de 3105/3106 (GPLv3).
enum KernelSupport {
#if KERNEL_BUILD
    private static let lock = NSLock()
    private static var storedRunning = false
    private static var storedLastDuration: Double?

    static var isKernelBackend: Bool { true }

    static var hasAccess: Bool {
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.arguments.contains("--simulate-access")
        #else
        return sandbox_access_is_active() == 1
        #endif
    }

    static var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return storedRunning
    }

    static var lastDuration: Double? {
        lock.lock()
        defer { lock.unlock() }
        return storedLastDuration
    }

    static var isA10: Bool {
        var family: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.cpufamily", &family, &size, nil, 0) == 0 else { return false }
        return family == 0x67CEEE93
    }

    static var blockedReason: String? {
        #if targetEnvironment(simulator)
        return "La cadena kernel no funciona en el simulador; usa un iPhone físico."
        #else
        if SupportPolicy.iosVersion.majorVersion == 17 && isA10 {
            return "A10 + iOS 17 está vetado: la cadena cuelga el dispositivo."
        }
        if SecurityGuard.isJailbroken {
            return "Dispositivo con jailbreak: el resultado del kernel no sería fiable. Usa un iPhone no modificado."
        }
        if let rejection = SupportPolicy.rejectionReason {
            return rejection
        }
        return nil
        #endif
    }

    /// Bloquea 10–30 s: llamar desde `Task.detached`.
    static func run() -> KernelUnlockOutcome {
        if let reason = blockedReason {
            return .refused(reason)
        }
        lock.lock()
        if storedRunning {
            lock.unlock()
            return .refused("Ya hay un desbloqueo en curso.")
        }
        storedRunning = true
        lock.unlock()
        defer {
            lock.lock()
            storedRunning = false
            lock.unlock()
        }
        let started = Date()
        defer {
            let elapsed = Date().timeIntervalSince(started)
            lock.lock()
            storedLastDuration = elapsed
            lock.unlock()
        }

        #if targetEnvironment(simulator)
        return .failed("Simulador: sin kernel.")
        #else
        let kernelResult = kexploit_opa334()
        guard kernelResult == 0 else {
            return .failed("kexploit devolvió \(kernelResult). Build/offsets no soportados o carrera perdida; no se ha tocado el juego.")
        }
        let selfProcess = proc_self()
        guard selfProcess != 0 else {
            return .failed("No se pudo resolver el proceso propio (proc_self = 0).")
        }
        let escapeResult = sandbox_escape(selfProcess)
        let active = sandbox_access_is_active() == 1
        guard active else {
            return .failed("Kernel R/W obtenido pero el escape de sandbox no quedó activo (código \(escapeResult)). Reinicia el iPhone y reintenta.")
        }
        return .success(seconds: Date().timeIntervalSince(started))
        #endif
    }

#else
    static var isKernelBackend: Bool { false }
    static var hasAccess: Bool { false }
    static var isRunning: Bool { false }
    static var lastDuration: Double? { nil }
    static var isA10: Bool { false }

    static var blockedReason: String? {
        "El motor kernel no está incluido en la build pública. Usa iOS 26+ o la build privada/enterprise."
    }

    static func run() -> KernelUnlockOutcome {
        .refused("El motor kernel no está incluido en la build pública.")
    }
#endif
}
