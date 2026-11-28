import Darwin
import Foundation

/// Política de compatibilidad y estado del acceso al sandbox (3106 3.2.8).
///
/// Complementa a `ExploitSupport` con lo que la capa C no puede decidir:
/// rangos de iOS verificados, gate por build de 27.3, sonda con caché de 30 s
/// y reparación del swap de `Library/Caches` de worse_query.
enum SupportPolicy {
    // MARK: - Versión y build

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

    /// Backend que corresponde a esta versión de iOS y a esta firma.
    static var backendKind: SandboxBackend {
        let version = iosVersion
        let build = iosBuild
        let group = appGroupAvailable
        switch version.majorVersion {
        case 17:
            // iOS 17.0–17.7.x: cadena kernel (GPL). A10 + iOS 17 vetado.
            if isA10Family { return .unsupported }
            return version.minorVersion <= 7 ? .kernel : .unsupported
        case 18:
            // 18.0–18.7.1: cadena kernel. 18.7.2+ parchea las CVE del chain.
            if version.minorVersion < 7 { return .kernel }
            if version.minorVersion == 7 && version.patchVersion <= 1 { return .kernel }
            return .unsupported
        case 26:
            if version.minorVersion <= 6 { return .badQuery }
            if version.minorVersion == 7 {
                if version.patchVersion <= 2 {
                    return group ? .worseQuery : .unsupported
                }
                return .unsupported
            }
            return group ? .worseQuery : .unsupported
        case 27:
            if version.minorVersion <= 2 {
                return group ? .worseQuery : .unsupported
            }
            if version.minorVersion == 3 && version.patchVersion == 0 && build == "24C5037i" {
                return group ? .worseQuery : .unsupported
            }
            return .unsupported
        default:
            return .unsupported
        }
    }

    /// Descripción corta del estado del backend para la UI.
    static var backendDescription: String {
        let version = iosVersion
        let base = "\(version.majorVersion).\(version.minorVersion)"
        switch backendKind {
        case .kernel:
            return "iOS \(base) · kernel (pulsa Desbloquear)"
        case .badQuery:
            return "iOS \(base) · bad_query"
        case .worseQuery:
            return "iOS \(base) · worse_query"
        case .unsupported:
            if isA10Family && version.majorVersion == 17 {
                return "iOS \(base) · A10 vetado para kernel"
            }
            if version.majorVersion == 18 && (version.minorVersion > 7 || (version.minorVersion == 7 && version.patchVersion >= 2)) {
                return "iOS \(base) · kernel parcheado (CVE-2025-43520)"
            }
            if version.majorVersion >= 28 {
                return "iOS \(base) no soportado"
            }
            if version.majorVersion == 26 || version.majorVersion == 27 {
                if version.majorVersion == 27 && version.minorVersion >= 3 {
                    return "iOS \(base) \(iosBuild) · worse_query cerrado por Apple"
                }
                return "iOS \(base) sin App Group en la firma"
            }
            if version.majorVersion == 17 || version.majorVersion == 18 {
                return "iOS \(base) fuera de rango verificado"
            }
            return "iOS \(base) no soportado"
        }
    }

    /// `nil` cuando el dispositivo está soportado; motivo concreto si no.
    static var rejectionReason: String? {
        let version = iosVersion
        switch backendKind {
        case .kernel, .badQuery, .worseQuery:
            return nil
        case .unsupported:
            if isA10Family && version.majorVersion == 17 {
                return "A10 + iOS 17 está vetado: la cadena kernel cuelga y reinicia el dispositivo. No actualices ni fuerces el modo kernel en este iPhone."
            }
            if version.majorVersion == 18 && (version.minorVersion > 7 || (version.minorVersion == 7 && version.patchVersion >= 2)) {
                return "iOS 18.7.2+ ya no es susceptible: Apple parcheó CVE-2025-43510/CVE-2025-43520 y ningún build futuro podrá usar la cadena kernel."
            }
            if version.majorVersion == 27 && version.minorVersion >= 3 {
                return "iOS \(version.majorVersion).\(version.minorVersion) (\(iosBuild)) ya no es susceptible a worse_query. Hace falta un build verificado (27.3 beta 1 · 24C5037i)."
            }
            if version.majorVersion == 26 && version.minorVersion >= 7 {
                return "iOS \(version.majorVersion).\(version.minorVersion) no está verificado o no tiene App Group en la firma."
            }
            if version.majorVersion == 17 || version.majorVersion == 18 {
                return "iOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion) está fuera del rango verificado del kernel (17.0–17.7.x y 18.0–18.7.1)."
            }
            if version.majorVersion >= 28 {
                return "iOS \(version.majorVersion) no está soportado por el motor."
            }
            return "Sin App Group en la firma: worse_query no puede activarse."
        }
    }

    static var isSupported: Bool {
        rejectionReason == nil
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

    static func invalidateProbe() {
        probeCacheDate = .distantPast
        probeCacheResult = false
    }

    // MARK: - Reparación de la caché de acceso (worse_query)

    private static var lastRepairDate: Date = .distantPast
    private static let repairThrottle: TimeInterval = 60

    /// Un grant que devuelve -5 significa swap de `Library/Caches` a medias.
    static func isAccessCacheCorrupted(_ handle: Int64) -> Bool {
        handle == -5
    }

    /// Repara el swap de Caches (con throttle de 60 s) e invalida la sonda.
    @discardableResult
    static func repairAccessCacheIfNeeded() -> Bool {
        guard backendKind == .worseQuery else { return false }
        if Date().timeIntervalSince(lastRepairDate) < repairThrottle { return false }
        lastRepairDate = Date()
        invalidateProbe()
        ContainerResolver.invalidate(bundleID: nil)
        let repaired = worse_query_reset_access_cache()
        if repaired { ExploitSupport.prepare() }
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
        ExploitSupport.prepare()
        return repaired
    }

    /// Matriz de versiones verificadas para mostrar en Ajustes/Dispositivo.
    static var verifiedRanges: [(label: String, supported: Bool)] {
        [
            ("iOS 17 · 17.0–17.7.x · kernel", true),
            ("iOS 18 · 18.0–18.7.1 · kernel", true),
            ("iOS 18.7.2+ · kernel parcheado (CVE-2025-43520)", false),
            ("iOS 26 · 26.0–26.6.1 · bad_query", true),
            ("iOS 26.7 – 26.7.2 · worse_query + App Group", true),
            ("iOS 27 · 27.0–27.2 · worse_query + App Group", true),
            ("iOS 27.3 beta 1 (24C5037i)", true),
            ("iOS 27.3 beta 2+ / 27.4+ · sin acceso", false)
        ]
    }

    /// En el backend kernel el acceso se obtiene ejecutando la cadena a mano
    /// una vez por lanzamiento (10–30 s, el dispositivo puede congelarse).
    static var requiresExplicitUnlock: Bool {
        backendKind == .kernel
    }
}
