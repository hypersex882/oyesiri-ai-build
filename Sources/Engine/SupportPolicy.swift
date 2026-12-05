import Darwin
import Foundation

/// Política de compatibilidad y estado del acceso al sandbox.
///
/// Matriz EXACTA de 3106 3.2.8 (ver `COMPATIBILIDAD.md` del informe): una sola
/// fuente de verdad para versión→backend y para los textos de la UI. El gate es
/// fail-closed: cualquier combinación no enumerada explícitamente queda
/// `unsupported`.
///
/// Diferencias deliberadas con el motor antiguo de JARVIS:
/// - `badQuery` solo cubre 26.0–26.6.1 (antes aceptaba 26.6.2+).
/// - `worseQuery` cubre 26.6.2–26.7.2 y 27.0–27.2 / 27.3 build `24C5037i`
///   (en 26.6.2 se usa el backend B porque bad_query ya está parcheado).
/// - La cadena kernel (iOS 17/18) solo cuenta si la build la incluye
///   (`KernelSupport.isKernelBackend`). Desde la 0.10.25 la build única la
///   incluye (`project.yml` compila `Engine/Kernel/**` con `KERNEL_BUILD=1`),
///   así que iOS 17/18 queda soportado en la misma IPA que iOS 26/27. Una build
///   sin `KERNEL_BUILD` los marca `unsupported` con motivo "build sin motor kernel".
///
/// GPLv3: matriz derivada de 3106 (ThreeOneOSSix), ver THIRD-PARTY-NOTICES.md.
enum SupportPolicy {
    // MARK: - Rangos verificados (texto para la UI)

    static let verifiedIOS17Range = "17.0–17.7.x"
    static let verifiedIOS18Range = "18.0–18.7.1"
    /// Release de iOS 18 que cerró la ventana de la cadena kernel.
    static let ios18KernelPatchedAt = "18.7.2"
    static let verifiedIOS26BadQueryRange = "26.0–26.6.1"
    /// El proyecto upstream de worse_query cubre 26.0–26.7.2; Erosion lo
    /// verifica también en 26.6.2 (funcionalidad limitada). JARVIS habilita
    /// esa build con el backend B porque bad_query fue parcheado en 26.6.2.
    static let verifiedIOS26WorseQueryRange = "26.6.2–26.7.2"
    /// Todo 27.0–27.2 se acepta sin mirar el patch: la etiqueta no debe
    /// reclamar una frontera de patch que el código no aplica.
    static let verifiedIOS27Range = "27.0–27.2"
    /// 27.3 es la única línea 27.x gateada por build.
    static let verifiedIOS27BuildGatedRange = "27.3 beta 1"

    /// Builds de 27.3 verificadas en hardware. Un build desconocido se rechaza
    /// (fail-closed): Apple parcheó la técnica en 27.3 beta 2.
    static let verifiedIOS27Builds: [String] = [
        "24C5037i"
    ]

    // MARK: - Versión, build y hardware

    static var iosVersion: OperatingSystemVersion {
        ProcessInfo.processInfo.operatingSystemVersion
    }

    static var iosBuild: String {
        var size = 0
        sysctlbyname("kern.osversion", nil, &size, nil, 0)
        guard size > 0 else { return "" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("kern.osversion", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }

    static var appGroupAvailable: Bool {
        guard let group = worse_query_app_group() else { return false }
        return FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: group
        ) != nil
    }

    /// A10 Fusion (iPhone 7 / iPad 6/7): la cadena kernel cuelga en iOS 17.
    static var isA10Family: Bool {
        var family: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.cpufamily", &family, &size, nil, 0) == 0 else { return false }
        return family == 0x67CEEE93
    }

    /// La build pública NO incluye `Engine/Kernel/**` (`project.yml`) y
    /// `KernelSupport.isKernelBackend` es `false`: sin cadena no se puede
    /// declarar soportado iOS 17/18.
    static var kernelAvailableInBuild: Bool {
        KernelSupport.isKernelBackend
    }

    // MARK: - Verificadores puros (una sola fuente de verdad)

    /// iOS 17.0–17.7.x (cualquier patch) y 18.0–18.7.1, con kernel.
    /// A10 + iOS 17 vetado por chip (la cadena cuelga y reinicia).
    static func supportsKernel(
        major: Int,
        minor: Int,
        patch: Int,
        isA10: Bool = false
    ) -> Bool {
        guard minor >= 0, patch >= 0 else { return false }
        if isA10 && major == 17 { return false }
        if major == 17 { return minor <= 7 }
        if major == 18 { return minor < 7 || (minor == 7 && patch <= 1) }
        return false
    }

    /// bad_query: iOS 26.0–26.6.1, exclusivo de esa franja.
    static func supportsBadQuery(major: Int, minor: Int, patch: Int) -> Bool {
        guard major == 26, minor >= 0, patch >= 0 else { return false }
        return minor < 6 || (minor == 6 && patch <= 1)
    }

    /// worse_query: 26.6.2–26.7.2; 27.0–27.2 sin mirar patch; 27.3.0 solo con
    /// build verificada. `build` por defecto vacío = fail-closed.
    static func supportsWorseQuery(
        major: Int,
        minor: Int,
        patch: Int,
        build: String = ""
    ) -> Bool {
        guard minor >= 0, patch >= 0 else { return false }
        if major == 26 {
            // 26.6.2 es la primera build donde bad_query ya no sirve; el
            // upstream de worse_query cubre 26.0–26.7.2 y Erosion verifica
            // 26.6.2. No se habilita 26.6.0/26.6.1 para no cambiar un backend
            // que ya funciona en esas builds.
            if minor == 6 { return patch >= 2 }
            return minor == 7 && patch <= 2
        }
        if major == 27 {
            if minor <= 2 { return true }
            if minor == 3 {
                return patch == 0 && verifiedIOS27Builds.contains(build)
            }
        }
        return false
    }

    /// 18.7.2+ parcheó las CVE del chain: no soportado de forma permanente.
    static func isIOS18KernelPatched(major: Int, minor: Int, patch: Int) -> Bool {
        guard major == 18 else { return false }
        if minor > 7 { return true }
        return minor == 7 && patch >= 2
    }

    /// Agregado puro: kernel (solo si la build lo incluye) → worse_query
    /// (exige App Group) → bad_query → nada. Fail-closed.
    static func isSupported(
        major: Int,
        minor: Int,
        patch: Int,
        build: String,
        isA10: Bool = false,
        appGroupAvailable: Bool
    ) -> Bool {
        if kernelAvailableInBuild,
           supportsKernel(major: major, minor: minor, patch: patch, isA10: isA10) {
            return true
        }
        if supportsWorseQuery(major: major, minor: minor, patch: patch, build: build),
           appGroupAvailable {
            return true
        }
        if supportsBadQuery(major: major, minor: minor, patch: patch) {
            return true
        }
        return false
    }

    // MARK: - Gate en runtime

    /// Backend que corresponde a esta versión, build y firma. Orden de 3106:
    /// kernel → worse_query → bad_query → unsupported.
    static var backendKind: SandboxBackend {
        let version = iosVersion
        let build = iosBuild
        let major = version.majorVersion
        let minor = version.minorVersion
        let patch = version.patchVersion
        if kernelAvailableInBuild,
           supportsKernel(major: major, minor: minor, patch: patch, isA10: isA10Family) {
            return .kernel
        }
        if supportsWorseQuery(major: major, minor: minor, patch: patch, build: build),
           appGroupAvailable {
            return .worseQuery
        }
        if supportsBadQuery(major: major, minor: minor, patch: patch) {
            // En algunas builds 26.0–26.6.1 Apple ya parcheó bad_query aunque
            // la matriz lo liste como soportado. Si la sonda directa falla y
            // hay App Group en la firma, se usa worse_query (motor B), que
            // upstream cubre 26.0–26.7.2.
            if badQueryWorks {
                return .badQuery
            }
            if appGroupAvailable {
                return .worseQuery
            }
            return .badQuery
        }
        return .unsupported
    }

    /// Resultado cacheado de la sonda directa de bad_query. Se calcula una sola
    /// vez porque consulta al containermanager.
    private static let badQueryWorks: Bool = ExploitSupport.probeBadQueryDirect()

    /// Descripción corta del estado del backend para la UI.
    static var backendDescription: String {
        let version = iosVersion
        let base = "\(version.majorVersion).\(version.minorVersion)"
        switch backendKind {
        case .kernel:
            return "iOS \(base) · motor clásico (pulsa Desbloquear)"
        case .badQuery:
            return "iOS \(base) · motor A"
        case .worseQuery:
            return "iOS \(base) · motor B"
        case .unsupported:
            return unsupportedDescription(version: version, build: iosBuild)
        }
    }

    private static func unsupportedDescription(
        version: OperatingSystemVersion,
        build: String
    ) -> String {
        let base = "\(version.majorVersion).\(version.minorVersion)"
        let major = version.majorVersion
        let minor = version.minorVersion
        let patch = version.patchVersion
        if isA10Family && major == 17 {
            return "iOS \(base) · A10 vetado para kernel"
        }
        if isIOS18KernelPatched(major: major, minor: minor, patch: patch) {
            return "iOS \(base) · kernel parcheado (un parche de Apple)"
        }
        if major == 17 || major == 18 {
            let inVersionRange = supportsKernel(major: major, minor: minor, patch: patch)
            if inVersionRange && !kernelAvailableInBuild {
                return "iOS \(base) · build sin motor kernel"
            }
            return "iOS \(base) fuera de rango verificado"
        }
        if major == 27 && minor == 3 {
            if patch == 0 && verifiedIOS27Builds.contains(build) && !appGroupAvailable {
                return "iOS \(base) \(build) · sin App Group en la firma"
            }
            return "iOS \(base) \(build) · motor B cerrado por Apple"
        }
        if major == 26 {
            if minor == 7 { return "iOS \(base) sin App Group en la firma" }
            if minor == 6 {
                return "iOS \(base) · 26.6.2+ necesita App Group en la firma"
            }
            return "iOS \(base) fuera de rango verificado"
        }
        if major == 27 {
            if minor <= 2 { return "iOS \(base) sin App Group en la firma" }
            return "iOS \(base) fuera de rango verificado"
        }
        return "iOS \(base) no soportado"
    }

    /// `nil` cuando el dispositivo está soportado; motivo concreto si no.
    static var rejectionReason: String? {
        guard !isSupported else { return nil }
        let version = iosVersion
        let major = version.majorVersion
        let minor = version.minorVersion
        let patch = version.patchVersion
        let build = iosBuild

        if isA10Family && major == 17 {
            return "A10 + iOS 17 está vetado: el motor clásico cuelga y reinicia el dispositivo. No actualices ni fuerces el modo kernel en este iPhone."
        }
        if isIOS18KernelPatched(major: major, minor: minor, patch: patch) {
            return "iOS 18.7.2+ ya no es susceptible: Apple parcheó las vulnerabilidades del motor kernel y ningún build futuro podrá usar esa cadena."
        }
        if major == 27 && minor == 3 {
            let builds = verifiedIOS27Builds.joined(separator: ", ")
            let current = build.isEmpty ? "desconocido" : build
            if patch == 0 && verifiedIOS27Builds.contains(build) && !appGroupAvailable {
                return "iOS 27.3 build \(current) necesita el App Group en la firma; esta instalación no lo tiene."
            }
            return "iOS 27.3 ya no permite el motor B salvo en los builds verificados (\(builds)) con App Group. Este build es \(current)."
        }
        if major == 17 || major == 18 {
            let inVersionRange = supportsKernel(major: major, minor: minor, patch: patch)
            if inVersionRange && !kernelAvailableInBuild {
                return "iOS \(major).\(minor).\(patch): esta build no incluye el motor kernel (iOS 17/18 requieren la build privada). En iOS 26+ la app funciona sin kernel."
            }
            return "iOS \(major).\(minor).\(patch) está fuera del rango verificado del motor clásico (17.0–17.7.x y 18.0–18.7.1)."
        }
        if major == 26 {
            if minor == 7 {
                return "iOS 26.7–26.7.2 necesita el App Group en la firma; esta instalación no lo tiene. Firma con un perfil que incluya App Group."
            }
            if minor == 6 && patch > 1 {
                return "iOS 26.6.2 usa el backend B (worse_query): bad_query ya está parcheado en esta build. Necesita el App Group en la firma; esta instalación no lo tiene. Firma con un perfil que incluya App Group."
            }
            if minor > 7 {
                return "iOS 26.7.3+ ya no permite el motor B (Apple parcheó la técnica)."
            }
            return "iOS \(major).\(minor).\(patch) está fuera del rango verificado (26.0–26.6.1, 26.6.2–26.7.2 y 27.0–27.2)."
        }
        if major == 27 {
            if minor <= 2 {
                return "iOS 27.0–27.2 necesita el App Group en la firma; esta instalación no lo tiene. Firma con un perfil que incluya App Group."
            }
            let patchText = patch == 0 ? "" : ".\(patch)"
            return "iOS \(major).\(minor)\(patchText) está fuera del rango verificado del motor B."
        }
        if major >= 28 {
            return "iOS \(major) no está soportado por el motor."
        }
        return "iOS \(major).\(minor).\(patch) no está soportado por el motor."
    }

    static var isSupported: Bool {
        Self.isSupported(
            major: iosVersion.majorVersion,
            minor: iosVersion.minorVersion,
            patch: iosVersion.patchVersion,
            build: iosBuild,
            isA10: isA10Family,
            appGroupAvailable: appGroupAvailable
        )
    }

    // MARK: - Sonda con caché

    private static var probeCacheResult: Bool = false
    private static var probeCacheDate: Date = .distantPast
    private static let probeCacheTTL: TimeInterval = 30

    /// Sonda de acceso real con caché de 30 s (se usa como puerta de LISTO/ACTIVO).
    static func probeCached(force: Bool = false) -> Bool {
        if !force, Date().timeIntervalSince(probeCacheDate) < probeCacheTTL {
            return probeCacheResult
        }
        let result = isSupported && ExploitSupport.probe()
        probeCacheResult = result
        probeCacheDate = Date()
        return result
    }

    /// Invalida la sonda y la caché C de worse_query (mapa path↔identifier y
    /// tokens): si no, tras reparar se seguiría sirviendo estado obsoleto.
    static func invalidateProbe() {
        probeCacheDate = .distantPast
        probeCacheResult = false
        ExploitSupport.invalidateWorseQueryCaches()
    }

    // MARK: - Reparación de la caché de acceso (worse_query)

    private static var lastRepairDate: Date = .distantPast
    private static let repairThrottle: TimeInterval = 60

    /// Un grant que devuelve -5 significa swap de `Library/Caches` a medias.
    static func isAccessCacheCorrupted(_ handle: Int64) -> Bool {
        handle == -5
    }

    /// Repara el swap de Caches (con throttle de 60 s), invalida la sonda y la
    /// caché C. Devuelve `true` si se reparó (el llamador debe reintentar).
    @discardableResult
    static func repairAccessCacheIfNeeded() -> Bool {
        guard backendKind == .worseQuery else { return false }
        if Date().timeIntervalSince(lastRepairDate) < repairThrottle { return false }
        lastRepairDate = Date()
        invalidateProbe()
        ContainerResolver.invalidate(bundleID: nil)
        let repaired = worse_query_reset_access_cache()
        if repaired {
            ExploitSupport.invalidateWorseQueryCaches()
            ExploitSupport.prepare()
        }
        return repaired
    }

    /// Botón «Reiniciar caché de acceso»: sin throttle, pensado para el usuario.
    @discardableResult
    static func resetAccessCache() -> Bool {
        lastRepairDate = Date()
        invalidateProbe()
        ContainerResolver.invalidate(bundleID: nil)
        guard backendKind == .worseQuery else {
            return ExploitSupport.probe()
        }
        let repaired = worse_query_reset_access_cache()
        ExploitSupport.invalidateWorseQueryCaches()
        ExploitSupport.prepare()
        return repaired
    }

    /// Matriz de versiones verificadas para mostrar en Ajustes/Dispositivo.
    /// Los `supported` se derivan de los mismos predicados del gate.
    static var verifiedRanges: [(label: String, supported: Bool)] {
        [
            (
                "iOS 17 · \(verifiedIOS17Range) · kernel",
                kernelAvailableInBuild && supportsKernel(major: 17, minor: 7, patch: 9)
            ),
            (
                "iOS 18 · \(verifiedIOS18Range) · kernel",
                kernelAvailableInBuild && supportsKernel(major: 18, minor: 7, patch: 1)
            ),
            (
                "iOS \(ios18KernelPatchedAt)+ · kernel parcheado (un parche de Apple)",
                !supportsKernel(major: 18, minor: 7, patch: 2)
            ),
            (
                "iOS 26 · \(verifiedIOS26BadQueryRange) · motor A",
                supportsBadQuery(major: 26, minor: 6, patch: 1)
            ),
            (
                "iOS \(verifiedIOS26WorseQueryRange) · motor B + App Group",
                supportsWorseQuery(major: 26, minor: 7, patch: 2)
            ),
            (
                "iOS \(verifiedIOS27Range) · motor B + App Group",
                supportsWorseQuery(major: 27, minor: 2, patch: 9)
            ),
            (
                "iOS \(verifiedIOS27BuildGatedRange) (\(verifiedIOS27Builds.joined(separator: ", ")))",
                supportsWorseQuery(
                    major: 27,
                    minor: 3,
                    patch: 0,
                    build: verifiedIOS27Builds.first ?? ""
                )
            ),
            (
                "iOS 27.3 beta 2+ / 27.4+ · sin acceso",
                !supportsWorseQuery(major: 27, minor: 3, patch: 0, build: "24C5049d")
            )
        ]
    }

    /// En el backend kernel el acceso se obtiene ejecutando la cadena a mano
    /// una vez por lanzamiento (10–30 s, el dispositivo puede congelarse).
    static var requiresExplicitUnlock: Bool {
        backendKind == .kernel
    }
}
