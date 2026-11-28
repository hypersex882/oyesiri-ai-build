import CryptoKit
import Darwin
import Foundation
import MachO
import ObjectiveC
import UIKit

/// Comprobaciones de integridad del entorno. La app no ejecuta lÃ³gica sensible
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

    /// Rutas y seÃ±ales habituales de jailbreak/rootless.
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

    /// Intentos de instrumentaciÃ³n/hooking (Frida, Substrate, Cycript, libhooker).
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

    /// Bloquea si cambiaron el nombre/bundle o el catÃ¡logo de assets/iconos/colores.
    /// El hash de Assets.car lo inyecta el CI despuÃ©s de compilar.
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

    /// InstrumentaciÃ³n dinÃ¡mica cargada en el proceso (Frida/Substitute/
    /// libhooker/ellekit). Complementa `isInjected` sin depender solo de rutas.
    static var isHookedDynamic: Bool {
        guard !isSimulator else { return false }
        let suspected = ["frida", "substitute", "libhooker", "ellekit", "cycript",
                         "librocketbootstrap", "mobilesubstrate", "tweak"]
        let count = _dyld_image_count()
        for index in 0..<count {
            guard let raw = _dyld_get_image_name(index) else { continue }
            let name = String(cString: raw).lowercased()
            for needle in suspected where name.contains(needle) { return true }
        }
        if let classNames = objc_getClassListProbe() {
            for name in classNames {
                let lowered = name.lowercased()
                if lowered.contains("frida") || lowered.contains("cycript") { return true }
            }
        }
        return false
    }

    /// Escucha local tÃ­pica de frida-server (27042/27043).
    static var isFridaListening: Bool {
        guard !isSimulator else { return false }
        for port in [27042, 27043] {
            if canConnectToLocalPort(port) { return true }
        }
        return false
    }

    private static func canConnectToLocalPort(_ port: UInt16) -> Bool {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let size = socklen_t(MemoryLayout<sockaddr_in>.size)
        let result = withUnsafePointer(to: &address) { pointer -> Int32 in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                connect(descriptor, socketAddress, size)
            }
        }
        return result == 0
    }

    private static func objc_getClassListProbe() -> [String]? {
        let expected = Int(objc_getClassList(nil, 0))
        guard expected > 0 else { return nil }
        let classes = UnsafeMutablePointer<AnyClass?>.allocate(capacity: expected)
        defer { classes.deallocate() }
        let real = Int(objc_getClassList(classes, Int32(expected)))
        guard real > 0 else { return nil }
        var names: [String] = []
        for index in 0..<real {
            if let type = classes[index] { names.append(NSStringFromClass(type)) }
        }
        return names
    }

    /// DetecciÃ³n de manipulaciÃ³n del reloj (para no extender una licencia
    /// caducada poniendo la hora atrÃ¡s). Guarda la fecha de arranque mÃ¡xima vista.
    static var clockTampered: Bool {
        let uptime = ProcessInfo.processInfo.systemUptime
        let bootEpoch = Int(Date().timeIntervalSince1970 - uptime)
        let key = "guard.bootEpoch.max.v1"
        let previous = Int(KeychainStore.string(for: key) ?? "") ?? 0
        if bootEpoch < previous - 180 { return true }
        if bootEpoch > previous { _ = KeychainStore.setString(String(bootEpoch), for: key) }
        return false
    }

    /// Mensaje de bloqueo (nil si el entorno es seguro).
    static var blockReason: String? {
        if !identityIntact {
            return "La identidad de JARVIS fue modificada. Instala la versiÃ³n oficial."
        }
        if !assetsIntact {
            return "Los recursos visuales de JARVIS fueron modificados. Instala la versiÃ³n oficial."
        }
        if isJailbroken {
            return "El dispositivo no cumple los requisitos de seguridad. Desactiva el jailbreak para validar la licencia."
        }
        if isInjected || isHookedDynamic || isFridaListening {
            return "Se detectÃ³ una herramienta de instrumentaciÃ³n. Cierra Frida/Substrate para continuar."
        }
        if isDebuggerAttached {
            return "La app estÃ¡ siendo analizada por un depurador. Cierra las herramientas de anÃ¡lisis para continuar."
        }
        if clockTampered {
            return "La hora del dispositivo no es fiable. Ajusta la fecha y hora automÃ¡ticas y reintÃ©ntalo."
        }
        return nil
    }
}
