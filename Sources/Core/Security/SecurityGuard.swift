import Darwin
import Foundation
import UIKit

/// Comprobaciones de integridad del entorno. La app no ejecuta lógica sensible
/// en dispositivos comprometidos (jailbreak / depurador en builds Release).
enum SecurityGuard {
    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static var isDebuggerAttached: Bool {
        #if DEBUG
        return false
        #else
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let result = mib.withUnsafeMutableBufferPointer { pointer -> Int32 in
            sysctl(pointer.baseAddress, u_int(pointer.count), &info, &size, nil, 0)
        }
        guard result == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
        #endif
    }

    /// Rutas y señales habituales de jailbreak.
    static var isJailbroken: Bool {
        guard !isSimulator else { return false }
        let paths = [
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt",
            "/bin/bash",
            "/usr/bin/ssh"
        ]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            return true
        }
        if getenv("DYLD_INSERT_LIBRARIES") != nil { return true }
        let testPath = "/private/oyesiri_integrity_probe"
        do {
            try "probe".write(toFile: testPath, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(atPath: testPath)
            return true
        } catch {
            return false
        }
    }

    /// Mensaje de bloqueo (nil si el entorno es seguro).
    static var blockReason: String? {
        if isJailbroken {
            return "El dispositivo no cumple los requisitos de seguridad. Desactiva el jailbreak para validar la licencia."
        }
        if isDebuggerAttached {
            return "La app está siendo analizada por un depurador. Cierra las herramientas de análisis para continuar."
        }
        return nil
    }
}
