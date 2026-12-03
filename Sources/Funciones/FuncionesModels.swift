import Foundation

// MARK: - Modelos de la pestaña «Funciones»
//
// Tipos propios del hub de herramientas. No reutilizan los modelos P0
// (`AppContainer`, `CacheGroup`, `BackupRecord`…) para no arrastrar datos mock.

/// Entrada del sistema de archivos de un contenedor.
struct FsEntry: Identifiable, Hashable {
    let path: String
    let name: String
    let isDirectory: Bool
    let size: Int64
    let modified: Date?
    let permissions: String

    var id: String { path }
}

/// Contenedor de datos de una app instalada.
struct ContainerItem: Identifiable, Hashable {
    let bundleID: String
    let displayName: String
    let path: String
    let isGame: Bool

    var id: String { bundleID }
}

/// Grupo de caché medido con presupuesto.
struct CacheItem: Identifiable, Hashable {
    let path: String
    let containerID: String
    let title: String
    let bytes: Int64
    let safe: Bool

    var id: String { path }
}

/// Copia de seguridad creada por el hub.
struct BackupItem: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let date: Date
    let bytes: Int64
    let fileCount: Int
    let containers: [String]
}

/// Evaluación de compatibilidad del dispositivo.
struct SupportAssessment {
    var supported: Bool
    var headline: String
    var backendLabel: String
    var reason: String
    var verifiedRanges: [String]
}

/// Informe de diagnóstico del motor de sandbox.
struct SandboxReport {
    var generatedAt: Date
    var backend: String
    var backendDetail: String
    var appGroup: String
    var appGroupAvailable: Bool
    var probeOK: Bool
    var identifierMapCount: Int
    var containerCount: Int
    var journalState: String
    var parityState: String
    var securityState: String
    var systemLine: String
    var notes: [String]
}

/// Estado de la transferencia Wi-Fi.
struct ShareSession {
    var running: Bool = false
    var pin: String = ""
    var url: String = ""
    var port: Int = 0
    var downloads: Int = 0
    var uploads: Int = 0
}

/// Estado del servidor de archivos compartidos.
enum ShareServerState {
    case stopped
    case starting
    case running
    case failed(String)
}

/// Paquete `.3106` importado por el usuario.
struct LocalPackage: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let date: Date
    let bytes: Int64
    let ruleCount: Int
    let bundleIDs: [String]
    let isPasswordProtected: Bool
}

/// Datos de MobileGestalt de solo lectura.
struct GestaltInfo {
    var regionCode: String
    var regionInfo: String
    var productType: String
    var deviceClass: String
    var buildVersion: String
    var available: Bool
}

/// Error propio del hub de funciones.
enum FuncionesError: LocalizedError {
    case unsupported
    case accessDenied(String)
    case notFound(String)
    case outsideContainer
    case io(String)

    var errorDescription: String? {
        switch self {
        case .unsupported:
            return "Este iOS no permite acceso a contenedores en JARVIS."
        case .accessDenied(let detail):
            return "Acceso denegado: \(detail)"
        case .notFound(let path):
            return "No existe: \(path)"
        case .outsideContainer:
            return "Ruta no permitida: solo se opera dentro de un contenedor resuelto."
        case .io(let detail):
            return "Error de archivo: \(detail)"
        }
    }
}

/// Catálogo de regiones de venta (las mismas 15 de la app de referencia).
enum RegionCatalog {
    struct Region {
        let code: String
        let suffix: String
        let name: String
    }

    static let all: [Region] = [
        Region(code: "US", suffix: "LL/A", name: "Estados Unidos"),
        Region(code: "JP", suffix: "J/A", name: "Japón"),
        Region(code: "CN", suffix: "CH/A", name: "China"),
        Region(code: "HK", suffix: "ZP/A", name: "Hong Kong"),
        Region(code: "TW", suffix: "TA/A", name: "Taiwán"),
        Region(code: "KR", suffix: "KH/A", name: "Corea"),
        Region(code: "GB", suffix: "B/A", name: "Reino Unido"),
        Region(code: "DE", suffix: "D/A", name: "Alemania"),
        Region(code: "FR", suffix: "F/A", name: "Francia"),
        Region(code: "CA", suffix: "C/A", name: "Canadá"),
        Region(code: "AU", suffix: "X/A", name: "Australia"),
        Region(code: "SG", suffix: "ZP/A", name: "Singapur"),
        Region(code: "IN", suffix: "HN/A", name: "India"),
        Region(code: "VN", suffix: "VN/A", name: "Vietnam"),
        Region(code: "AE", suffix: "AE/A", name: "Emiratos Árabes")
    ]
}

/// Atribuciones GPL y de terceros que muestra el hub.
enum FuncionesCredits {
    struct Entry {
        let title: String
        let detail: String
        let url: String?
    }

    static let all: [Entry] = [
        Entry(title: "3106 (ThreeOneOSSix)", detail: "Motor de contenedores, parches y utilidades. GPL-3.0-or-later · QuinnTang74/3106.", url: "https://github.com/QuinnTang74/3106"),
        Entry(title: "worse_query", detail: "Escape de sandbox para iOS 26.7+/27.x. GPL-3.0-or-later · forcequitOS.", url: "https://github.com/forcequitOS/worse_query"),
        Entry(title: "WQ Files / wqfiles", detail: "Parseo de LaunchServices, catálogo de contenedores y escrituras seguras. GPL-3.0-or-later · Christoph Kolbicz.", url: "https://github.com/kolbicz/WQFiles"),
        Entry(title: "bad_query", detail: "Acceso a contenedores para iOS 26.0–26.6.1. GPL-3.0-or-later.", url: nil),
        Entry(title: "wqmanager", detail: "Política de seguridad y medición con presupuesto del limpiador. GPL-3.0-or-later.", url: nil),
        Entry(title: "gestaltx", detail: "Referencia de claves MobileGestalt y mapeo de modelos. GPL-3.0-or-later.", url: nil),
        Entry(title: "yumedit", detail: "Referencia de mapeos de Siri AI y región. GPL-3.0-or-later.", url: nil),
        Entry(title: "erosion", detail: "Temas de teclado, MobileGestalt y respring. GPL-3.0-or-later.", url: nil),
        Entry(title: "AltStore / AltGallery", detail: "Formato de manifiesto de fuentes (AltStore). MIT.", url: "https://altstore.io"),
        Entry(title: "Free Fire (Garena)", detail: "JARVIS no incluye código del juego. Los assets de personajes y texturas son propiedad de Garena y se usan bajo riesgo del usuario.", url: nil)
    ]

    static let legal = "JARVIS incluye componentes bajo GNU GPLv3. Puedes obtener el código fuente correspondiente en el repositorio del proyecto. El usuario es responsable del uso que haga de las funciones de personalización."
}
