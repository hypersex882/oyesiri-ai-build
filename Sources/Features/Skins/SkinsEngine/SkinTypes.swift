import Foundation

// MARK: - Tipos base del motor de Skins
//
// Réplica funcional del motor de Skins de la app de referencia EasyCheats /
// HyperSex 8.3.1 (ver docs/SKINS.md y skins-reference/ de la sesión de
// ingeniería inversa): descarga el motor web, lo sirve en un HTTP local, lo
// ejecuta en WKWebView, genera el bundle del skin y lo escribe en el contenedor
// de Free Fire.

/// Juego/versión de Free Fire para la que se genera y en la que se inyecta.
enum SkinGameVersion: String, CaseIterable, Identifiable, Sendable {
    case normal = "ios-normal"
    case max = "ios-max"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "NORMAL"
        case .max: return "MÁX"
        }
    }

    var bundleID: String {
        switch self {
        case .normal: return "com.dts.freefireth"
        case .max: return "com.dts.freefiremax"
        }
    }
}

/// Un archivo generado por el motor (entrada del ZIP de `alokExport`).
struct SkinExportFile: Sendable, Equatable {
    /// Ruta relativa tal cual viene en el ZIP (p. ej. `Documents/…/optionalab_avatar_66.…`).
    let path: String
    let data: Data
}

/// Errores del motor de Skins, con mensajes en español para la interfaz.
enum SkinError: LocalizedError {
    case notReady
    case engineUnavailable(String)
    case assetDownloadFailed(String)
    case assetServerRejected(Int)
    case assetContentRejected(String)
    case assetCacheFailed(String)
    case serverFailed(String)
    case previewTimeout
    case previewFailed(String)
    case exportTimeout
    case exportFailed(String)
    case containerUnavailable(String)
    case unsafePath(String)
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case .notReady:
            return "El motor de Skins todavía no está listo. Espera a que cargue la preview."
        case .engineUnavailable(let detail):
            return "El motor de Skins no está disponible en este iOS. \(detail)"
        case .assetDownloadFailed(let name):
            return "No se pudo descargar «\(name)». Comprueba tu conexión y reintenta."
        case .assetServerRejected(let status):
            return "El servidor de assets rechazó la descarga (HTTP \(status)). Reintenta en unos minutos."
        case .assetContentRejected(let detail):
            return "La descarga no es válida: \(detail). Reintenta en unos minutos."
        case .assetCacheFailed(let name):
            return "El archivo «\(name)» llegó incompleto. Se ha borrado; reintenta la descarga."
        case .serverFailed(let detail):
            return "No se pudo arrancar el servidor local de Skins. \(detail)"
        case .previewTimeout:
            return "La preview 3D tardó demasiado en cargar. Cierra y vuelve a abrir la pestaña Skins."
        case .previewFailed(let detail):
            return "La preview 3D falló: \(detail)"
        case .exportTimeout:
            return "La generación del skin tardó demasiado. Reintenta."
        case .exportFailed(let detail):
            return "El motor no pudo generar el skin. \(detail)"
        case .containerUnavailable(let detail):
            return "No se pudo acceder al contenedor de Free Fire. \(detail)"
        case .unsafePath(let detail):
            return "Ruta no permitida en el paquete generado: \(detail)"
        case .writeFailed(let detail):
            return "No se pudo escribir el skin en Free Fire. \(detail)"
        }
    }
}
