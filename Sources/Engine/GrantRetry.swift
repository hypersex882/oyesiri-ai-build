import Foundation

/// Reintentos de acceso al sandbox para la escritura de parches.
///
/// Cubre los dos fallos reales que dejan la activación a medias en iOS 26.7+/27.x:
/// 1. `worse_query` devuelve `-5` porque el swap de `Library/Caches` quedó sucio.
/// 2. Un token caducado/invalidado devuelve `EPERM`/`EACCES` al escribir.
///
/// Ante cualquiera de los dos se invalida la caché de tokens y se reintenta una
/// sola vez, que es lo que hace 3106 3.2.8 en su capa Swift.
enum GrantRetry {
    private static var lastInvalidation: Date = .distantPast
    private static let invalidationThrottle: TimeInterval = 1.0

    /// Pide un grant con reparación puntual y un reintento.
    static func grant(path: String, writable: Bool) -> Int64 {
        var handle = ExploitSupport.grant(path: path, writable: writable)
        if handle >= 0 { return handle }
        let corrupted = SupportPolicy.isAccessCacheCorrupted(handle)
        invalidateAccessState(repairCache: corrupted)
        handle = ExploitSupport.grant(path: path, writable: writable)
        return handle
    }

    /// Invalida tokens/rutas y, si el fallo fue `-5`, repara la caché de acceso.
    static func invalidateAccessState(repairCache: Bool) {
        let now = Date()
        if now.timeIntervalSince(lastInvalidation) < invalidationThrottle, !repairCache {
            return
        }
        lastInvalidation = now
        if repairCache {
            SupportPolicy.repairAccessCacheIfNeeded()
        } else if SupportPolicy.backendKind == .worseQuery {
            worse_query_forget_all()
        }
        ContainerResolver.invalidate(bundleID: nil)
        SupportPolicy.invalidateProbe()
    }

    /// `true` si el error es de permisos (token de sandbox insuficiente).
    static func isPermissionError(_ error: Error) -> Bool {
        if let cocoa = error as? CocoaError {
            switch cocoa.code {
            case .fileWriteNoPermission, .fileReadNoPermission, .fileWriteUnknown, .fileReadUnknown:
                return true
            default:
                break
            }
        }
        let nsError = error as NSError
        if nsError.domain == NSPOSIXErrorDomain {
            return nsError.code == Int(EPERM) || nsError.code == Int(EACCES)
        }
        return false
    }

    /// Ejecuta una escritura y, si falla por permisos, invalida la caché y
    /// reintenta una vez sobre un token nuevo.
    static func retryWrite(_ body: () throws -> Void) throws {
        do {
            try body()
        } catch {
            guard isPermissionError(error) else { throw error }
            invalidateAccessState(repairCache: false)
            try body()
        }
    }
}
