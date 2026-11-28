import Darwin
import Foundation

/// Reintentos de acceso al sandbox para el motor de parches.
///
/// Cubre los dos fallos reales que dejan la activación a medias en iOS 26.7+/27.x:
/// 1. `worse_query` devuelve `-5` porque el swap de `Library/Caches` quedó sucio.
/// 2. Un token caducado/invalidado devuelve `EPERM`/`EACCES` al escribir.
///
/// Ante cualquiera de los dos se invalida la caché de tokens/mapa (y, para `-5`,
/// se repara el swap) y se reintenta una sola vez, igual que 3106 3.2.8.
///
/// GPLv3: comportamiento derivado de 3106 (ThreeOneOSSix), ver
/// THIRD-PARTY-NOTICES.md.
enum GrantRetry {
    private static var lastInvalidation: Date = .distantPast
    private static let invalidationThrottle: TimeInterval = 1.0

    // MARK: - Grant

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
        }
        // tokens + mapa path↔identifier de worse_query (P1-2). No-op en otros
        // backends.
        ExploitSupport.invalidateWorseQueryCaches()
        ContainerResolver.invalidate(bundleID: nil)
        SupportPolicy.invalidateProbe()
    }

    // MARK: - withGrant (grant → body → retry único)

    /// Pide grant, ejecuta `body` y, si falla por permisos, invalida la caché,
    /// vuelve a pedir el grant y reintenta `body` UNA vez. Libera el handle en
    /// todos los caminos (sin doble release) y convierte un grant negativo en
    /// `PatchEngineError.grantFailed`.
    static func withGrant<T>(
        path: String,
        writable: Bool = true,
        _ body: () throws -> T
    ) throws -> T {
        let backend = ExploitSupport.backend
        guard backend != .unsupported else {
            throw PatchEngineError.grantFailed(code: -1, detail: "backend no soportado")
        }

        var activeHandle = grant(path: path, writable: writable)
        // bad_query histórico tolera tokens negativos: el grant real se pide
        // por directorio y el error se ve en la escritura.
        let tolerantBackend = backend == .badQuery
        guard activeHandle >= 0 || tolerantBackend else {
            throw PatchEngineError.grantFailed(code: activeHandle, detail: "directorio destino")
        }
        defer {
            if activeHandle >= 0 {
                ExploitSupport.release(activeHandle)
            }
        }

        do {
            return try body()
        } catch {
            guard isPermissionError(error) else { throw error }
            invalidateAccessState(repairCache: false)
            let retryHandle = grant(path: path, writable: writable)
            guard retryHandle >= 0 || tolerantBackend else {
                throw PatchEngineError.grantFailed(code: retryHandle, detail: "reintento")
            }
            // Se cierra el token anterior antes de reemplazarlo.
            if activeHandle >= 0 {
                ExploitSupport.release(activeHandle)
            }
            activeHandle = retryHandle
            do {
                return try body()
            } catch {
                if isPermissionError(error) {
                    throw PatchEngineError.grantFailed(
                        code: retryHandle,
                        detail: "escritura denegada tras el reintento"
                    )
                }
                throw error
            }
        }
    }

    // MARK: - Clasificación de errores

    /// `true` si el error es de permisos (token de sandbox insuficiente),
    /// incluido el `errno` embebido en los errores de `SafeFileWriter`.
    static func isPermissionError(_ error: Error) -> Bool {
        if let code = embeddedErrno(of: error) {
            return code == EPERM || code == EACCES || code == EROFS
        }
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
            return nsError.code == Int(EPERM)
                || nsError.code == Int(EACCES)
                || nsError.code == Int(EROFS)
        }
        return false
    }

    /// Extrae el `errno` de los errores del motor ("… errno 1 (…)"). Permite
    /// que el retry vea a través de la traducción a `PatchEngineError`.
    private static func embeddedErrno(of error: Error) -> Int32? {
        guard let engineError = error as? PatchEngineError else { return nil }
        guard case .writeFailed(let detail) = engineError else { return nil }
        guard let range = detail.range(of: "errno ") else { return nil }
        let digits = detail[range.upperBound...].prefix { $0.isNumber }
        guard !digits.isEmpty else { return nil }
        return Int32(digits)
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

    // MARK: - Mensajes de los códigos de grant

    /// Mensaje en español para los códigos de `worse_query`/`bad_query`
    /// (-1…-9 y -254). Función pura: no toca estado.
    static func failureMessage(code: Int64) -> String {
        switch code {
        case -1:
            return "El sistema no concedió acceso: falta el App Group en la firma o el contenedor no expone su URL."
        case -2, -3:
            return "La API de consulta de contenedores del sistema falló al conceder el acceso."
        case -4:
            return "No se pudo preparar el contenedor del App Group (falló el intercambio de Library/Caches)."
        case -5:
            return "La caché de acceso estaba en un estado irrecuperable; se intentó reparar y reintentar el acceso."
        case -6, -7:
            return "El sistema no emitió un token de acceso para esa ruta."
        case -8:
            return "El token emitido no permite abrir la ruta destino."
        case -9:
            return "El sistema emitió un token de solo lectura: la escritura será denegada."
        case -254:
            return "El sistema denegó el acceso a la ruta antes de conceder el token (código legado)."
        default:
            return "Error de acceso al sandbox desconocido (código \(code))."
        }
    }
}
