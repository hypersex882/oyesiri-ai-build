import CryptoKit
import Darwin
import Foundation
import MachO

/// Comprobaciones de integridad del entorno y respuesta anti-tamper.
///
/// Reglas de producto (importantes para evitar falsos positivos):
/// - La app se distribuye como IPA SIN FIRMAR y se re-firma en el iPhone con
///   ESign/GBox. Por eso aquí NO se valida la firma de código, ni el
///   mobileprovision, ni los entitlements: en esa instalación cambiarían
///   siempre y bloquearían a clientes legítimos.
/// - Lo que sí se comprueba es lo que un atacante manipula para saltarse el
///   producto: assets del bundle, identidad, binarios embebidos, hooks,
///   depurador, jailbreak, reloj y las constantes críticas de la política.
/// - El bloqueo enseña un mensaje genérico con un código corto; el detalle
///   técnico (sin rutas ni secretos) va solo al servidor.
enum SecurityGuard {

    // MARK: - Modelo de señales

    /// Una evidencia independiente de manipulación.
    struct Signal: Equatable {
        enum Event: String {
            case identity = "tamper.identity"
            case assets = "tamper.assets"
            case dynamicHook = "hook.dynamic"
            case frida = "hook.frida"
            case debugger = "debugger"
            case jailbreak = "jailbreak"
            case clock = "clock"
            case policy = "tamper.policy"
        }

        let event: Event
        /// Detalle interno apto para el servidor: NO incluye rutas ni secretos.
        let detail: String
        /// Una integridad determinista (assets/identidad) pesa más que un indicio.
        let deterministic: Bool
    }

    /// Resultado de una evaluación completa.
    struct Assessment {
        let signals: [Signal]

        var isClean: Bool { signals.isEmpty }
        var events: [String] { Array(Set(signals.map { $0.event.rawValue })).sorted() }
        /// Número de categorías independientes disparadas.
        var independentSignals: Int { Set(signals.map { $0.event.rawValue }).count }
        /// Cruce de >= 2 señales independientes: condición para tratar el
        /// tamper como confirmado (nunca una sola variable).
        var isConfirmed: Bool { independentSignals >= 2 }
        /// Manipulación del propio contenido de la app (assets/identidad).
        var hasIntegrityViolation: Bool { signals.contains { $0.deterministic } }
        /// Resumen sin datos sensibles para el reporte.
        var summary: String { events.joined(separator: ",") }
    }

    // MARK: - API pública usada por la app

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// Mensaje genérico de bloqueo (no revela qué comprobación falló).
    static var blockReason: String? {
        let assessment = evaluate()
        guard !assessment.isClean else { return nil }
        return blockMessage(for: assessment)
    }

    /// Código corto para soporte: distingue "manipulación de integridad" de
    /// "entorno no confiable" sin decir qué check concreto saltó.
    static func blockMessage(for assessment: Assessment) -> String {
        genericBlockMessage(code: assessment.hasIntegrityViolation ? "SEC-1" : "SEC-2")
    }

    static func genericBlockMessage(code: String = "SEC-2") -> String {
        "JARVIS se ha bloqueado en este dispositivo por seguridad (\(code)). "
            + "Reinstala la versión oficial desde el canal de siempre."
    }

    static func killSwitchMessage() -> String {
        "JARVIS está desactivado temporalmente por seguridad (SEC-9). Inténtalo más tarde."
    }

    // MARK: - Evaluación (con caché corta para la UI)

    private static let evaluateLock = NSLock()
    private static var cachedAssessment: (value: Assessment, at: Date)?
    private static let cacheTTL: TimeInterval = 2.5

    /// Evalúa todas las señales. `force` re-ejecuta los checks (usar antes de
    /// cada operación sensible); sin `force` reutiliza un resultado de hace
    /// menos de 2,5 s para no castigar refrescos de UI.
    static func evaluate(force: Bool = false) -> Assessment {
        evaluateLock.lock()
        if !force, let cached = cachedAssessment, Date().timeIntervalSince(cached.at) < cacheTTL {
            evaluateLock.unlock()
            return cached.value
        }
        evaluateLock.unlock()

        var signals: [Signal] = []

        if !identityIntact {
            signals.append(Signal(event: .identity, detail: "bundle", deterministic: true))
        }
        if !assetsIntact {
            signals.append(Signal(event: .assets, detail: "assets", deterministic: true))
        }
        if !bundleBinariesPristine {
            signals.append(Signal(event: .dynamicHook, detail: "bundle-dylib", deterministic: false))
        }
        if isInjected || isHookedDynamic || hasHookSymbols {
            signals.append(Signal(event: .dynamicHook, detail: "process-image", deterministic: false))
        }
        if isFridaListening {
            signals.append(Signal(event: .frida, detail: "port", deterministic: false))
        }
        if isDebuggerAttached || isDebugEnvironment {
            signals.append(Signal(event: .debugger, detail: "debug", deterministic: false))
        }
        if isJailbroken {
            signals.append(Signal(event: .jailbreak, detail: "device", deterministic: false))
        }
        if clockTampered {
            signals.append(Signal(event: .clock, detail: "clock", deterministic: false))
        }
        if !policyIntact {
            signals.append(Signal(event: .policy, detail: "config", deterministic: false))
        }

        let assessment = Assessment(signals: signals)
        evaluateLock.lock()
        cachedAssessment = (assessment, Date())
        evaluateLock.unlock()
        return assessment
    }

    /// Fuerza una evaluación nueva (para operaciones sensibles).
    static func freshAssessment() -> Assessment {
        evaluate(force: true)
    }

    // MARK: - Contador de intentos (persistente en Keychain)

    private static let violationLock = NSLock()
    private static var memoryViolations = 0
    private static let violationKey = "guard.violations.v1"
    private static let violationCap = 999
    private static let violationEpochKey = "guard.violation.last.v1"
    private static let violationEpochTTL: TimeInterval = 30 * 86_400

    /// Cuenta un intento bloqueado. Devuelve el total acumulado (1 = primer
    /// bloqueo con pantalla; >= 2 habilita la parada dura si el cruce de
    /// señales lo confirma).
    @discardableResult
    static func registerViolation() -> Int {
        violationLock.lock()
        defer { violationLock.unlock() }
        let stored = Int(KeychainStore.string(for: violationKey) ?? "") ?? 0
        let previousEpoch = TimeInterval(KeychainStore.string(for: violationEpochKey) ?? "") ?? 0
        let recent = Date().timeIntervalSince1970 - previousEpoch <= violationEpochTTL
        let base = recent ? max(stored, memoryViolations) : 0
        let next = min(violationCap, base + 1)
        memoryViolations = next
        _ = KeychainStore.setString(String(next), for: violationKey)
        _ = KeychainStore.setString(String(Int(Date().timeIntervalSince1970)), for: violationEpochKey)
        return next
    }

    /// Total de intentos bloqueados registrados (0 si no hay o caducó).
    static var violationCount: Int {
        violationLock.lock()
        defer { violationLock.unlock() }
        let stored = Int(KeychainStore.string(for: violationKey) ?? "") ?? 0
        let previousEpoch = TimeInterval(KeychainStore.string(for: violationEpochKey) ?? "") ?? 0
        guard Date().timeIntervalSince1970 - previousEpoch <= violationEpochTTL else { return 0 }
        return max(stored, memoryViolations)
    }

    /// Decide si un intento bloqueado escala a parada dura.
    ///
    /// Nunca depende de una sola variable: exige el contador persistido >= 2
    /// (segunda vez) y, además, o bien el cruce de >= 2 señales independientes,
    /// o bien una violación de integridad determinista (assets/identidad) con
    /// el contador ya acumulado.
    /// - `requireConfirmed`: true en el arranque, para no dejar la app
    ///   inarrancable con un único falso positivo.
    static func shouldHardStop(
        assessment: Assessment,
        violations: Int,
        requireConfirmed: Bool
    ) -> Bool {
        guard !isSimulator else { return false }
        guard !assessment.isClean, violations >= 2 else { return false }
        if requireConfirmed { return assessment.isConfirmed }
        return assessment.isConfirmed || assessment.hasIntegrityViolation
    }

    // MARK: - Parada dura

    private static let hardStopLock = NSLock()
    private static var hardStopStarted = false

    /// Reporta al servidor ANTES de detenerse y, solo en Release y con
    /// manipulación re-confirmada, termina el proceso.
    ///
    /// En DEBUG no detiene nada: la app solo queda bloqueada en pantalla.
    /// Debe llamarse desde una cola de fondo (bloquea hasta ~1,4 s).
    static func hardStop(action: String, assessment: Assessment) {
        #if DEBUG
        _ = action
        _ = assessment
        return
        #else
        guard !isSimulator else { return }
        hardStopLock.lock()
        if hardStopStarted {
            hardStopLock.unlock()
            return
        }
        hardStopStarted = true
        hardStopLock.unlock()

        let violations = violationCount
        let detail = reportDetail(assessment: assessment, action: action, violations: violations)
        // 1) El evento sale antes de parar (espera acotada, nunca bloquea main).
        SecurityEventReporter.reportBlocking(
            "tamper.hardstop",
            detail: detail,
            severity: "critical",
            timeout: 1.0
        )
        // 2) Margen para que la petición termine de salir (250-500 ms).
        usleep(350_000)
        // 3) Re-confirmación independiente en el momento exacto de parar.
        let fallback = evaluate(force: true)
        let confirmedNow = fallback.isConfirmed
            || (fallback.hasIntegrityViolation && violationCount >= 2)
        guard !fallback.isClean, confirmedNow else { return }
        abort()
        #endif
    }

    /// Conveniencia: parada dura evaluando el estado actual. Llamar SOLO desde
    /// una cola de fondo (bloquea hasta ~1,4 s para reportar antes de parar).
    static func hardStop(reason: String) {
        hardStop(action: reason, assessment: freshAssessment())
    }

    // MARK: - Reporte

    private static let reportLock = NSLock()
    private static var reportedEvents: [String: Date] = [:]
    private static let reportInterval: TimeInterval = 60

    /// Envía un evento por cada categoría disparada (máximo 1 vez por minuto y
    /// categoría) con un detalle sin rutas ni secretos.
    static func report(assessment: Assessment, action: String) {
        guard !assessment.isClean else { return }
        let violations = violationCount
        let detail = reportDetail(assessment: assessment, action: action, violations: violations)
        for event in assessment.events {
            reportLock.lock()
            let last = reportedEvents[event]
            let now = Date()
            if let last, now.timeIntervalSince(last) < reportInterval {
                reportLock.unlock()
                continue
            }
            reportedEvents[event] = now
            reportLock.unlock()
            SecurityEventReporter.report(event, detail: detail, severity: "critical")
        }
    }

    static func reportDetail(
        assessment: Assessment,
        action: String,
        violations: Int
    ) -> String {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        var parts: [String] = []
        parts.append("action=\(action)")
        parts.append("events=\(assessment.summary)")
        parts.append("n=\(violations)")
        parts.append("build=\(AppVersion.build)")
        parts.append("ver=\(AppVersion.short)")
        parts.append("ios=\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)")
        return parts.joined(separator: ";")
    }

    // MARK: - Identidad y assets

    /// Bloquea si cambiaron el nombre/bundle o el ejecutable. El hash de
    /// Assets.car lo inyecta el CI después de compilar.
    ///
    /// No se comprueba la ruta instalada (el .app puede renombrarlo un firmador
    /// legítimo) ni la firma de código: ESign/GBox re-firman siempre.
    static var identityIntact: Bool {
        guard let bundleID = Bundle.main.bundleIdentifier,
              bundleID == "com.apple.mobile.MobileHouseArrest",
              let display = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
              display == "JARVIS",
              Bundle.main.executableURL?.lastPathComponent == "OyeSiri" else {
            return false
        }
        // El nombre del producto debe seguir siendo el que produce project.yml.
        if let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String,
           !name.isEmpty, name != "OyeSiri" {
            return false
        }
        return true
    }

    static var assetsIntact: Bool {
        #if DEBUG
        return true
        #else
        // El hash lo inyecta el CI (Codemagic) después de compilar. Si falta,
        // se trata como pipeline sin inyección, NO como tamper: bloquear aquí
        // dejaría inarrancable cualquier build de otra vía (p. ej. GitHub
        // Actions), y un atacante podría quitarla igualmente del binario.
        guard let expected = Bundle.main.object(forInfoDictionaryKey: "JarvisAssetsSHA256") as? String,
              !expected.isEmpty else {
            return true
        }
        guard expected.count == 64 else { return false }
        let url = Bundle.main.bundleURL.appendingPathComponent("Assets.car")
        guard let data = try? Data(contentsOf: url) else { return false }
        let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return actual == expected.lowercased()
        #endif
    }

    // MARK: - Binarios embebidos en el propio bundle

    /// Nombres permitidos dentro de Frameworks/ y PlugIns/.
    ///
    /// Hoy el proyecto no embebe ningún framework ni app extension (el IPA
    /// publicado no tiene `Frameworks/` ni `PlugIns/`). Si en el futuro se
    /// añade uno de forma legítima, hay que listarlo aquí en la MISMA entrega
    /// para no bloquear a los clientes. Ojo: un firmador que inyecte tweaks
    /// (ESign con «inject dylib» activado) también aparecerá aquí; eso es una
    /// app modificada y el bloqueo es intencionado.
    private static let allowedEmbeddedNames: Set<String> = []

    /// true si el bundle no lleva dylibs/frameworks/extensiones inesperadas.
    static var bundleBinariesPristine: Bool {
        #if DEBUG
        return true
        #else
        guard !isSimulator else { return true }
        let fileManager = FileManager.default
        let bundleURL = Bundle.main.bundleURL
        let directories = ["Frameworks", "PlugIns"]
        for directory in directories {
            let url = bundleURL.appendingPathComponent(directory, isDirectory: true)
            guard let entries = try? fileManager.contentsOfDirectory(atPath: url.path) else { continue }
            for name in entries where !name.hasPrefix(".") {
                let lowered = name.lowercased()
                if allowedEmbeddedNames.contains(name) || allowedEmbeddedNames.contains(lowered) {
                    continue
                }
                if lowered.hasSuffix(".dylib") || lowered.hasSuffix(".framework")
                    || lowered.hasSuffix(".appex") || lowered.hasSuffix(".so") {
                    return false
                }
            }
        }
        // Un dylib suelto en la raíz del .app también es inyección.
        if let rootEntries = try? fileManager.contentsOfDirectory(atPath: bundleURL.path) {
            for name in rootEntries where name.lowercased().hasSuffix(".dylib") {
                return false
            }
        }
        return true
        #endif
    }

    // MARK: - Hooks / instrumentación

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

    /// Variables de entorno que delatan depuración/instrumentación. En DEBUG
    /// se ignora todo (Xcode las define y no es un ataque).
    private static var isDebugEnvironment: Bool {
        #if DEBUG
        return false
        #else
        guard !isSimulator else { return false }
        let keys = [
            "__XCODE_BUILT_PRODUCTS_DIR_PATHS", "OS_ACTIVITY_DT_MODE",
            "XCTestConfigurationFilePath", "XCTestBundlePath",
            "DYLD_LIBRARY_PATH", "DYLD_FRAMEWORK_PATH"
        ]
        for key in keys where getenv(key) != nil { return true }
        let injectKeys = [
            "DYLD_INSERT_LIBRARIES", "DYLD_FALLBACK_LIBRARY_PATH",
            "DYLD_VERSIONED_LIBRARY_PATH", "DYLD_PRINT_LIBRARIES",
            "FRIDA", "FRIDA_SERVER", "CYCRIPT", "MSSAFEMODE", "SUBSTRATE"
        ]
        for key in injectKeys where getenv(key) != nil { return true }
        return false
        #endif
    }

    /// Símbolos que solo exportan inyectores conocidos (Substrate/Frida).
    private static var hasHookSymbols: Bool {
        #if DEBUG
        return false
        #else
        guard !isSimulator else { return false }
        let symbols = [
            "MSHookFunction", "MSGetImageByName", "MSFindSymbol",
            "frida_agent_main", "frida_gadget_main"
        ]
        guard let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2) else { return false }
        for symbol in symbols where dlsym(defaultHandle, symbol) != nil { return true }
        return false
        #endif
    }

    /// Instrumentación dinámica cargada en el proceso (Frida/Substitute/
    /// libhooker/ellekit). Complementa `isInjected` sin depender de rutas.
    static var isHookedDynamic: Bool {
        #if DEBUG
        return false
        #else
        guard !isSimulator else { return false }
        let suspected = ["frida", "substitute", "libhooker", "ellekit", "cycript",
                         "librocketbootstrap", "mobilesubstrate"]
        let count = _dyld_image_count()
        for index in 0..<count {
            guard let raw = _dyld_get_image_name(index) else { continue }
            let name = String(cString: raw).lowercased()
            for needle in suspected where name.contains(needle) { return true }
        }
        return false
        #endif
    }

    /// Escucha local típica de frida-server (27042/27043).
    static var isFridaListening: Bool {
        #if DEBUG
        return false
        #else
        guard !isSimulator else { return false }
        for port: UInt16 in [27042, 27043] {
            if canConnectToLocalPort(port) { return true }
        }
        return false
        #endif
    }

    /// Compatibilidad con llamadas existentes: rutas, variables y símbolos de
    /// instrumentación ya conocidos.
    static var isInjected: Bool {
        #if DEBUG
        return false
        #else
        guard !isSimulator else { return false }
        let envKeys = ["DYLD_INSERT_LIBRARIES", "FRIDA", "FRIDA_SERVER", "CYCRIPT",
                       "MSSAFEMODE", "SUBSTRATE"]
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
        #endif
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
        // Loopback: un puerto cerrado devuelve ECONNREFUSED de inmediato; si
        // frida-server escucha, connect() tiene éxito y devuelve 0.
        let result = withUnsafePointer(to: &address) { pointer -> Int32 in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                connect(descriptor, socketAddress, size)
            }
        }
        return result == 0
    }

    // MARK: - Jailbreak

    /// Rutas y señales habituales de jailbreak/rootless.
    ///
    /// No se usa la vieja sonda de escritura en `/private`: en iOS 17/18 el
    /// backend kernel de la app escapa del sandbox a propósito y esa escritura
    /// pasaría a tener éxito, marcando como "jailbreak" un dispositivo limpio
    /// justo después de DESBLOQUEAR. Se detecta por rutas/entorno, que no
    /// cambian al ejecutar nuestra propia cadena.
    static var isJailbroken: Bool {
        #if DEBUG
        return false
        #else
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
            "/var/jb/usr/lib/libsubstitute.dylib",
            "/bin/bash",
            "/usr/bin/ssh"
        ]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            return true
        }
        if getenv("DYLD_INSERT_LIBRARIES") != nil { return true }
        return false
        #endif
    }

    // MARK: - Reloj

    private static let clockLock = NSLock()

    /// Detección de manipulación del reloj (para no extender una licencia
    /// caducada poniendo la hora atrás).
    ///
    /// Se compara contra dos máximos persistidos: el reloj de pared visto y el
    /// `kern.boottime` de cada arranque. No se usa `systemUptime` porque no
    /// cuenta bien el sueño del dispositivo y daría falsos positivos tras
    /// reiniciar un iPhone que estuvo horas en reposo.
    static var clockTampered: Bool {
        clockLock.lock()
        defer { clockLock.unlock() }
        let now = Date().timeIntervalSince1970

        // 1) Retroceso del reloj en caliente contra el máximo ya visto.
        let wallKey = "guard.wallclock.max.v1"
        let lastWall = TimeInterval(KeychainStore.string(for: wallKey) ?? "") ?? 0
        if lastWall > 0, now < lastWall - 300 { return true }
        if now > lastWall + 30 {
            _ = KeychainStore.setString(String(Int(now)), for: wallKey)
        }

        // 2) Retroceso entre arranques comparando kern.boottime.
        let bootKey = "guard.boottime.max.v1"
        let previousBoot = Int(KeychainStore.string(for: bootKey) ?? "") ?? 0
        if let boot = bootTimestamp() {
            if previousBoot > 0, boot < previousBoot - 300 { return true }
            if boot > previousBoot {
                _ = KeychainStore.setString(String(boot), for: bootKey)
            }
        }
        return false
    }

    private static func bootTimestamp() -> Int? {
        var value = timeval()
        var size = MemoryLayout<timeval>.size
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        let result = mib.withUnsafeMutableBufferPointer { pointer -> Int32 in
            sysctl(pointer.baseAddress, 2, &value, &size, nil, 0)
        }
        guard result == 0, value.tv_sec > 0 else { return nil }
        return Int(value.tv_sec)
    }

    // MARK: - Integridad de la política (constantes críticas duplicadas)

    /// Lista literal e independiente de las constantes críticas. Un atacante
    /// que parchee RemoteConfig en el binario tiene que parchear también esta
    /// lista, y aun así el resto de comprobaciones siguen en pie.
    ///
    /// Si se rotan hosts/claves, actualizar AMBOS sitios en la misma entrega.
    private enum PolicyBaseline {
        static let studioHost = "estudio.hypersexresellers.com"
        static let panelHost = "hypersexresellers.com"
        static let licenseHost = "rx7licen.hypersexapp.workers.dev"
        static let signingKey = "H3An9xd14mWs/zmhEZC1EhLW1nCTos3HeRmwL1McLIg="
        static let manifestPath = "/api/app/manifest"
        static let versionPath = "/api/app/version"
    }

    static var policyIntact: Bool {
        guard let studioHost = RemoteConfig.studioBase.host?.lowercased(),
              let panelHost = RemoteConfig.panelBase.host?.lowercased(),
              let licenseHost = RemoteConfig.licenseBase.host?.lowercased() else {
            return false
        }
        guard studioHost == PolicyBaseline.studioHost,
              panelHost == PolicyBaseline.panelHost,
              licenseHost == PolicyBaseline.licenseHost else {
            return false
        }
        guard RemoteConfig.studioBase.scheme?.lowercased() == "https",
              RemoteConfig.panelBase.scheme?.lowercased() == "https",
              RemoteConfig.licenseBase.scheme?.lowercased() == "https" else {
            return false
        }
        // La allowlist debe seguir siendo exactamente los tres hosts oficiales:
        // si alguien añade uno, la app deja de hablar solo con el Estudio.
        let expectedHosts: Set<String> = [
            PolicyBaseline.studioHost, PolicyBaseline.panelHost, PolicyBaseline.licenseHost
        ]
        guard RemoteConfig.allowedHosts == expectedHosts else { return false }
        guard RemoteConfig.packageSigningPublicKey == PolicyBaseline.signingKey else { return false }
        guard !RemoteConfig.pinnedSPKI.isEmpty else { return false }
        guard RemoteConfig.securityManifestPath == PolicyBaseline.manifestPath,
              RemoteConfig.appVersionPath == PolicyBaseline.versionPath else {
            return false
        }
        return true
    }

    // MARK: - Kill-switch remoto

    private static let killSwitchLock = NSLock()
    private static var lastKillSwitchProbe: Date = .distantPast
    private static let killSwitchProbeInterval: TimeInterval = 300

    /// Pregunta al Estudio si el bloqueo total (panic) está activo.
    ///
    /// No se inventan endpoints: se usa la ruta de opciones de AIM que ya
    /// existe; con el bloqueo activo el servidor responde 503
    /// `{ "error": "panic", "panic": { "active": true } }` (server.py), mientras
    /// que sin sesión responde 401 y sin bloqueo cualquier otra respuesta.
    /// Cualquier fallo de red se trata como "sin bloqueo": la app nunca se
    /// bloquea por no poder preguntar.
    static func probeRemoteKillSwitch() async -> String? {
        #if DEBUG
        return nil
        #else
        guard !isSimulator else { return nil }
        killSwitchLock.lock()
        let now = Date()
        if now.timeIntervalSince(lastKillSwitchProbe) < killSwitchProbeInterval {
            killSwitchLock.unlock()
            return nil
        }
        lastKillSwitchProbe = now
        killSwitchLock.unlock()

        let url = RemoteConfig.studioBase.appendingPathComponent(RemoteConfig.aimOptionsPath)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("ios", forHTTPHeaderField: "X-Jarvis-Client")
        request.setValue(AppVersion.build, forHTTPHeaderField: "X-Jarvis-Build")

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration)
        do {
            let (data, response) = try await session.data(for: request)
            session.invalidateAndCancel()
            guard let http = response as? HTTPURLResponse, http.statusCode == 503 else {
                return nil
            }
            guard let object = try? JSONSerialization.jsonObject(with: data),
                  let root = object as? [String: Any],
                  (root["error"] as? String)?.lowercased() == "panic",
                  let state = root["panic"] as? [String: Any],
                  (state["active"] as? NSNumber)?.boolValue == true else {
                return nil
            }
            let message = (root["message"] as? String) ?? ""
            return message.isEmpty ? killSwitchMessage() : message
        } catch {
            session.invalidateAndCancel()
            return nil
        }
        #endif
    }
}
