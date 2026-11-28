import CryptoKit
import Darwin
import Foundation
import MachO
import ObjectiveC

/// `ptrace` no está expuesto por el SDK de iOS a Swift; se declara el símbolo
/// C de libSystem directamente (`int ptrace(int, pid_t, caddr_t, int)`).
@_silgen_name("ptrace")
private func jarvis_ptrace(
    _ request: Int32,
    _ pid: Int32,
    _ address: UnsafeMutableRawPointer?,
    _ data: Int32
) -> Int32

/// Comprobaciones de integridad del entorno y respuesta anti-tamper.
///
/// Reglas de producto (importantes para evitar falsos positivos):
/// - La app se distribuye como IPA SIN FIRMAR y se re-firma en el iPhone con
///   ESign/GBox. Por eso aquÃ­ NO se valida la firma de cÃ³digo, ni el
///   mobileprovision, ni los entitlements: en esa instalaciÃ³n cambiarÃ­an
///   siempre y bloquearÃ­an a clientes legÃ­timos.
/// - Lo que sÃ­ se comprueba es lo que un atacante manipula para saltarse el
///   producto: assets del bundle, identidad, binarios embebidos, hooks,
///   depurador, jailbreak, reloj y las constantes crÃ­ticas de la polÃ­tica.
/// - El bloqueo enseÃ±a un mensaje genÃ©rico con un cÃ³digo corto; el detalle
///   tÃ©cnico (sin rutas ni secretos) va solo al servidor.
enum SecurityGuard {

    // MARK: - Modelo de seÃ±ales

    /// Una evidencia independiente de manipulaciÃ³n.
    struct Signal: Equatable {
        enum Event: String {
            case identity = "tamper.identity"
            case assets = "tamper.assets"
            case binary = "tamper.binary"
            case decoy = "tamper.decoy"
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
        /// Una integridad determinista (assets/identidad) pesa mÃ¡s que un indicio.
        let deterministic: Bool
    }

    /// Resultado de una evaluaciÃ³n completa.
    struct Assessment {
        let signals: [Signal]
        /// Evidencias por categorÃ­a: SOLO nombres y marcadores del sistema,
        /// nunca rutas del usuario ni contenido de archivos.
        let evidence: [String: [String]]

        init(signals: [Signal], evidence: [String: [String]] = [:]) {
            self.signals = signals
            self.evidence = evidence
        }

        var isClean: Bool { signals.isEmpty }
        var events: [String] { Array(Set(signals.map { $0.event.rawValue })).sorted() }
        /// NÃºmero de categorÃ­as independientes disparadas.
        var independentSignals: Int { Set(signals.map { $0.event.rawValue }).count }
        /// Cruce de >= 2 seÃ±ales independientes: condiciÃ³n para tratar el
        /// tamper como confirmado (nunca una sola variable).
        var isConfirmed: Bool { independentSignals >= 2 }
        /// ManipulaciÃ³n del propio contenido de la app (assets/identidad).
        var hasIntegrityViolation: Bool { signals.contains { $0.deterministic } }
        /// Resumen sin datos sensibles para el reporte.
        var summary: String { events.joined(separator: ",") }
        /// CÃ³digo corto mostrado al usuario y enviado en la telemetrÃ­a.
        var blockCode: String { hasIntegrityViolation ? "SEC-1" : "SEC-2" }
    }

    // MARK: - API pÃºblica usada por la app

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// Mensaje genÃ©rico de bloqueo (no revela quÃ© comprobaciÃ³n fallÃ³).
    static var blockReason: String? {
        let assessment = evaluate()
        guard !assessment.isClean else { return nil }
        return blockMessage(for: assessment)
    }

    /// CÃ³digo corto para soporte: distingue "manipulaciÃ³n de integridad" de
    /// "entorno no confiable" sin decir quÃ© check concreto saltÃ³.
    static func blockMessage(for assessment: Assessment) -> String {
        genericBlockMessage(code: blockCode(for: assessment))
    }

    /// CÃ³digo SEC-1 (integridad) / SEC-2 (entorno) del assessment actual.
    static func blockCode(for assessment: Assessment) -> String {
        assessment.blockCode
    }

    static func genericBlockMessage(code: String = "SEC-2") -> String {
        "JARVIS se ha bloqueado en este dispositivo por seguridad (\(code)). "
            + "Reinstala la versiÃ³n oficial desde el canal de siempre."
    }

    static func killSwitchMessage() -> String {
        "JARVIS estÃ¡ desactivado temporalmente por seguridad (SEC-9). IntÃ©ntalo mÃ¡s tarde."
    }

    // MARK: - EvaluaciÃ³n (con cachÃ© corta para la UI)

    private static let evaluateLock = NSLock()
    private static var cachedAssessment: (value: Assessment, at: Date)?
    private static let cacheTTL: TimeInterval = 2.5

    /// EvalÃºa todas las seÃ±ales. `force` re-ejecuta los checks (usar antes de
    /// cada operaciÃ³n sensible); sin `force` reutiliza un resultado de hace
    /// menos de 2,5 s para no castigar refrescos de UI.
    static func evaluate(force: Bool = false) -> Assessment {
        evaluateLock.lock()
        if !force, let cached = cachedAssessment, Date().timeIntervalSince(cached.at) < cacheTTL {
            evaluateLock.unlock()
            return cached.value
        }
        evaluateLock.unlock()

        var signals: [Signal] = []
        var evidence: [String: [String]] = [:]

        // La identidad (Bundle ID/nombre/ejecutable) NO es señal de bloqueo:
        // ESign/GBox reescriben el Bundle ID al firmar con perfiles no wildcard y
        // eso producía falsos SEC-1 en clientes legítimos. El tamper real se
        // detecta por hash de binario/assets y por la política de red (abajo).
        if !assetsIntact {
            signals.append(Signal(event: .assets, detail: "assets", deterministic: true))
            evidence["tamper.assets"] = ["Assets.car"]
        }
        var hookEvidence = bundleUnexpectedBinaries()
        hookEvidence.append(contentsOf: injectedIndicators())
        hookEvidence.append(contentsOf: hookedImageNames())
        hookEvidence.append(contentsOf: hookSymbolNames())
        // Load commands del propio Mach-O que cargan dylibs con nombre de
        // herramienta (frida/objection/â€¦) â†’ misma categorÃ­a hook.dynamic.
        hookEvidence.append(contentsOf: binaryInspection.suspiciousDylibs)
        // MÃ©todos de clases ObjC de la app cuyo IMP vive fuera de su __TEXT
        // (swizzling/hook genÃ©rico detectado por direcciÃ³n, sin allowlist).
        hookEvidence.append(contentsOf: swizzleEvidence)
        if !hookEvidence.isEmpty {
            signals.append(Signal(event: .dynamicHook, detail: "process-image", deterministic: false))
            evidence["hook.dynamic"] = hookEvidence
        }
        if let binaryEvidence = binaryTextSignal() {
            // Secciones de cÃ³digo distintas del hash FIRMADO por el servidor o,
            // si no hay manifest, del que inyectÃ³ el CI. Si el atacante parchea
            // el binario y reescribe las claves del Info.plist, el valor firmado
            // sigue delatÃ¡ndolo (no puede falsificar la firma Ed25519).
            // deterministic=false: hardstop solo con la regla existente.
            signals.append(Signal(event: .binary, detail: "text-hash", deterministic: false))
            evidence["tamper.binary"] = binaryEvidence
        }
        let decoyEvidence = decoyIndicators()
        if !decoyEvidence.isEmpty {
            // Trampa: flags que solo un parche de "desactivar seguridad" fija.
            signals.append(Signal(event: .decoy, detail: "decoy-flag", deterministic: false))
            evidence["tamper.decoy"] = decoyEvidence
        }
        let fridaEvidence = fridaIndicators()
        if !fridaEvidence.isEmpty {
            signals.append(Signal(event: .frida, detail: "port", deterministic: false))
            evidence["hook.frida"] = fridaEvidence
        }
        let debugEvidence = debuggerIndicators() + debugEnvironmentKeys()
        if !debugEvidence.isEmpty {
            signals.append(Signal(event: .debugger, detail: "debug", deterministic: false))
            evidence["debugger"] = debugEvidence
        }
        let jailbreakEvidence = jailbreakIndicators()
        if !jailbreakEvidence.isEmpty {
            signals.append(Signal(event: .jailbreak, detail: "device", deterministic: false))
            evidence["jailbreak"] = jailbreakEvidence
        }
        if clockTampered {
            signals.append(Signal(event: .clock, detail: "clock", deterministic: false))
            evidence["clock"] = ["rollback"]
        }
        let policyEvidence = policyMismatchFields()
        if !policyEvidence.isEmpty {
            signals.append(Signal(event: .policy, detail: "config", deterministic: false))
            evidence["tamper.policy"] = policyEvidence
        }

        let assessment = Assessment(signals: signals, evidence: evidence)
        evaluateLock.lock()
        cachedAssessment = (assessment, Date())
        evaluateLock.unlock()
        return assessment
    }

    /// Fuerza una evaluaciÃ³n nueva (para operaciones sensibles).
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
    /// seÃ±ales lo confirma).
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

    /// Total de intentos bloqueados registrados (0 si no hay o caducÃ³).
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
    /// (segunda vez) y, ademÃ¡s, o bien el cruce de >= 2 seÃ±ales independientes,
    /// o bien una violaciÃ³n de integridad determinista (assets/identidad) con
    /// el contador ya acumulado.
    /// - `requireConfirmed`: true en el arranque, para no dejar la app
    ///   inarrancable con un Ãºnico falso positivo.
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
    /// manipulaciÃ³n re-confirmada, termina el proceso.
    ///
    /// En DEBUG no detiene nada: la app solo queda bloqueada en pantalla.
    /// Debe llamarse desde una cola de fondo (bloquea hasta ~1,6 s).
    /// - Parameter telemetry: si es nil se compone con las evidencias actuales.
    static func hardStop(
        action: String,
        assessment: Assessment,
        telemetry: AudienceTelemetry? = nil
    ) {
        #if DEBUG
        _ = action
        _ = assessment
        _ = telemetry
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
        let telemetryPayload = telemetry ?? AudienceTelemetry.make(
            action: action,
            blockCode: blockCode(for: assessment),
            violations: violations,
            evidence: assessment.evidence
        )
        // 1) El evento sale antes de parar (espera acotada, nunca bloquea main).
        //    En la parada dura la telemetrÃ­a viaja en el mismo POST y se espera
        //    hasta 1,2 s para que llegue al Estudio antes del abort().
        SecurityEventReporter.reportBlocking(
            "tamper.hardstop",
            detail: detail,
            severity: "critical",
            timeout: 1.2,
            telemetry: telemetryPayload
        )
        // 2) Margen para que la peticiÃ³n termine de salir (250-500 ms).
        usleep(350_000)
        // 3) Re-confirmaciÃ³n independiente en el momento exacto de parar.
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

    /// EnvÃ­a un evento por cada categorÃ­a disparada (mÃ¡ximo 1 vez por minuto y
    /// categorÃ­a) con un detalle sin rutas ni secretos. Incluye la telemetrÃ­a
    /// de entorno/firmante para que el dueÃ±o pueda correlacionar el ataque.
    static func report(
        assessment: Assessment,
        action: String,
        telemetry: AudienceTelemetry? = nil
    ) {
        guard !assessment.isClean else { return }
        let violations = violationCount
        let detail = reportDetail(assessment: assessment, action: action, violations: violations)
        let telemetryPayload = telemetry ?? AudienceTelemetry.make(
            action: action,
            blockCode: blockCode(for: assessment),
            violations: violations,
            evidence: assessment.evidence
        )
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
            SecurityEventReporter.report(
                event,
                detail: detail,
                severity: "critical",
                telemetry: telemetryPayload
            )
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
    /// Assets.car lo inyecta el CI despuÃ©s de compilar.
    ///
    /// No se comprueba la ruta instalada (el .app puede renombrarlo un firmador
    /// legÃ­timo) ni la firma de cÃ³digo: ESign/GBox re-firman siempre.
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
        // El hash lo inyecta el CI (Codemagic) despuÃ©s de compilar. Si falta,
        // se trata como pipeline sin inyecciÃ³n, NO como tamper: bloquear aquÃ­
        // dejarÃ­a inarrancable cualquier build de otra vÃ­a (p. ej. GitHub
        // Actions), y un atacante podrÃ­a quitarla igualmente del binario.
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
    /// Hoy el proyecto no embebe ningÃºn framework ni app extension (el IPA
    /// publicado no tiene `Frameworks/` ni `PlugIns/`). Si en el futuro se
    /// aÃ±ade uno de forma legÃ­tima, hay que listarlo aquÃ­ en la MISMA entrega
    /// para no bloquear a los clientes. Ojo: un firmador que inyecte tweaks
    /// (ESign con Â«inject dylibÂ» activado) tambiÃ©n aparecerÃ¡ aquÃ­; eso es una
    /// app modificada y el bloqueo es intencionado.
    private static let allowedEmbeddedNames: Set<String> = []

    /// true si el bundle no lleva dylibs/frameworks/extensiones inesperadas.
    static var bundleBinariesPristine: Bool {
        bundleUnexpectedBinaries().isEmpty
    }

    /// Nombres (nunca rutas del usuario) de binarios embebidos fuera de la
    /// allowlist: "Frameworks/evil.dylib", "PlugIns/X.appex" o "evil.dylib".
    private static func bundleUnexpectedBinaries() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        var found: [String] = []
        let fileManager = FileManager.default
        let bundleURL = Bundle.main.bundleURL
        for directory in ["Frameworks", "PlugIns"] {
            let url = bundleURL.appendingPathComponent(directory, isDirectory: true)
            guard let entries = try? fileManager.contentsOfDirectory(atPath: url.path) else { continue }
            for name in entries where !name.hasPrefix(".") {
                let lowered = name.lowercased()
                if allowedEmbeddedNames.contains(name) || allowedEmbeddedNames.contains(lowered) {
                    continue
                }
                if lowered.hasSuffix(".dylib") || lowered.hasSuffix(".framework")
                    || lowered.hasSuffix(".appex") || lowered.hasSuffix(".so") {
                    found.append(directory + "/" + name)
                }
            }
        }
        // Un dylib suelto en la raÃ­z del .app tambiÃ©n es inyecciÃ³n.
        if let rootEntries = try? fileManager.contentsOfDirectory(atPath: bundleURL.path) {
            for name in rootEntries where name.lowercased().hasSuffix(".dylib") {
                found.append(name)
            }
        }
        return found
        #endif
    }

    // MARK: - Hooks / instrumentaciÃ³n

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

    /// Variables de entorno que delatan depuraciÃ³n/instrumentaciÃ³n. En DEBUG
    /// se ignora todo (Xcode las define y no es un ataque).
    private static var isDebugEnvironment: Bool {
        !debugEnvironmentKeys().isEmpty
    }

    /// Nombres de las variables de entorno sospechosas presentes (no valores).
    private static func debugEnvironmentKeys() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        var found: [String] = []
        let debugKeys = [
            "__XCODE_BUILT_PRODUCTS_DIR_PATHS", "OS_ACTIVITY_DT_MODE",
            "XCTestConfigurationFilePath", "XCTestBundlePath",
            "DYLD_LIBRARY_PATH", "DYLD_FRAMEWORK_PATH"
        ]
        for key in debugKeys where getenv(key) != nil { found.append(key) }
        let injectKeys = [
            "DYLD_INSERT_LIBRARIES", "DYLD_FALLBACK_LIBRARY_PATH",
            "DYLD_VERSIONED_LIBRARY_PATH", "DYLD_PRINT_LIBRARIES",
            "FRIDA", "FRIDA_SERVER", "CYCRIPT", "MSSAFEMODE", "SUBSTRATE"
        ]
        for key in injectKeys where getenv(key) != nil { found.append(key) }
        return found
        #endif
    }

    /// Marcadores de depuraciÃ³n activos: "ptrace" + variables de entorno.
    private static func debuggerIndicators() -> [String] {
        var found: [String] = []
        if isDebuggerAttached { found.append("ptrace") }
        return found
    }

    /// SÃ­mbolos que solo exportan inyectores conocidos (Substrate/Frida).
    private static func hookSymbolNames() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        let symbols = [
            "MSHookFunction", "MSGetImageByName", "MSFindSymbol",
            "frida_agent_main", "frida_gadget_main"
        ]
        guard let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2) else { return [] }
        return symbols.filter { dlsym(defaultHandle, $0) != nil }
        #endif
    }

    /// Nombres de las imÃ¡genes cargadas sospechosas (solo el nombre del
    /// archivo, nunca la ruta completa del contenedor). Incluye tweaks clÃ¡sicos
    /// y herramientas de volcado/anÃ¡lisis (dumpdecrypted, fridump, objection,
    /// class-dump, SSLKillSwitch, Flex, Columbaâ€¦).
    private static func hookedImageNames() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        let suspected = ["frida", "substitute", "libhooker", "ellekit", "cycript",
                         "librocketbootstrap", "mobilesubstrate",
                         "dumpdecrypted", "fridump", "objection", "frida-trace",
                         "class-dump", "sslkillswitch", "columba"]
        // "flex" es demasiado genÃ©rico ("FlexibleDisplay"): solo cuenta como
        // token de framework/dylib (p. ej. Flex.dylib / Flex.framework).
        let tokenNeedles = ["flex"]
        var found: [String] = []
        let count = _dyld_image_count()
        for index in 0..<count {
            guard let raw = _dyld_get_image_name(index) else { continue }
            let path = String(cString: raw)
            let fileName = (path as NSString).lastPathComponent
            let loweredName = fileName.lowercased()
            if suspected.contains(where: { loweredName.contains($0) })
                || hasDelimitedToken(loweredName, tokens: tokenNeedles) {
                found.append(fileName)
            }
        }
        return found
        #endif
    }

    /// true si `name` contiene `token` delimitado por algo que no sea letra o
    /// nÃºmero (p. ej. "flex.dylib", "libflex-frida.dylib") â€” evita falsos
    /// positivos con palabras que empiezan por el token ("FlexibleDisplay").
    private static func hasDelimitedToken(_ name: String, tokens: [String]) -> Bool {
        for token in tokens {
            var searchStart = name.startIndex
            while let range = name.range(of: token, range: searchStart..<name.endIndex) {
                let before = range.lowerBound > name.startIndex
                    ? name[name.index(before: range.lowerBound)] : nil
                let after = range.upperBound < name.endIndex
                    ? name[range.upperBound] : nil
                let beforeOK = before == nil || !(before!.isLetter || before!.isNumber)
                let afterOK = after == nil || !(after!.isLetter || after!.isNumber)
                if beforeOK && afterOK { return true }
                searchStart = range.upperBound
            }
        }
        return false
    }

    /// Compatibilidad: indica si hay instrumentaciÃ³n dinÃ¡mica.
    static var isHookedDynamic: Bool {
        !hookedImageNames().isEmpty
    }

    /// Puertos locales de frida-server que escuchan (marcador sin datos).
    private static func fridaIndicators() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        var found: [String] = []
        for port: UInt16 in [27042, 27043] where canConnectToLocalPort(port) {
            found.append("127.0.0.1:\(port)")
        }
        return found
        #endif
    }

    /// Compatibilidad: hay puerto de frida escuchando.
    static var isFridaListening: Bool {
        !fridaIndicators().isEmpty
    }

    /// Compatibilidad: rutas, variables y sÃ­mbolos de instrumentaciÃ³n conocidos.
    private static func injectedIndicators() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        var found: [String] = []
        let envKeys = ["DYLD_INSERT_LIBRARIES", "FRIDA", "FRIDA_SERVER", "CYCRIPT",
                       "MSSAFEMODE", "SUBSTRATE"]
        for key in envKeys where getenv(key) != nil { found.append(key) }
        let paths = [
            "/usr/lib/frida", "/usr/lib/libfrida-gadget.dylib",
            "/usr/sbin/frida-server", "/usr/lib/substrate",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/usr/lib/libhooker.dylib", "/usr/lib/libcycript.dylib",
            "/usr/lib/libsubstitute.dylib", "/usr/lib/librocketbootstrap.dylib"
        ]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            found.append(path)
        }
        return found
        #endif
    }

    /// Compatibilidad: hay marcas de inyecciÃ³n en rutas/entorno.
    static var isInjected: Bool {
        !injectedIndicators().isEmpty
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
        // frida-server escucha, connect() tiene Ã©xito y devuelve 0.
        let result = withUnsafePointer(to: &address) { pointer -> Int32 in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                connect(descriptor, socketAddress, size)
            }
        }
        return result == 0
    }

    // MARK: - Integridad del binario (Mach-O __TEXT + load commands)

    /// Resultado cacheado del anÃ¡lisis del propio ejecutable.
    ///
    /// Se calcula UNA sola vez por proceso (el binario no cambia en caliente) y
    /// es 100% fail-open: cualquier fallo de lectura/parseo del Mach-O deja la
    /// parte de integridad en "sin seÃ±al" para no bloquear builds sin las
    /// claves del CI ni dispositivos con un Mach-O que no sepamos interpretar.
    struct BinaryInspection {
        /// SHA-256 de las secciones de cÃ³digo calculado en local. nil = fail-open.
        let localTextHash: String?
        /// Hash que el CI inyectÃ³ en `JarvisTextSHA256`. nil si falta/corrupto.
        let plistExpectedHash: String?
        /// Nombres (basename) de dylibs cargadas con pinta de herramienta.
        let suspiciousDylibs: [String]
        /// Segmentos de cÃ³digo (`__TEXT`, `__TEXT_EXEC`) del propio binario:
        /// (vmaddr, vmsize). Sirven para el check genÃ©rico de IMPs. VacÃ­o si el
        /// parseo falla â‡’ ese check queda fail-open.
        let mainCodeSegments: [(vmaddr: UInt64, vmsize: UInt64)]
    }

    private static let binaryInspection: BinaryInspection = inspectBinary()

    /// Integridad de las secciones de cÃ³digo. Fail-open: true si no hay ninguna
    /// fuente de hash disponible o el parseo no es concluyente.
    static var machoTextIntact: Bool {
        binaryTextSignal() == nil
    }

    /// true si alguna load command carga un dylib con nombre sospechoso.
    static var suspiciousLoadCommands: Bool {
        !binaryInspection.suspiciousDylibs.isEmpty
    }

    /// Constantes del formato Mach-O 64 little-endian.
    private enum MachOFormat {
        static let magic64: UInt32 = 0xFEED_FACF
        static let fatMagic: UInt32 = 0xCAFE_BABE
        static let fatMagic64: UInt32 = 0xCAFE_BABF
        static let lcSegment64: UInt32 = 0x19
        static let lcLoadDylib: UInt32 = 0x0C
        static let lcLoadWeakDylib: UInt32 = 0x8000_0018
        static let lcReexportDylib: UInt32 = 0x8000_001F
        static let lcLoadUpwardDylib: UInt32 = 0x8000_0023
        static let cpuTypeArm64: UInt32 = 0x0100_000C
        static let cpuTypeArm64_32: UInt32 = 0x0200_000C
        /// Los load commands reales ocupan pocos KB; tope defensivo 256 KB.
        static let maxLoadCommandBytes = 262_144
        /// Chunks de lectura para el hash de __text (nunca todo el binario).
        static let readChunkBytes = 262_144
        /// Tope de secciones que aceptamos recorrer por segmento.
        static let maxSectionsPerSegment = 64
    }

    private struct MachOSection {
        let segment: String
        let section: String
        let absoluteOffset: UInt64
        let size: UInt64
    }

    private struct LoadCommandScan {
        let sections: [MachOSection]
        let suspiciousDylibs: [String]
        let codeSegments: [(vmaddr: UInt64, vmsize: UInt64)]
    }

    /// Substrings de herramientas de volcado/hooking en load commands.
    private static let suspiciousDylibNeedles = [
        "frida", "substrate", "hooker", "substitute", "ellekit", "cycript",
        "inject", "tweak", "dumpdecrypted", "objection", "classdump",
        "sslkillswitch"
    ]

    /// Analiza el ejecutable una vez: load commands sospechosas + hash __text.
    private static func inspectBinary() -> BinaryInspection {
        let empty = BinaryInspection(
            localTextHash: nil,
            plistExpectedHash: nil,
            suspiciousDylibs: [],
            mainCodeSegments: []
        )
        guard let executable = Bundle.main.executableURL,
              let handle = try? FileHandle(forReadingFrom: executable) else {
            return empty
        }
        defer { _ = try? handle.close() }
        guard let slice = machoSlice(handle: handle),
              let scan = scanLoadCommands(handle: handle, slice: slice) else {
            return empty
        }

        // El hash solo se calcula en Release y fuera del simulador: en DEBUG el
        // binario cambia con cada compilaciÃ³n y el CI no inyecta las claves.
        #if DEBUG
        let hashEnabled = false
        #elseif targetEnvironment(simulator)
        let hashEnabled = false
        #else
        let hashEnabled = true
        #endif

        var localTextHash: String?
        var plistExpectedHash: String?
        if hashEnabled {
            plistExpectedHash = validPlistExpectedTextHash()
            localTextHash = computeLocalTextHash(
                handle: handle,
                slice: slice,
                sections: scan.sections
            )
        }
        return BinaryInspection(
            localTextHash: localTextHash,
            plistExpectedHash: plistExpectedHash,
            suspiciousDylibs: scan.suspiciousDylibs,
            mainCodeSegments: scan.codeSegments
        )
    }

    /// Localiza el slice arm64 del ejecutable (thin en dispositivo; fat = raro).
    private static func machoSlice(handle: FileHandle) -> (offset: UInt64, size: UInt64)? {
        guard let fileSize = try? handle.seekToEnd(), fileSize >= 32 else { return nil }
        guard let head = readBytes(handle: handle, offset: 0, count: 8) else { return nil }
        if u32le(head, 0) == MachOFormat.magic64 {
            return (0, fileSize)
        }
        let magicBE = u32be(head, 0)
        guard magicBE == MachOFormat.fatMagic || magicBE == MachOFormat.fatMagic64 else { return nil }
        let isFat64 = magicBE == MachOFormat.fatMagic64
        guard let countBytes = readBytes(handle: handle, offset: 4, count: 4),
              let archCount = u32be(countBytes, 0),
              archCount > 0, archCount <= 64 else {
            return nil
        }
        let entrySize = isFat64 ? 32 : 20
        let tableBytes = Int(archCount) * entrySize
        guard tableBytes <= 4096,
              let table = readBytes(handle: handle, offset: 8, count: tableBytes) else {
            return nil
        }
        for index in 0..<Int(archCount) {
            let base = index * entrySize
            guard let cpuType = u32be(table, base),
                  cpuType == MachOFormat.cpuTypeArm64 || cpuType == MachOFormat.cpuTypeArm64_32 else {
                continue
            }
            if isFat64 {
                guard let offset = u64be(table, base + 8),
                      let size = u64be(table, base + 16),
                      size >= 32, offset + size <= fileSize else {
                    return nil
                }
                return (offset, size)
            }
            guard let offset32 = u32be(table, base + 8),
                  let size32 = u32be(table, base + 12) else {
                return nil
            }
            let offset = UInt64(offset32)
            let size = UInt64(size32)
            guard size >= 32, offset + size <= fileSize else { return nil }
            return (offset, size)
        }
        return nil
    }

    /// Recorre las load commands del slice: secciones __text y dylibs cargadas.
    private static func scanLoadCommands(
        handle: FileHandle,
        slice: (offset: UInt64, size: UInt64)
    ) -> LoadCommandScan? {
        guard let header = readBytes(handle: handle, offset: slice.offset, count: 32),
              u32le(header, 0) == MachOFormat.magic64,
              let ncmds = u32le(header, 16),
              let sizeofcmds = u32le(header, 20),
              ncmds > 0, ncmds <= 4096,
              sizeofcmds >= 8, sizeofcmds <= 1_048_576 else {
            return nil
        }
        let commandBytes = min(Int(sizeofcmds), MachOFormat.maxLoadCommandBytes)
        guard let commands = readBytes(
            handle: handle,
            offset: slice.offset + 32,
            count: commandBytes
        ) else {
            return nil
        }

        var sections: [MachOSection] = []
        var suspicious: [String] = []
        var codeSegments: [(vmaddr: UInt64, vmsize: UInt64)] = []
        var cursor = 0
        var commandIndex = 0
        while cursor + 8 <= commands.count && commandIndex < Int(ncmds) {
            guard let cmd = u32le(commands, cursor),
                  let rawSize = u32le(commands, cursor + 4) else { break }
            let commandSize = Int(rawSize)
            guard commandSize >= 8, cursor + commandSize <= commands.count else { break }

            if cmd == MachOFormat.lcSegment64 && commandSize >= 72 {
                let segment = stringField(commands, cursor + 8, length: 16)
                // Segmentos de cÃ³digo de la imagen principal: su vmaddr/vmsize
                // + slide permiten comprobar si cada IMP cae dentro del cÃ³digo
                // legÃ­timo (check genÃ©rico de swizzling).
                if segment == "__TEXT" || segment == "__TEXT_EXEC" {
                    let vmaddr = u64le(commands, cursor + 24) ?? 0
                    let vmsize = u64le(commands, cursor + 32) ?? 0
                    if vmaddr > 0, vmsize > 0, codeSegments.count < 4 {
                        codeSegments.append((vmaddr: vmaddr, vmsize: vmsize))
                    }
                }
                let sectionCount = Int(u32le(commands, cursor + 64) ?? 0)
                var sectionCursor = cursor + 72
                var sectionIndex = 0
                while sectionIndex < min(sectionCount, MachOFormat.maxSectionsPerSegment),
                      sectionCursor + 80 <= cursor + commandSize {
                    let sectionName = stringField(commands, sectionCursor, length: 16)
                    let sectionSize = u64le(commands, sectionCursor + 40) ?? 0
                    let sectionOffset = UInt64(u32le(commands, sectionCursor + 48) ?? 0)
                    if sectionOffset > 0, sectionSize > 0,
                       sectionOffset + sectionSize <= slice.size {
                        sections.append(MachOSection(
                            segment: segment,
                            section: sectionName,
                            absoluteOffset: slice.offset + sectionOffset,
                            size: sectionSize
                        ))
                    }
                    sectionCursor += 80
                    sectionIndex += 1
                }
            } else if cmd == MachOFormat.lcLoadDylib || cmd == MachOFormat.lcLoadWeakDylib
                        || cmd == MachOFormat.lcReexportDylib
                        || cmd == MachOFormat.lcLoadUpwardDylib {
                if let rawNameOffset = u32le(commands, cursor + 8) {
                    let nameOffset = Int(rawNameOffset)
                    if nameOffset >= 8, nameOffset < commandSize {
                        var nameBytes: [UInt8] = []
                        var index = cursor + nameOffset
                        let end = min(cursor + commandSize, commands.count)
                        while index < end && commands[index] != 0 {
                            nameBytes.append(commands[index])
                            index += 1
                        }
                        if let name = String(bytes: nameBytes, encoding: .utf8),
                           !name.isEmpty {
                            let lowered = name.lowercased()
                            if suspiciousDylibNeedles.contains(where: { lowered.contains($0) }) {
                                let component = (name as NSString).lastPathComponent
                                suspicious.append(String(component.prefix(80)))
                            }
                        }
                    }
                }
            }
            cursor += commandSize
            commandIndex += 1
        }
        let unique = Array(Set(suspicious)).sorted()
        return LoadCommandScan(
            sections: sections,
            suspiciousDylibs: Array(unique.prefix(6)),
            codeSegments: codeSegments
        )
    }

    /// Hash esperado que el CI inyectÃ³ en `JarvisTextSHA256` (nil si falta o
    /// estÃ¡ corrupto). Es la fuente "local" del check, falsificable por quien
    /// re-firma la app: solo se usa cuando no hay manifest firmado disponible.
    private static func validPlistExpectedTextHash() -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "JarvisTextSHA256") as? String else {
            return nil
        }
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard clean.count == 64, clean.allSatisfy({ $0.isHexDigit }) else { return nil }
        return clean
    }

    /// SHA-256 local de las secciones de cÃ³digo, o nil si no se pudo calcular.
    ///
    /// Mismo algoritmo que `tools/macho_text_hash.py`: usa los pares de
    /// `JarvisTextSections` si existen y resuelven, y si no deriva las secciones
    /// con la regla del script (todas las `__text` de `__TEXT`/`__TEXT_EXEC` en
    /// el orden de los load commands). Si no hay secciones o falla una lectura
    /// devuelve nil (fail-open).
    private static func computeLocalTextHash(
        handle: FileHandle,
        slice: (offset: UInt64, size: UInt64),
        sections: [MachOSection]
    ) -> String? {
        var selected: [MachOSection] = []
        if let labeled = labeledTextSections(from: sections) {
            selected = labeled
        } else {
            selected = derivedTextSections(from: sections)
        }
        guard !selected.isEmpty else { return nil }
        var hasher = SHA256()
        for section in selected {
            var remaining = section.size
            var position = section.absoluteOffset
            while remaining > 0 {
                let chunk = Int(min(remaining, UInt64(MachOFormat.readChunkBytes)))
                guard let bytes = readBytes(handle: handle, offset: position, count: chunk) else {
                    return nil
                }
                hasher.update(data: Data(bytes))
                position += UInt64(chunk)
                remaining -= UInt64(chunk)
            }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Secciones que declara `JarvisTextSections`, en su orden. nil si la clave
    /// falta, estÃ¡ vacÃ­a o alguna de las secciones no aparece en el Mach-O.
    private static func labeledTextSections(from sections: [MachOSection]) -> [MachOSection]? {
        guard let labelsRaw = Bundle.main.object(forInfoDictionaryKey: "JarvisTextSections") as? String else {
            return nil
        }
        let labels = labelsRaw.split(separator: ";").map(String.init)
        guard !labels.isEmpty else { return nil }
        var resolved: [MachOSection] = []
        for label in labels {
            let parts = label.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2,
                  let match = sections.first(where: {
                      $0.segment == parts[0] && $0.section == parts[1]
                  }) else {
                return nil
            }
            resolved.append(match)
        }
        return resolved
    }

    /// Misma regla que el script del CI: `__text`/`text` dentro de `__TEXT` o
    /// `__TEXT_EXEC`, en el orden en que aparecen los load commands.
    private static func derivedTextSections(from sections: [MachOSection]) -> [MachOSection] {
        sections.filter { section in
            (section.section == "__text" || section.section == "text")
                && (section.segment == "__TEXT" || section.segment == "__TEXT_EXEC")
        }
    }

    /// Decide si hay seÃ±al `tamper.binary` y con quÃ© evidencia.
    ///
    /// Sin red en este punto: el manifest firmado lo cachea
    /// `SecurityManifestService` cuando `checkRemoteManifest()` ya lo descargÃ³ y
    /// validÃ³ (arranque o vuelta a primer plano). Prioridad de fuentes:
    /// 1. `text_sha256` FIRMADO por el servidor para esta build ("source=signed").
    ///    Anti-bypass: parchear el binario y reescribir las claves del Info.plist
    ///    ya no basta; el atacante tendrÃ­a que falsificar la firma Ed25519 del
    ///    servidor.
    /// 2. `JarvisTextSHA256` local del Info.plist ("source=local"): falsificable
    ///    al re-firmar, pero cubre el caso sin manifest.
    /// 3. Sin fuente disponible â‡’ fail-open (sin seÃ±al).
    private static func binaryTextSignal() -> [String]? {
        let inspection = binaryInspection
        guard let local = inspection.localTextHash else { return nil }
        if let signed = SecurityManifestService.signedTextSHA256() {
            guard local != signed else { return nil }
            return [
                "source=signed",
                "expected=" + String(signed.prefix(8)),
                "actual=" + String(local.prefix(8))
            ]
        }
        if let expected = inspection.plistExpectedHash {
            guard local != expected else { return nil }
            return [
                "source=local",
                "expected=" + String(expected.prefix(8)),
                "actual=" + String(local.prefix(8))
            ]
        }
        return nil
    }

    // MARK: - Utilidades Mach-O

    private static func readBytes(handle: FileHandle, offset: UInt64, count: Int) -> [UInt8]? {
        guard count > 0, count <= 16 * 1_048_576 else { return nil }
        do {
            try handle.seek(toOffset: offset)
            guard let data = try handle.read(upToCount: count), data.count == count else {
                return nil
            }
            return [UInt8](data)
        } catch {
            return nil
        }
    }

    private static func u32le(_ bytes: [UInt8], _ offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= bytes.count else { return nil }
        return UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    private static func u64le(_ bytes: [UInt8], _ offset: Int) -> UInt64? {
        guard let low = u32le(bytes, offset), let high = u32le(bytes, offset + 4) else {
            return nil
        }
        return UInt64(low) | (UInt64(high) << 32)
    }

    private static func u32be(_ bytes: [UInt8], _ offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= bytes.count else { return nil }
        return (UInt32(bytes[offset]) << 24)
            | (UInt32(bytes[offset + 1]) << 16)
            | (UInt32(bytes[offset + 2]) << 8)
            | UInt32(bytes[offset + 3])
    }

    private static func u64be(_ bytes: [UInt8], _ offset: Int) -> UInt64? {
        guard let high = u32be(bytes, offset), let low = u32be(bytes, offset + 4) else {
            return nil
        }
        return (UInt64(high) << 32) | UInt64(low)
    }

    private static func stringField(_ bytes: [UInt8], _ offset: Int, length: Int) -> String {
        guard offset >= 0, offset + length <= bytes.count else { return "" }
        var slice = bytes[offset..<(offset + length)]
        if let zero = slice.firstIndex(of: 0) {
            slice = slice[..<zero]
        }
        return String(bytes: slice, encoding: .utf8) ?? ""
    }

    // MARK: - Decoy flags (trampas de parcheo)

    /// Variables de entorno que un parche de "desactivar la seguridad" fija.
    private static let decoyEnvironmentKeys = [
        "JARVIS_BYPASS", "JARVIS_SECURITY_OFF", "JARVIS_NO_HARDSTOP",
        "DISABLE_SECURITY", "SECURITY_BYPASS"
    ]

    /// Claves de UserDefaults que la app legÃ­tima nunca escribe.
    private static let decoyDefaultsKeys = [
        "jarvis.bypass.security", "jarvis.disable.checks",
        "jarvis.security.off", "security.bypass"
    ]

    /// Evidencias de flags seÃ±uelo. Solo nombres de claves, sin valores.
    private static func decoyIndicators() -> [String] {
        var found: [String] = []
        for key in decoyEnvironmentKeys where getenv(key) != nil {
            found.append("env:" + key)
        }
        let defaults = UserDefaults.standard
        for key in decoyDefaultsKeys where defaults.object(forKey: key) != nil {
            found.append("defaults:" + key)
        }
        return found
    }

    // MARK: - Jailbreak

    /// Rutas y seÃ±ales habituales de jailbreak/rootless.
    ///
    /// No se usa la vieja sonda de escritura en `/private`: en iOS 17/18 el
    /// backend kernel de la app escapa del sandbox a propÃ³sito y esa escritura
    /// pasarÃ­a a tener Ã©xito, marcando como "jailbreak" un dispositivo limpio
    /// justo despuÃ©s de DESBLOQUEAR. Se detecta por rutas/entorno, que no
    /// cambian al ejecutar nuestra propia cadena.
    static var isJailbroken: Bool {
        !jailbreakIndicators().isEmpty
    }

    /// Rutas/marcadores de jailbreak encontrados. Son cadenas de nuestra propia
    /// allowlist (p. ej. "/var/jb"), no rutas del usuario.
    private static func jailbreakIndicators() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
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
        var found = paths.filter { FileManager.default.fileExists(atPath: $0) }
        if getenv("DYLD_INSERT_LIBRARIES") != nil {
            found.append("DYLD_INSERT_LIBRARIES")
        }
        return found
        #endif
    }

    // MARK: - Reloj

    private static let clockLock = NSLock()

    /// DetecciÃ³n de manipulaciÃ³n del reloj (para no extender una licencia
    /// caducada poniendo la hora atrÃ¡s).
    ///
    /// Se compara contra dos mÃ¡ximos persistidos: el reloj de pared visto y el
    /// `kern.boottime` de cada arranque. No se usa `systemUptime` porque no
    /// cuenta bien el sueÃ±o del dispositivo y darÃ­a falsos positivos tras
    /// reiniciar un iPhone que estuvo horas en reposo.
    static var clockTampered: Bool {
        clockLock.lock()
        defer { clockLock.unlock() }
        let now = Date().timeIntervalSince1970

        // 1) Retroceso del reloj en caliente contra el mÃ¡ximo ya visto.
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

    // MARK: - Integridad de la polÃ­tica (constantes crÃ­ticas duplicadas)

    /// Lista literal e independiente de las constantes crÃ­ticas. Un atacante
    /// que parchee RemoteConfig en el binario tiene que parchear tambiÃ©n esta
    /// lista, y aun asÃ­ el resto de comprobaciones siguen en pie.
    ///
    /// Si se rotan hosts/claves, actualizar AMBOS sitios en la misma entrega.
    private enum PolicyBaseline {
        static let studioHost = Obfuscated.string("ZXN0dWRpby5oeXBlcnNleHJlc2VsbGVycy5jb20=")
        static let panelHost = Obfuscated.string("aHlwZXJzZXhyZXNlbGxlcnMuY29t")
        static let licenseHost = Obfuscated.string("cng3bGljZW4uaHlwZXJzZXhhcHAud29ya2Vycy5kZXY=")
        static let signingKey = Obfuscated.string("SDNBbjl4ZDE0bVdzL3ptaEVaQzFFaExXMW5DVG9zM0hlUm13TDFNY0xJZz0=")
        static let manifestPath = Obfuscated.string("L2FwaS9hcHAvbWFuaWZlc3Q=")
        static let versionPath = Obfuscated.string("L2FwaS9hcHAvdmVyc2lvbg==")
    }

    static var policyIntact: Bool {
        policyMismatchFields().isEmpty
    }

    /// Nombres de los campos crÃ­ticos que no coinciden con la lista literal
    /// duplicada (nunca valores: solo el nombre del campo, p. ej. "signingKey").
    private static func policyMismatchFields() -> [String] {
        var mismatched: [String] = []
        guard let studioHost = RemoteConfig.studioBase.host?.lowercased(),
              let panelHost = RemoteConfig.panelBase.host?.lowercased(),
              let licenseHost = RemoteConfig.licenseBase.host?.lowercased() else {
            return ["hosts"]
        }
        if studioHost != PolicyBaseline.studioHost { mismatched.append("studioHost") }
        if panelHost != PolicyBaseline.panelHost { mismatched.append("panelHost") }
        if licenseHost != PolicyBaseline.licenseHost { mismatched.append("licenseHost") }
        if RemoteConfig.studioBase.scheme?.lowercased() != "https" { mismatched.append("studioScheme") }
        if RemoteConfig.panelBase.scheme?.lowercased() != "https" { mismatched.append("panelScheme") }
        if RemoteConfig.licenseBase.scheme?.lowercased() != "https" { mismatched.append("licenseScheme") }
        // La allowlist debe seguir siendo exactamente los tres hosts oficiales:
        // si alguien aÃ±ade uno, la app deja de hablar solo con el Estudio.
        let expectedHosts: Set<String> = [
            PolicyBaseline.studioHost, PolicyBaseline.panelHost, PolicyBaseline.licenseHost
        ]
        if RemoteConfig.allowedHosts != expectedHosts { mismatched.append("allowedHosts") }
        if RemoteConfig.packageSigningPublicKey != PolicyBaseline.signingKey {
            mismatched.append("signingKey")
        }
        if RemoteConfig.pinnedSPKI.isEmpty { mismatched.append("pinnedSPKI") }
        if RemoteConfig.securityManifestPath != PolicyBaseline.manifestPath {
            mismatched.append("manifestPath")
        }
        if RemoteConfig.appVersionPath != PolicyBaseline.versionPath {
            mismatched.append("versionPath")
        }
        return mismatched
    }

    // MARK: - Anti-depuraciÃ³n activa

    /// `PT_DENY_ATTACH` de `<sys/ptrace.h>` (Swift no siempre importa la macro,
    /// asÃ­ que se define a mano).
    private static let ptraceDenyAttach: Int32 = 31

    /// Pide al kernel que mate el proceso si un depurador intenta engancharse
    /// con ptrace. Es una capa MÃS, no una garantÃ­a: depuradores con kernel
    /// parcheado o hardware dedicado pueden eludirla. Se llama lo antes posible
    /// (init de la app, antes de crear la UI). Solo Release y fuera del
    /// simulador; el resultado se ignora (best-effort).
    static func installAntiDebugger() {
        #if DEBUG
        return
        #else
        guard !isSimulator else { return }
        _ = jarvis_ptrace(ptraceDenyAttach, 0, nil, 0)
        #endif
    }

    // MARK: - Swizzling: IMPs fuera del cÃ³digo de la imagen principal

    /// Evidencias de mÃ©todos cuyo IMP vive fuera de `__TEXT`/`__TEXT_EXEC` de
    /// la app (hook/swizzling genÃ©rico, sin allowlist de nombres). Una pasada
    /// por proceso. Fail-open: si no se puede parsear el Mach-O o enumerar
    /// clases â‡’ vacÃ­o y no hay seÃ±al.
    // DESACTIVADO en 0.3.11: el escaneo de clases ObjC retenía clases Swift
    // internas del sistema y provocaba SIGTRAP (EXC_BREAKPOINT) al arrancar en iOS 26.5.
    // Se mantiene la detección por dylibs/imágenes/load commands; no reactivar sin
    // reimplementar el escaneo en C/ObjC sin retener metadatos de clases ajenas.
    private static let swizzleEvidence: [String] = []

    private static let maxClassesToScan = 4_000
    private static let maxMethodsPerClass = 512
    private static let maxTotalMethodsToScan = 50_000
    private static let maxSwizzleEvidence = 6

    /// Compara la direcciÃ³n de cada IMP visible de clases ObjC DEFINIDAS en la
    /// imagen principal contra los segmentos de cÃ³digo de la propia app.
    /// Solo marca si `dladdr` atribuye el IMP a algo que no es ni la app ni el
    /// sistema: dylib inyectada (`/var/jb/...`, Frameworks ajenos) o memoria
    /// anÃ³nima (trampolÃ­n sin imagen).
    private static func detectSwizzledMethods() -> [String] {
        #if DEBUG
        return []
        #else
        guard !isSimulator else { return [] }
        let segments = binaryInspection.mainCodeSegments
        guard !segments.isEmpty else { return [] }
        guard let mainImageName = _dyld_get_image_name(0) else { return [] }
        let mainImagePath = String(cString: mainImageName)
        var count: UInt32 = 0
        guard let classes = objc_copyClassList(&count), count > 0 else { return [] }
        defer { free(UnsafeMutableRawPointer(classes)) }

        var evidence: [String] = []
        var images: [String] = []
        var methodsScanned = 0
        let classLimit = min(Int(count), maxClassesToScan)
        var classIndex = 0
        scanLoop: while classIndex < classLimit {
            let cls: AnyClass = classes[classIndex]
            classIndex += 1
            // Solo clases definidas en la imagen principal (las dinÃ¡micas tipo
            // NSKVONotifying_* no tienen imagen y se omiten).
            guard let imageName = class_getImageName(cls) else { continue }
            guard normalizedImagePath(String(cString: imageName))
                == normalizedImagePath(mainImagePath) else { continue }
            methodsScanned += scanSwizzledMethods(
                of: cls,
                isMetaClass: false,
                mainImagePath: mainImagePath,
                segments: segments,
                evidence: &evidence,
                images: &images
            )
            if evidence.count >= maxSwizzleEvidence { break scanLoop }
            if methodsScanned >= maxTotalMethodsToScan { break scanLoop }
            // MÃ©todos de clase (metaclass).
            if let metaClass = object_getClass(cls) {
                methodsScanned += scanSwizzledMethods(
                    of: metaClass,
                    isMetaClass: true,
                    mainImagePath: mainImagePath,
                    segments: segments,
                    evidence: &evidence,
                    images: &images
                )
                if evidence.count >= maxSwizzleEvidence { break scanLoop }
                if methodsScanned >= maxTotalMethodsToScan { break scanLoop }
            }
        }
        for image in images where evidence.count < maxSwizzleEvidence {
            evidence.append("img=" + image)
        }
        return Array(evidence.prefix(maxSwizzleEvidence))
        #endif
    }

    /// Inspecciona los mÃ©todos de una clase/metaclase. Devuelve cuÃ¡ntos mÃ©todos
    /// ha mirado (para el tope global de trabajo).
    private static func scanSwizzledMethods(
        of target: AnyClass,
        isMetaClass: Bool,
        mainImagePath: String,
        segments: [(vmaddr: UInt64, vmsize: UInt64)],
        evidence: inout [String],
        images: inout [String]
    ) -> Int {
        guard evidence.count < maxSwizzleEvidence else { return 0 }
        var methodCount: UInt32 = 0
        guard let methods = class_copyMethodList(target, &methodCount) else {
            return 0
        }
        defer { free(UnsafeMutableRawPointer(methods)) }
        guard methodCount > 0 else { return 0 }
        let limit = min(Int(methodCount), maxMethodsPerClass)
        var scanned = 0
        for index in 0..<limit {
            scanned += 1
            let method = methods[index]
            let implementation = method_getImplementation(method)
            let rawPointer = unsafeBitCast(implementation, to: UnsafeMutableRawPointer.self)
            let address = canonicalCodeAddress(UInt(bitPattern: UnsafeRawPointer(rawPointer)))
            guard address != 0 else { continue }
            if isInMainCodeSegment(address, mainImagePath: mainImagePath, segments: segments) {
                continue
            }
            guard let image = suspiciousIMPImage(address, mainImagePath: mainImagePath) else {
                continue
            }
            let className = NSStringFromClass(target)
            let selector = NSStringFromSelector(method_getName(method))
            let prefix = isMetaClass ? "+" : "-"
            evidence.append("\(className)\(prefix)\(selector)")
            let component = (image as NSString).lastPathComponent
            if !component.isEmpty {
                images.append(String(component.prefix(40)))
            }
            if evidence.count >= maxSwizzleEvidence { break }
        }
        return scanned
    }

    /// true si la direcciÃ³n cae dentro de un segmento de cÃ³digo de la app
    /// (aplicando el slide de dyld de la imagen principal).
    private static func isInMainCodeSegment(
        _ address: UInt,
        mainImagePath: String,
        segments: [(vmaddr: UInt64, vmsize: UInt64)]
    ) -> Bool {
        _ = mainImagePath
        let slide = UInt(bitPattern: _dyld_get_image_vmaddr_slide(0))
        for segment in segments {
            let start = UInt(segment.vmaddr) &+ slide
            let end = start &+ UInt(segment.vmsize)
            if address >= start, address < end { return true }
        }
        return false
    }

    /// Clasifica un IMP que no cae en el cÃ³digo de la app: nil = legÃ­timo
    /// (imagen del sistema o de la propia app); String = imagen sospechosa, o
    /// "anon" si `dladdr` no la atribuye a ninguna imagen (trampolÃ­n/hook).
    private static func suspiciousIMPImage(_ address: UInt, mainImagePath: String) -> String? {
        var info = Dl_info()
        let found = dladdr(UnsafeRawPointer(bitPattern: address), &info)
        guard found != 0, let rawName = info.dli_fname else {
            return "anon"
        }
        let path = String(cString: rawName)
        if normalizedImagePath(path) == normalizedImagePath(mainImagePath) { return nil }
        // ImÃ¡genes del sistema (incluye cachÃ© dyld y cryptex de WebKit).
        if path.hasPrefix("/System/") || path.hasPrefix("/usr/lib/")
            || path.contains("/System/Library/") || path.contains("/usr/lib/")
            || path.contains("/private/preboot/") {
            return nil
        }
        return path
    }

    /// Normaliza `/private/var/...` â†” `/var/...` (dyld y el runtime pueden
    /// devolver la misma imagen con o sin el prefijo `/private`).
    private static func normalizedImagePath(_ path: String) -> String {
        if path.hasPrefix("/private/") {
            return String(path.dropFirst("/private".count))
        }
        return path
    }

    /// En iOS el espacio de usuario es de 47 bits; en arm64e los punteros
    /// pueden venir firmados (PAC), asÃ­ que se enmascaran antes de comparar.
    private static func canonicalCodeAddress(_ address: UInt) -> UInt {
        address & 0x0000_7FFF_FFFF_FFFF
    }

    // MARK: - Kill-switch remoto

    private static let killSwitchLock = NSLock()
    private static var lastKillSwitchProbe: Date = .distantPast
    private static let killSwitchProbeInterval: TimeInterval = 300

    /// Pregunta al Estudio si el bloqueo total (panic) estÃ¡ activo.
    ///
    /// No se inventan endpoints: se usa la ruta de opciones de AIM que ya
    /// existe; con el bloqueo activo el servidor responde 503
    /// `{ "error": "panic", "panic": { "active": true } }` (server.py), mientras
    /// que sin sesiÃ³n responde 401 y sin bloqueo cualquier otra respuesta.
    /// Cualquier fallo de red se trata como "sin bloqueo": la app nunca se
    /// bloquea por no poder preguntar.
    /// - Parameter force: salta el throttle de 5 min (lo usa el heartbeat de
    ///   240 s de AppState); el resto de llamadas lo respetan.
    static func probeRemoteKillSwitch(force: Bool = false) async -> String? {
        #if DEBUG
        _ = force
        return nil
        #else
        guard !isSimulator else { return nil }
        killSwitchLock.lock()
        let now = Date()
        if !force, now.timeIntervalSince(lastKillSwitchProbe) < killSwitchProbeInterval {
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
