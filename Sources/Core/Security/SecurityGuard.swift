import CryptoKit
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

    /// Rutas y señales habituales de jailbreak/rootless.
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
            "/var/jb",
            "/var/jb/usr/lib/libhooker.dylib",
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

    /// Intentos de instrumentación/hooking (Frida, Substrate, Cycript, libhooker).
    static var isInjected: Bool {
        guard !isSimulator else { return false }
        let envKeys = [
            "DYLD_INSERT_LIBRARIES", "DYLD_LIBRARY_PATH", "FRIDA",
            "FRIDA_SERVER", "CYCRIPT", "MSSAFEMODE", "SUBSTRATE"
        ]
        for key in envKeys where getenv(key) != nil { return true }
        let paths = [
            "/usr/lib/frida", "/usr/lib/libfrida-gadget.dylib",
            "/usr/sbin/frida-server", "/usr/lib/substrate",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/usr/lib/libhooker.dylib", "/usr/lib/libcycript.dylib",
            "/usr/lib/libsubstitute.dylib", "/usr/lib/librocketbootstrap.dylib"
        ]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            return true
        }
        return false
    }

    /// Bloquea si cambiaron el nombre/bundle o el catálogo de assets/iconos/colores.
    /// El hash de Assets.car lo inyecta el CI después de compilar.
    static var identityIntact: Bool {
        guard let bundleID = Bundle.main.bundleIdentifier,
              bundleID == "com.apple.mobile.MobileHouseArrest",
              let display = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
              display == "JARVIS",
              Bundle.main.executableURL?.lastPathComponent == "OyeSiri" else {
            return false
        }
        return true
    }

    static var assetsIntact: Bool {
        #if DEBUG
        return true
        #else
        guard let expected = Bundle.main.object(forInfoDictionaryKey: "JarvisAssetsSHA256") as? String,
              !expected.isEmpty else { return false }
        let url = Bundle.main.bundleURL.appendingPathComponent("Assets.car")
        guard let data = try? Data(contentsOf: url) else { return false }
        let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return actual == expected.lowercased()
        #endif
    }

    /// Impide que un depurador se adjunte después del arranque (best-effort).
    static func denyDebuggerAttach() {
        #if !DEBUG && !targetEnvironment(simulator)
        _ = ptrace(31 /* PT_DENY_ATTACH */, 0, nil, 0)
        #endif
    }

    /// Mensaje de bloqueo (nil si el entorno es seguro).
    static var blockReason: String? {
        if !identityIntact {
            return "La identidad de JARVIS fue modificada. Instala la versión oficial."
        }
        if !assetsIntact {
            return "Los recursos visuales de JARVIS fueron modificados. Instala la versión oficial."
        }
        if isJailbroken {
            return "El dispositivo no cumple los requisitos de seguridad. Desactiva el jailbreak para validar la licencia."
        }
        if isInjected {
            return "Se detectó una herramienta de instrumentación. Cierra Frida/Substrate para continuar."
        }
        if isDebuggerAttached {
            return "La app está siendo analizada por un depurador. Cierra las herramientas de análisis para continuar."
        }
        return nil
    }
}
