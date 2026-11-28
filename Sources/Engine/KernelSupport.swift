import Darwin
import Foundation

/// Resultado de la cadena kernel (iOS 17 / 18.0â€“18.7.1).
enum KernelUnlockOutcome: Equatable {
    case success(seconds: Double)
    case notNeeded
    case refused(String)
    case failed(String)
}

/// Ejecuta la cadena de kernel de la app de referencia (Dopamine / darksword /
/// FilzaSlop, GPL-3.0) para obtener acceso al sistema de archivos en iOS 17 y
/// 18.0â€“18.7.1.
///
/// Reglas de seguridad:
/// - Solo se ejecuta si `SupportPolicy.backendKind == .kernel` (iOS 17.0â€“17.7.x
///   y 18.0â€“18.7.1, nunca A10 + iOS 17 y nunca 18.7.2+).
/// - Se niega en entornos con jailbreak: el resultado no serÃ­a atribuible y
///   podrÃ­a chocar con tweaks ya cargados.
/// - El acceso dura lo que dura el proceso: hay que desbloquear una vez por
///   lanzamiento de la app.
enum KernelSupport {
    private static let lock = NSLock()
    private static var storedRunning = false
    private static var storedLastDuration: Double?

    static var isKernelBackend: Bool {
        SupportPolicy.backendKind == .kernel
    }

    /// Acceso real fuera del sandbox (sonda del exploit, no una suposiciÃ³n).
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

    /// Motivo por el que la cadena no puede ejecutarse en este dispositivo.
    static var blockedReason: String? {
        #if targetEnvironment(simulator)
        return "La cadena kernel no funciona en el simulador; usa un iPhone fÃ­sico."
        #else
        if !isKernelBackend {
            return "Este iOS no usa la cadena kernel."
        }
        if SupportPolicy.iosVersion.majorVersion == 17 && isA10 {
            return "A10 + iOS 17 estÃ¡ vetado: la cadena cuelga el dispositivo."
        }
        if SecurityGuard.isJailbroken {
            return "Dispositivo con jailbreak: el resultado del kernel no serÃ­a fiable. Usa un iPhone no modificado."
        }
        if let rejection = SupportPolicy.rejectionReason {
            return rejection
        }
        return nil
        #endif
    }

    static var isA10: Bool {
        var family: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.cpufamily", &family, &size, nil, 0) == 0 else { return false }
        return family == 0x67CEEE93
    }

    /// Ejecuta la cadena completa (kernel R/W + escape de sandbox).
    /// Bloquea el hilo actual entre 10 y 30 s: llamar desde `Task.detached`.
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
            return .failed("kexploit devolviÃ³ \(kernelResult). Suele ser un build de iOS sin offsets o una carrera perdida; no se ha tocado el juego.")
        }
        let selfProcess = proc_self()
        guard selfProcess != 0 else {
            return .failed("No se pudo resolver el proceso propio (proc_self = 0).")
        }
        let escapeResult = sandbox_escape(selfProcess)
        let active = sandbox_access_is_active() == 1
        guard active else {
            return .failed("Kernel R/W obtenido pero el escape de sandbox no quedÃ³ activo (cÃ³digo \(escapeResult)). Vuelve a intentarlo o reinicia el iPhone.")
        }
        return .success(seconds: Date().timeIntervalSince(started))
        #endif
    }
}
