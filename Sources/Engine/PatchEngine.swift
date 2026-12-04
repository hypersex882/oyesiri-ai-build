import Darwin
import Foundation

// MARK: - Modelos pÃºblicos

/// Paquete preparado en memoria (nunca se guarda en disco).
struct PreparedPatchPackage: Codable {
    let label: String
    let project: EnginePatchProject
    let sha256: String
}

/// Diferencia de peso entre el reemplazo y el original de una regla.
struct PatchSizeDifference: Equatable {
    let path: String
    /// reemplazo − original (positivo = el parche pesa mÃ¡s).
    let deltaBytes: Int64
}

/// MÃ©tricas de una preparaciÃ³n: peso real del paquete frente al original,
/// paridad de pesos por archivo, diferencias de tamaÃ±o anÃ³malas y espacio
/// libre en el volumen. Se calculan antes de publicar el journal, para abortar
/// si no hay espacio.
struct PatchPrepareMetrics: Equatable {
    let ruleCount: Int
    let replacementBytes: Int64
    let originalBytes: Int64
    /// Rutas (bundleID/relativePath) donde el reemplazo cambia de tamaÃ±o de
    /// forma anÃ³mala respecto al original.
    let abnormalSizeChanges: [String]
    let freeBytes: Int64
    /// Archivos existentes cuyo reemplazo respeta exactamente el peso original.
    let sameSizeCount: Int
    /// Archivos existentes cuyo reemplazo cambia de peso (con el delta).
    let sizeDifferences: [PatchSizeDifference]

    /// Total de archivos existentes comparados (igual peso + diferencia).
    var comparedSizeCount: Int { sameSizeCount + sizeDifferences.count }
}

/// Por quÃ© un destino no coincide con lo que el parche escribiÃ³.
enum PatchTargetChangeKind: Equatable {
    /// Existe pero su contenido no es ni el original ni el del parche.
    case modified
    /// ExistÃ­a al preparar/activar y ahora no estÃ¡.
    case missing
}

/// Destino que cambiÃ³ (o desapareciÃ³) despuÃ©s de aplicar el parche.
struct PatchTargetChange: Equatable {
    let bundleID: String
    let relativePath: String
    let kind: PatchTargetChangeKind

    init(bundleID: String, relativePath: String, kind: PatchTargetChangeKind = .modified) {
        self.bundleID = bundleID
        self.relativePath = relativePath
        self.kind = kind
    }

    var displayPath: String {
        bundleID + "/" + relativePath
    }
}

/// Resultado de inspeccionar una restauraciÃ³n antes de tocar nada.
struct PatchRestoreInspection: Equatable {
    let changedTargets: [PatchTargetChange]

    var isUnchanged: Bool { changedTargets.isEmpty }
}

/// Resumen de una restauración: cuántos archivos de tipo asset y shader se
/// devolvieron a su original, con los bytes restaurados.
struct PatchRestoreReport: Equatable {
    let restoredPaths: [String]
    let assetCount: Int
    let shaderCount: Int
    let bytes: Int64
}

/// Errores del motor de parches. Mensajes en espaÃ±ol, sin rutas absolutas.
enum PatchEngineError: LocalizedError {
    case unsupportedOS(String)
    case missingAppGroup
    case accessDenied
    case containerUnavailable(String)
    case containerUnavailableDetail(String)
    case containerChanged(String)
    case unsafePath
    case alreadyActive
    case noPreparedSession
    case invalidPackage
    case writeFailed(String)
    case restoreFailed(String)
    // MARK: Endurecimiento 3106 3.2.8 (P0/P1)
    case duplicateTarget(String)
    case targetChanged(String)
    case restoreTargetsChanged([String])
    case journalCorrupt
    case grantFailed(code: Int64, detail: String)
    case symbolicLinkUnsupported(String)
    case targetNotRegularFile(String)
    case appGroupRequired
    /// El contenedor no se pudo verificar (sin grant o `lstat` denegado).
    case containerUnverified(String)
    /// El journal lo escribiÃ³ una versiÃ³n mÃ¡s nueva de la app: no se toca.
    case journalUnsupportedVersion(Int)
    /// Regla de `shaders.*` cuyo destino no existe en el juego (update/renombrado).
    case shaderTargetMissing(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedOS(let detail):
            let clean = detail.hasSuffix(".") ? String(detail.dropLast()) : detail
            return "Este iOS no es compatible con la inyecciÃ³n: \(clean)."
        case .missingAppGroup:
            return "Falta el App Group en la firma. iOS 26.7+ y 27.x lo necesitan para inyectar."
        case .accessDenied:
            return "No se pudo obtener acceso al contenedor del juego."
        case .containerUnavailable(let bundleID):
            return "No se encontrÃ³ el contenedor de \(bundleID). Â¿EstÃ¡ instalado el juego?"
        case .containerUnavailableDetail(let detail):
            return detail
        case .containerChanged(let bundleID):
            return "El contenedor de \(bundleID) cambiÃ³ desde que se preparÃ³ el paquete (Â¿reinstalaste el juego?). Vuelve a preparar y pulsa ACTIVAR en el partido."
        case .unsafePath:
            return "El paquete contiene una ruta no segura."
        case .alreadyActive:
            return "Ya hay una sesiÃ³n de parches abierta. DesactÃ­vala o descÃ¡rtala antes de preparar otra."
        case .noPreparedSession:
            return "No hay una preparaciÃ³n lista. Vuelve a intentarlo."
        case .invalidPackage:
            return "El paquete del servidor no es vÃ¡lido."
        case .writeFailed(let detail):
            return "No se pudo escribir el parche: \(detail)"
        case .restoreFailed(let detail):
            return "No se pudo restaurar el original: \(detail)"
        case .duplicateTarget(let display):
            return "El paquete tiene dos reglas que escriben el mismo archivo (\(display)). No se ha tocado nada."
        case .targetChanged(let display):
            return "El archivo \(display) cambiÃ³ desde que se preparÃ³ el paquete. No se ha escrito nada: vuelve a preparar y pulsa ACTIVAR."
        case .restoreTargetsChanged(let paths):
            let preview = paths.prefix(3).joined(separator: ", ")
            let extra = paths.count > 3 ? " y \(paths.count - 3) mÃ¡s" : ""
            return "Algunos archivos del juego cambiaron despuÃ©s de aplicar el parche: \(preview)\(extra). No se ha tocado nada; usa Â«Forzar restauraciÃ³nÂ» si aceptas perder esos cambios."
        case .journalCorrupt:
            return "El registro del motor estÃ¡ daÃ±ado. No se ha borrado ninguna copia: puedes archivar el registro daÃ±ado y volver a preparar el paquete."
        case .grantFailed(let code, let detail):
            let reason = GrantRetry.failureMessage(code: code)
            let suffix = detail.isEmpty ? "" : " (\(detail))"
            return "No se pudo obtener acceso al contenedor del juego. \(reason)\(suffix)"
        case .symbolicLinkUnsupported(let display):
            return "El paquete apunta a un enlace simbÃ³lico (\(display)); por seguridad no se escribe a travÃ©s de enlaces."
        case .targetNotRegularFile(let display):
            return "El destino \(display) no es un archivo regular: no se puede parchear."
        case .appGroupRequired:
            return "iOS 26.7+ y 27.x necesitan un App Group en la firma para inyectar. Firma la app con un perfil que lo incluya."
        case .containerUnverified(let bundleID):
            return "No se pudo verificar el contenedor de \(bundleID) (acceso insuficiente). Revisa Funciones â†’ DiagnÃ³stico, reinicia la cachÃ© de acceso y vuelve a intentarlo."
        case .journalUnsupportedVersion(let version):
            return "El registro del motor es de una versiÃ³n mÃ¡s nueva (v\(version)). Actualiza JARVIS sin borrar datos: no se ha tocado nada."
        case .shaderTargetMissing(let display):
            return "El juego no tiene el archivo de shaders que el parche necesita (\(display)): Free Fire pudo actualizarse y renombrarlo. No se ha escrito nada; vuelve a preparar para buscar el shaders.* actual."
        }
    }

    /// Resumen corto para logs de diagnÃ³stico (puede incluir el cÃ³digo de grant).
    var diagnosticSummary: String? {
        switch self {
        case .grantFailed(let code, let detail):
            return "grant=\(code) \(detail)"
        case .symbolicLinkUnsupported(let display), .targetNotRegularFile(let display):
            return "target=\(display)"
        case .restoreTargetsChanged(let paths):
            return "changed=\(paths.count)"
        default:
            return nil
        }
    }
}

/// Aplica/restaura paquetes `.3106` con backup verificado y journal
/// crash-safe, sin dejar archivos del parche en la app.
///
/// GarantÃ­as (paridad con 3106 3.2.8):
/// - Journal JSON **atÃ³mico y con fsync** (`schemaVersion = 3`) con estados
///   `prepared â†’ applying â†’ active â†’ restoring â†’ restored` y `rolledBack`.
/// - Backups en `Application Support/OyeSiriEngine/Backups/<txnID>/<ruleID>.bak`
///   (mismo layout que las sesiones anteriores) y journal en
///   `Application Support/OyeSiriEngine/journal.json`.
/// - MigraciÃ³n de journals v2: una sesiÃ³n antigua se puede recuperar sin
///   perder los backups.
/// - `prepare` no escribe en el contenedor: solo valida symlinks/tipo, copia
///   originales y deja el plan de directorios en el journal.
/// - `activatePrepared` aborta si hay drift (destino modificado entre preparar
///   y activar) y escribe con `SafeFileWriter` (in situ + fsync) bajo grants
///   del directorio padre con reintento.
/// - `restore` es fail-closed: detecta destinos cambiados, hace snapshot del
///   estado actual y no borra journal/backups hasta verificar los originales.
/// - `recoverIfNeeded` nunca borra backups de un `prepared`/`applying` a
///   ciegas; un journal corrupto se conserva y `archiveCorruptJournal()` lo
///   mueve a `Archived/<timestamp>/` sin borrar nada.
///
/// GPLv3: el motor de acceso al sandbox deriva de 3106 (GPLv3) y de
/// worse_query/bad_query (GPLv3). Ver THIRD-PARTY-NOTICES.md.
final class SandboxPatchEngine {
    static let shared = SandboxPatchEngine()

    private init() {}

    // MARK: - Modelos del journal

    private enum TransactionStatus: String, Codable {
        case prepared
        case applying
        case active
        case restoring
        case restored
        case rolledBack
    }

    private struct Record: Codable {
        let ruleID: UUID
        let bundleID: String
        let relativePath: String
        let originalExisted: Bool
        let backupFilename: String?
        let originalSHA256: String?
        let replacementSHA256: String
        let containerFingerprint: String
        /// Peso del original al preparar (nil en journals previos a v4).
        let originalSize: Int64?
        /// Peso del reemplazo (siempre que exista reemplazo).
        let replacementSize: Int64?
        /// mtime del original al preparar; permite detectar drift con un stat.
        let originalMTime: Double?
        /// mtime de cada destino tras verificar la activaciÃ³n. Permite
        /// clasificar destinos intactos sin leer su contenido (restore rÃ¡pido).
        var writtenMTime: Double?
    }

    private struct DirectoryRecord: Codable {
        let bundleID: String
        let relativePath: String
        let containerFingerprint: String
    }

    private struct Journal: Codable {
        var schemaVersion: Int
        let transactionID: UUID
        var status: TransactionStatus
        let createdAt: Date
        var packageIDs: [UUID]
        var records: [Record]
        var createdDirectories: [DirectoryRecord]
        var containerFingerprints: [String: String]
        /// `true` cuando la transacciÃ³n llegÃ³ a escribir en el destino. Es la
        /// distinciÃ³n explÃ­cita que hace inequÃ­voco un journal `prepared`
        /// (P1-6/B-1): `nil` = journal legacy/migrado sin el campo.
        var wroteTargets: Bool?
        /// SHA-256 de los campos crÃ­ticos del journal (M-1). Detecta bit-flips
        /// y ediciones manuales; `nil` en journals migrados.
        var integrity: String?
    }

    // Formato legacy (JARVIS 0.4.4, schemaVersion 2). Se usa solo para migrar.
    private struct LegacyRecord: Codable {
        let ruleID: UUID
        let bundleID: String
        let relativePath: String
        let originalExisted: Bool
        let backupFilename: String?
        let originalSHA256: String?
        let replacementSHA256: String
    }

    private struct LegacyDirectoryRecord: Codable {
        let bundleID: String
        let relativePath: String
    }

    private struct LegacyJournal: Codable {
        let schemaVersion: Int
        let transactionID: UUID
        let status: String
        let createdAt: Date
        let packageIDs: [UUID]
        let records: [LegacyRecord]
        let createdDirectories: [LegacyDirectoryRecord]?
        let containerFingerprints: [String: String]?
    }

    // Estructuras de trabajo (no se persisten).
    private struct ResolvedRecord {
        let record: Record
        let target: URL
    }

    private struct PlannedDirectory {
        let bundleID: String
        let relativePath: String
        let target: URL
        let existed: Bool
    }

    private struct PlannedRule {
        let rule: EnginePatchRule
        let bundleID: String
        let relativePath: String
        let target: URL
    }

    private struct DirectoryKey {
        let bundleID: String
        let relativePath: String
    }

    private struct CurrentSnapshot {
        let target: URL
        let existed: Bool
        let snapshotURL: URL?
        let relativePath: String
        let containerRoot: URL
    }

    // MARK: - Constantes y estado

    /// v4: + `originalSize`/`replacementSize`/`originalMTime`/`writtenMTime`
    /// por registro (paridad de pesos, drift y restore con fast-path de stat).
    private static let currentSchemaVersion = 4
    private static let previousSchemaVersion = 3
    private static let minimumSchemaVersion = 2
    private static let journalFilename = "journal.json"

    private let fileManager = FileManager.default
    private let stateLock = NSLock()

    /// Informe de la Ãºltima recuperaciÃ³n/limpieza automÃ¡tica. La app lo
    /// propaga al log y a un aviso al arrancar.
    private(set) var lastRecoveryReport: String?
    /// Ãšltimas mÃ©tricas de prepare (pesos/diferencias/espacio), para diagnÃ³stico.
    private(set) var lastPrepareMetrics: PatchPrepareMetrics?
    /// Último reporte de restauración (asset vs shader), para confirmar que se
    /// devolvieron ambas partes a su original.
    private(set) var lastRestoreReport: PatchRestoreReport?

    // MARK: - Rutas (mismas que las sesiones anteriores)

    private var engineRoot: URL {
        get throws {
            let base = try fileManager.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let root = base.appendingPathComponent("OyeSiriEngine", isDirectory: true)
            try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            // BAJA-2: los backups no deben ir a iCloud (espacio/privacidad).
            var mutableRoot = root
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? mutableRoot.setResourceValues(values)
            return root
        }
    }

    private var journalURL: URL {
        let root = (try? engineRoot) ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return root.appendingPathComponent(Self.journalFilename)
    }

    private var backupsRoot: URL {
        let root = (try? engineRoot) ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return root.appendingPathComponent("Backups", isDirectory: true)
    }

    private var archivedRoot: URL {
        let root = (try? engineRoot) ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return root.appendingPathComponent("Archived", isDirectory: true)
    }

    private func transactionDirectory(for journal: Journal) -> URL {
        backupsRoot.appendingPathComponent(journal.transactionID.uuidString, isDirectory: true)
    }

    // MARK: - Estado pÃºblico

    var hasJournal: Bool {
        fileManager.fileExists(atPath: journalURL.path)
    }

    /// `true` si hay una sesiÃ³n con escrituras (activa o a medias). Las
    /// preparaciones sin escribir no cuentan como activas.
    /// True si el journal esta en prepared y sin escrituras: el paquete
    /// cifrado guardado por AppState todavia puede usarse para ACTIVAR.
    var hasPreparedSession: Bool {
        guard let data = try? Data(contentsOf: journalURL),
              let journal = try? decodeJournal(data) else { return false }
        return journal.status == .prepared && journal.wroteTargets != true
    }

    /// `true` cuando el journal está exactamente en `active` (todas las
    /// escrituras aplicadas y verificadas). Se usa para recuperar la sesión
    /// tras un kill de iOS y poder reaplicar al 40% sin pasar por DESACTIVAR.
    var hasActiveSession: Bool {
        guard let data = try? Data(contentsOf: journalURL),
              let journal = try? decodeJournal(data) else { return false }
        return journal.status == .active
    }

    var isActive: Bool {
        guard let data = try? Data(contentsOf: journalURL),
              let journal = try? decodeJournal(data) else {
            return false
        }
        switch journal.status {
        case .active, .applying, .restoring:
            return true
        case .prepared, .restored, .rolledBack:
            return false
        }
    }

    /// Estado real de la sesiÃ³n para la UI (M-4): distingue corrupciÃ³n,
    /// escrituras sin verificar y recuperaciÃ³n pendiente; no adivina.
    var statusSummary: String {
        guard fileManager.fileExists(atPath: journalURL.path) else { return "Limpio" }
        guard let data = try? Data(contentsOf: journalURL),
              let journal = try? decodeJournal(data) else {
            return "Registro daÃ±ado (revisa DiagnÃ³stico)"
        }
        switch journal.status {
        case .prepared:
            if journal.wroteTargets == true {
                return "Preparado (con escrituras sin verificar)"
            }
            return "Preparado (sin escribir)"
        case .applying:
            return "Aplicando (recuperaciÃ³n pendiente)"
        case .active:
            return "Activo (escrito en el juego)"
        case .restoring:
            return "Restaurando (recuperaciÃ³n pendiente)"
        case .restored:
            return "Restaurado (cierre pendiente)"
        case .rolledBack:
            return "Revertido (cierre pendiente)"
        }
    }

    /// SHA-256 en hexadecimal (se mantiene por compatibilidad con llamadas
    /// internas/externas del motor).
    static func sha256(_ data: Data) -> String {
        SafeFileWriter.sha256(data)
    }

    // MARK: - prepare

    /// Resuelve contenedores, valida destinos, hace backup de los originales y
    /// deja el journal `prepared` (con `createdDirectories`) â€” todo con fsync.
    /// No crea directorios ni escribe nada en el contenedor del juego.
    func prepare(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }
        try prepareLocked(packages: packages)
    }

    /// P1-6/B-1: descarta una preparaciÃ³n que **demostrablemente no escribiÃ³**
    /// (journal v3 con `wroteTargets == false`, o legacy sin escrituras) y
    /// vuelve a preparar, guardando el estado actual del juego como nuevo
    /// original. Es la salida al drift entre preparar y activar.
    func reprepare(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }
        guard !packages.isEmpty else { throw PatchEngineError.invalidPackage }
        if fileManager.fileExists(atPath: journalURL.path) {
            let discarded = discardPreparedLocked(context: "re-preparar")
            guard discarded, !fileManager.fileExists(atPath: journalURL.path) else {
                // Hay una sesiÃ³n con escrituras (o de versiÃ³n desconocida): no
                // se puede re-baselar; el usuario debe restaurar/archivar.
                throw PatchEngineError.alreadyActive
            }
        }
        try prepareLocked(packages: packages)
    }

    private func prepareLocked(packages: [PreparedPatchPackage]) throws {
        try ensureBackendUsable()
        lastRestoreReport = nil
        guard !packages.isEmpty else { throw PatchEngineError.invalidPackage }
        try clearClosedOrCorruptJournalIfNeeded()

        // 1) Canonicalizar los bundleIDs que realmente se van a tocar.
        var bundleIDs: [String] = []
        var seenBundleIDs = Set<String>()
        for package in packages {
            for rule in package.project.rules {
                let canonical = try canonicalBundle(rule.bundleID)
                if seenBundleIDs.insert(canonical).inserted { bundleIDs.append(canonical) }
            }
            for directory in package.project.directories {
                let canonical = try canonicalBundle(directory.bundleID)
                if seenBundleIDs.insert(canonical).inserted { bundleIDs.append(canonical) }
            }
        }
        guard !bundleIDs.isEmpty else { throw PatchEngineError.invalidPackage }

        // 2) Contenedores â†’ grants de raÃ­z â†’ huella CON acceso (A-1). El
        //    fingerprint se captura despuÃ©s del grant: si se tomara antes, en
        //    worse_query serÃ­a "unknown" y la detecciÃ³n de reinstalaciÃ³n quedarÃ­a
        //    desactivada.
        var roots: [String: URL] = [:]
        for bundleID in bundleIDs {
            roots[bundleID] = try resolveContainer(bundleID)
        }

        var leases: [Int64] = []
        defer {
            for handle in leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }
        for bundleID in bundleIDs {
            guard let root = roots[bundleID] else { continue }
            leases.append(try acquireRootGrant(root, bundleID: bundleID))
        }

        var fingerprints: [String: String] = [:]
        for bundleID in bundleIDs {
            guard let root = roots[bundleID] else { continue }
            fingerprints[bundleID] = try containerFingerprint(root, bundleID: bundleID)
        }

        // 3) Plan de directorios (se persiste ANTES de crear nada).
        let plannedDirectories = try planDirectories(packages: packages, roots: roots)
        let createdDirectories = plannedDirectories
            .filter { !$0.existed }
            .map { directory in
                DirectoryRecord(
                    bundleID: directory.bundleID,
                    relativePath: directory.relativePath,
                    containerFingerprint: fingerprints[directory.bundleID] ?? ""
                )
            }

        // 4) Plan de reglas: duplicados y symlinks/tipo ANTES del backup.
        let plannedRules = try planRules(
            packages: packages,
            roots: roots,
            directoryPaths: Set(plannedDirectories.map(\.target.path))
        )

        // 5) TransacciÃ³n: copia de originales verificada + journal prepared.
        let transactionID = UUID()
        let transactionDirectory = backupsRoot
            .appendingPathComponent(transactionID.uuidString, isDirectory: true)
        do {
            try fileManager.createDirectory(at: transactionDirectory, withIntermediateDirectories: true)
        } catch {
            throw PatchEngineError.writeFailed("no se pudo crear la carpeta de la transacciÃ³n")
        }

        do {
            var records: [Record] = []
            for planned in plannedRules {
                records.append(
                    try makeRecord(
                        planned,
                        transactionDirectory: transactionDirectory,
                        fingerprints: fingerprints
                    )
                )
            }
            // Peso del paquete vs originales y espacio libre: abortar ANTES de
            // publicar el journal si no hay sitio para backups + reemplazos.
            let metrics = try makePrepareMetrics(
                plannedRules: plannedRules,
                records: records,
                transactionDirectory: transactionDirectory
            )
            // M-2: los backups (y el directorio de la transacciÃ³n) deben ser
            // durables ANTES de publicar el journal que los declara.
            syncDirectory(transactionDirectory)
            syncDirectory(backupsRoot)
            let journal = Journal(
                schemaVersion: Self.currentSchemaVersion,
                transactionID: transactionID,
                status: .prepared,
                createdAt: Date(),
                packageIDs: packages.map(\.project.id),
                records: records,
                createdDirectories: createdDirectories,
                containerFingerprints: fingerprints,
                wroteTargets: false,
                integrity: nil
            )
            try writeJournal(journal)
            lastPrepareMetrics = metrics
        } catch {
            // Nunca se deja un journal a medias: si no se pudo escribir, se
            // descarta la transacciÃ³n reciÃ©n creada (nada se escribiÃ³ aÃºn).
            try? fileManager.removeItem(at: transactionDirectory)
            throw error
        }
    }

    // MARK: - MÃ©tricas de prepare (pesos / diferencias / espacio)

    private static let maximumTotalReplacementBytes: Int64 = 512 * 1024 * 1024
    private static let prepareFreeSpaceReserveBytes: Int64 = 256 * 1024 * 1024

    private func makePrepareMetrics(
        plannedRules: [PlannedRule],
        records: [Record],
        transactionDirectory: URL
    ) throws -> PatchPrepareMetrics {
        var replacementBytes: Int64 = 0
        var originalBytes: Int64 = 0
        var abnormal: [String] = []
        var sameSizeCount = 0
        var sizeDifferences: [PatchSizeDifference] = []

        for (index, record) in records.enumerated() {
            let replacement = Int64(plannedRules[index].rule.replacementData.count)
            replacementBytes += replacement
            guard record.originalExisted else { continue }
            let display = displayPath(bundleID: record.bundleID, relativePath: record.relativePath)
            // Paridad de pesos: el peso del original quedÃ³ en el journal (v4)
            // al copiar y verificar la copia; sin Ã©l se mide el backup.
            var original: Int64 = record.originalSize ?? 0
            if original <= 0, let backup = record.backupFilename {
                let backupURL = transactionDirectory.appendingPathComponent(backup)
                if let size = (try? fileManager.attributesOfItem(atPath: backupURL.path))?[.size] as? NSNumber {
                    original = size.int64Value
                }
            }
            if original > 0 {
                originalBytes += original
                if replacement == original {
                    // Mismo peso exacto: el archivo queda indetectable por tamaño.
                    sameSizeCount += 1
                } else {
                    sizeDifferences.append(
                        PatchSizeDifference(path: display, deltaBytes: replacement - original)
                    )
                }
                // Umbral conservador: crecer >4x + 1 MB o encoger >75% + 1 MB.
                if replacement > original * 4 + 1_048_576
                    || replacement < max(0, original / 4 - 1_048_576) {
                    abnormal.append(display)
                }
            }
        }

        guard replacementBytes <= Self.maximumTotalReplacementBytes else {
            throw PatchEngineError.writeFailed(
                "el paquete supera el lÃ­mite total de escritura (\(replacementBytes) B)"
            )
        }

        let free = freeBytesOnEngineVolume()
        if free > 0,
           free < replacementBytes + Self.prepareFreeSpaceReserveBytes {
            throw PatchEngineError.writeFailed(
                "espacio insuficiente: el paquete necesita \(replacementBytes) B + reserva y quedan \(free) B"
            )
        }
        return PatchPrepareMetrics(
            ruleCount: records.count,
            replacementBytes: replacementBytes,
            originalBytes: originalBytes,
            abnormalSizeChanges: abnormal,
            freeBytes: free,
            sameSizeCount: sameSizeCount,
            sizeDifferences: sizeDifferences
        )
    }

    private func freeBytesOnEngineVolume() -> Int64 {
        guard let root = try? engineRoot else { return 0 }
        let values = try? root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage ?? 0
    }

    // MARK: - activatePrepared

    /// Aplica los reemplazos ya preparados. Verifica drift y fingerprint del
    /// contenedor, escribe el journal `applying` antes de la primera escritura
    /// y solo marca `active` tras verificar todos los SHA-256.
    func activatePrepared(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard let data = try? Data(contentsOf: journalURL),
              var journal = try? decodeJournal(data) else {
            throw PatchEngineError.noPreparedSession
        }
        guard journal.status == .prepared else { throw PatchEngineError.noPreparedSession }
        guard Set(journal.packageIDs) == Set(packages.map(\.project.id)) else {
            throw PatchEngineError.noPreparedSession
        }

        var rules: [UUID: EnginePatchRule] = [:]
        for package in packages {
            for rule in package.project.rules {
                rules[rule.id] = rule
            }
        }
        guard rules.count == journal.records.count else { throw PatchEngineError.invalidPackage }

        // El contenido en memoria debe ser exactamente el que se respaldÃ³.
        for record in journal.records {
            guard let rule = rules[record.ruleID] else { throw PatchEngineError.invalidPackage }
            let ruleBundleID = try canonicalBundle(rule.bundleID)
            let ruleRelativePath = try canonicalRelativePath(rule.relativePath)
            guard ruleBundleID == record.bundleID,
                  ruleRelativePath == record.relativePath,
                  SafeFileWriter.sha256(rule.replacementData) == record.replacementSHA256 else {
                throw PatchEngineError.invalidPackage
            }
        }

        // F-2/A-1: la huella se verifica CON el grant de raÃ­z ya adquirido.
        let resolved = try resolveRoots(journal)
        let roots = resolved.roots
        defer {
            for handle in resolved.leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }

        // P1-6: drift entre preparar y activar. Se aborta ANTES de escribir.
        try verifyNoDrift(journal: journal, roots: roots)

        // El estado intermedio se persiste con fsync antes de la 1Âª escritura:
        // un crash a partir de aquÃ­ ya sabe que hay que restaurar. `wroteTargets`
        // es la marca explÃ­cita de que esta transacciÃ³n pudo escribir (B-1).
        journal.status = .applying
        journal.wroteTargets = true
        try writeJournal(journal)

        var written: [Record] = []
        do {
            try createMissingDirectories(journal: journal, roots: roots)

            for record in journal.records {
                guard let rule = rules[record.ruleID],
                      let root = roots[record.bundleID] else {
                    throw PatchEngineError.invalidPackage
                }
                let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
                try EngineTargetValidator.validateFileTarget(
                    target,
                    relativePath: record.relativePath,
                    containerRoot: root,
                    allowMissingParents: true
                )
                let parent = target.deletingLastPathComponent()
                do {
                    try GrantRetry.withGrant(path: parent.path, writable: true) {
                        try SafeFileWriter.write(rule.replacementData, to: target)
                    }
                } catch {
                    // La escritura pudo quedar a medias: entra en el rollback.
                    written.append(record)
                    throw error
                }
                // OptimizaciÃ³n: la verificaciÃ³n SHA-256 completa se hace una
                // sola vez en el bucle final (abajo). AquÃ­ basta el tamaÃ±o para
                // detectar una escritura truncada y evitar leer dos veces cada
                // archivo en la ruta crÃ­tica del 40 %.
                let attributes = try? fileManager.attributesOfItem(atPath: target.path)
                let size = (attributes?[.size] as? NSNumber)?.int64Value
                guard size == Int64(rule.replacementData.count) else {
                    written.append(record)
                    throw PatchEngineError.writeFailed(
                        "el tamaÃ±o escrito no coincide en \(record.relativePath)"
                    )
                }
                written.append(record)
            }

            // VerificaciÃ³n final de todos los destinos. En el mismo pase se
            // captura el mtime real de cada archivo: es lo que permite
            // clasificar destinos intactos con un stat (sin leer contenido).
            for (index, record) in journal.records.enumerated() {
                guard let root = roots[record.bundleID] else {
                    throw PatchEngineError.invalidPackage
                }
                let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
                guard try SafeFileWriter.sha256File(at: target) == record.replacementSHA256 else {
                    throw PatchEngineError.writeFailed(
                        "la verificaciÃ³n final fallÃ³ en \(record.relativePath)"
                    )
                }
                if let attrs = try? fileManager.attributesOfItem(atPath: target.path),
                   let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 {
                    journal.records[index].writtenMTime = mtime
                }
            }

            journal.status = .active
            try writeJournal(journal)
        } catch {
            let failure = error
            let transactionDirectory = self.transactionDirectory(for: journal)
            let rolledBack = rollbackActivation(
                records: written,
                roots: roots,
                transactionDirectory: transactionDirectory,
                createdDirectories: journal.createdDirectories
            )
            // B-1: un rollback fallido NO es una "preparaciÃ³n" (pudo escribir y
            // no pudo revertir). Se conserva `applying` (y todos los backups)
            // para que restore/recoverFrom lo reintenten; nunca se degrada a
            // `prepared`, que significa "cero escrituras".
            journal.status = rolledBack ? .rolledBack : .applying
            journal.wroteTargets = true
            do {
                try writeJournal(journal)
            } catch {
                lastRecoveryReport = "No se pudo registrar el resultado del rollback (\(rolledBack ? "revertido" : "pendiente")); el journal anterior sigue en disco y la recuperaciÃ³n del siguiente arranque lo reintentarÃ¡."
            }
            if rolledBack {
                throw failure
            }
            throw PatchEngineError.writeFailed(
                "la activaciÃ³n fallÃ³ y la reversiÃ³n no se pudo verificar. Los originales siguen guardados: usa DESACTIVAR o Â«Forzar restauraciÃ³nÂ»; si no funciona, DiagnÃ³stico â†’ Â«Archivar registro del motorÂ»."
            )
        }
    }

    /// Reescribe los destinos de una sesión ya `active` sin restaurar nada:
    /// es el refuerzo al 40% (y la vía cuando el juego regeneró o leyó un
    /// archivo antes de la primera escritura). No toca los originales
    /// respaldados ni cambia el estado del journal (sigue en `active`).
    /// Mismo estándar de verificación que `activatePrepared`: SHA en memoria
    /// contra el journal, peso por archivo y SHA-256 final de cada destino.
    /// Si una escritura falla a medias, los backups siguen intactos (DESACTIVAR
    /// o "Forzar restauración" recuperan) y se puede reintentar.
    func reapplyActive(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard let data = try? Data(contentsOf: journalURL),
              var journal = try? decodeJournal(data) else {
            throw PatchEngineError.noPreparedSession
        }
        guard journal.status == .active else {
            throw PatchEngineError.noPreparedSession
        }
        guard Set(journal.packageIDs) == Set(packages.map(\.project.id)) else {
            throw PatchEngineError.noPreparedSession
        }

        var rules: [UUID: EnginePatchRule] = [:]
        for package in packages {
            for rule in package.project.rules {
                rules[rule.id] = rule
            }
        }
        guard rules.count == journal.records.count else {
            throw PatchEngineError.invalidPackage
        }

        // El contenido en memoria debe ser exactamente el respaldado.
        for record in journal.records {
            guard let rule = rules[record.ruleID] else {
                throw PatchEngineError.invalidPackage
            }
            let ruleBundleID = try canonicalBundle(rule.bundleID)
            let ruleRelativePath = try canonicalRelativePath(rule.relativePath)
            guard ruleBundleID == record.bundleID,
                  ruleRelativePath == record.relativePath,
                  SafeFileWriter.sha256(rule.replacementData) == record.replacementSHA256 else {
                throw PatchEngineError.invalidPackage
            }
        }

        // Mismo acceso que la activación (huella CON grant). Sin verifyNoDrift:
        // los destinos pueden llevar el reemplazo o un original regenerado por
        // el juego; en ambos casos reescribir el reemplazo es lo correcto.
        let resolved = try resolveRoots(journal)
        let roots = resolved.roots
        defer {
            for handle in resolved.leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }

        try createMissingDirectories(journal: journal, roots: roots)

        for record in journal.records {
            guard let rule = rules[record.ruleID],
                  let root = roots[record.bundleID] else {
                throw PatchEngineError.invalidPackage
            }
            let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
            try EngineTargetValidator.validateFileTarget(
                target,
                relativePath: record.relativePath,
                containerRoot: root,
                allowMissingParents: true
            )
            let parent = target.deletingLastPathComponent()
            try GrantRetry.withGrant(path: parent.path, writable: true) {
                try SafeFileWriter.write(rule.replacementData, to: target)
            }
            let attributes = try? fileManager.attributesOfItem(atPath: target.path)
            let size = (attributes?[.size] as? NSNumber)?.int64Value
            guard size == Int64(rule.replacementData.count) else {
                throw PatchEngineError.writeFailed(
                    "el tamaño escrito no coincide en \(record.relativePath)"
                )
            }
        }

        // Verificación final y captura de mtime (la clasificación de la
        // restauración rápida los usa), igual que en la activación.
        for (index, record) in journal.records.enumerated() {
            guard let root = roots[record.bundleID] else {
                throw PatchEngineError.invalidPackage
            }
            let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
            guard try SafeFileWriter.sha256File(at: target) == record.replacementSHA256 else {
                throw PatchEngineError.writeFailed(
                    "la verificación final falló en \(record.relativePath)"
                )
            }
            if let attrs = try? fileManager.attributesOfItem(atPath: target.path),
               let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 {
                journal.records[index].writtenMTime = mtime
            }
        }
        // El estado sigue en `active`: solo se persisten los mtime nuevos.
        try writeJournal(journal)
    }

    /// Añade paquetes NUEVOS a una sesión ya `active` sin reescribir los
    /// existentes (activación incremental al 40%: p. ej. Aim sobre un Holo
    /// activado en frío). Los IDs nuevos deben ser disjuntos; los backups de
    /// los originales van al MISMO `transactionDirectory`; el status se
    /// mantiene `.active` (como `reapplyActive`). Solo se escriben y verifican
    /// los destinos NUEVOS; los antiguos no se tocan.
    func appendActive(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }

        try ensureBackendUsable()
        guard !packages.isEmpty else { throw PatchEngineError.invalidPackage }
        guard let data = try? Data(contentsOf: journalURL),
              var journal = try? decodeJournal(data) else {
            throw PatchEngineError.noPreparedSession
        }
        guard journal.status == .active else {
            throw PatchEngineError.noPreparedSession
        }

        let newIDs = packages.map(\.project.id)
        guard Set(newIDs).isDisjoint(with: Set(journal.packageIDs)) else {
            throw PatchEngineError.invalidPackage
        }

        // Solo los bundles de los paquetes nuevos (los existentes ya tienen
        // grants/fingerprints en el journal y no se re-escriben).
        var bundleIDs: [String] = []
        var seenBundleIDs = Set<String>()
        for package in packages {
            for rule in package.project.rules {
                let canonical = try canonicalBundle(rule.bundleID)
                if seenBundleIDs.insert(canonical).inserted { bundleIDs.append(canonical) }
            }
            for directory in package.project.directories {
                let canonical = try canonicalBundle(directory.bundleID)
                if seenBundleIDs.insert(canonical).inserted { bundleIDs.append(canonical) }
            }
        }
        guard !bundleIDs.isEmpty else { throw PatchEngineError.invalidPackage }

        var roots: [String: URL] = [:]
        for bundleID in bundleIDs {
            roots[bundleID] = try resolveContainer(bundleID)
        }
        var leases: [Int64] = []
        defer {
            for handle in leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }
        for bundleID in bundleIDs {
            guard let root = roots[bundleID] else { continue }
            leases.append(try acquireRootGrant(root, bundleID: bundleID))
        }

        var fingerprints: [String: String] = [:]
        for bundleID in bundleIDs {
            guard let root = roots[bundleID] else { continue }
            fingerprints[bundleID] = try containerFingerprint(root, bundleID: bundleID)
        }

        let plannedDirectories = try planDirectories(packages: packages, roots: roots)
        let newCreatedDirectories = plannedDirectories
            .filter { !$0.existed }
            .map { directory in
                DirectoryRecord(
                    bundleID: directory.bundleID,
                    relativePath: directory.relativePath,
                    containerFingerprint: fingerprints[directory.bundleID] ?? ""
                )
            }

        let plannedRules = try planRules(
            packages: packages,
            roots: roots,
            directoryPaths: Set(plannedDirectories.map(\.target.path))
        )

        // Sin solapes con lo ya activo (mismo target o misma regla).
        let existingKeys = Set(journal.records.map { $0.bundleID + "\u{0}" + $0.relativePath })
        let existingRuleIDs = Set(journal.records.map(\.ruleID))
        for planned in plannedRules {
            let key = planned.bundleID + "\u{0}" + planned.relativePath
            guard !existingKeys.contains(key), !existingRuleIDs.contains(planned.rule.id) else {
                throw PatchEngineError.duplicateTarget(
                    displayPath(bundleID: planned.bundleID, relativePath: planned.relativePath)
                )
            }
        }

        let transactionDirectory = transactionDirectory(for: journal)
        var newRecords: [Record] = []
        do {
            for planned in plannedRules {
                // Reintento tras un fallo parcial: el .bak de una regla puede
                // haber quedado de un intento anterior en el mismo directorio.
                let backupURL = transactionDirectory.appendingPathComponent("\(planned.rule.id.uuidString).bak")
                if fileManager.fileExists(atPath: backupURL.path) {
                    try? fileManager.removeItem(at: backupURL)
                }
                newRecords.append(
                    try makeRecord(planned, transactionDirectory: transactionDirectory, fingerprints: fingerprints)
                )
            }
            let metrics = try makePrepareMetrics(
                plannedRules: plannedRules,
                records: newRecords,
                transactionDirectory: transactionDirectory
            )
            syncDirectory(transactionDirectory)
            syncDirectory(backupsRoot)

            // Se publica el journal con los registros nuevos ANTES de escribir
            // destinos: un crash a partir de aquí ya sabe que hay backups y
            // puede restaurar/reaplicar. Status sigue `.active`.
            journal.packageIDs.append(contentsOf: newIDs)
            journal.records.append(contentsOf: newRecords)
            for directory in newCreatedDirectories where !journal.createdDirectories.contains(where: {
                $0.bundleID == directory.bundleID && $0.relativePath == directory.relativePath
            }) {
                journal.createdDirectories.append(directory)
            }
            for (bundleID, fingerprint) in fingerprints {
                journal.containerFingerprints[bundleID] = fingerprint
            }
            journal.wroteTargets = true
            try writeJournal(journal)
            lastPrepareMetrics = metrics
        } catch {
            // Journal aún sin los registros nuevos: se limpian solo los .bak
            // recién creados de ESTE intento (los del journal previo se quedan).
            for record in newRecords {
                if let name = record.backupFilename {
                    try? fileManager.removeItem(at: transactionDirectory.appendingPathComponent(name))
                }
            }
            throw error
        }

        do {
            // Solo directorios NUEVOS (los del journal antiguo ya existen).
            for directory in newCreatedDirectories {
                guard let root = roots[directory.bundleID] else {
                    throw PatchEngineError.containerUnavailable(directory.bundleID)
                }
                let target = try targetURL(relativePath: directory.relativePath, containerRoot: root)
                try EngineTargetValidator.validateDirectoryTarget(
                    target,
                    relativePath: directory.relativePath,
                    containerRoot: root
                )
                switch EngineTargetValidator.kind(of: target) {
                case .missing:
                    let parent = target.deletingLastPathComponent()
                    try GrantRetry.withGrant(path: parent.path, writable: true) {
                        do {
                            try fileManager.createDirectory(at: target, withIntermediateDirectories: false)
                        } catch {
                            throw PatchEngineError.writeFailed(
                                "no se pudo crear la carpeta \(directory.relativePath)"
                            )
                        }
                    }
                case .directory:
                    continue
                case .symbolicLink:
                    throw PatchEngineError.symbolicLinkUnsupported(directory.relativePath)
                case .regularFile, .other:
                    throw PatchEngineError.unsafePath
                }
            }

            var rules: [UUID: EnginePatchRule] = [:]
            for package in packages {
                for rule in package.project.rules {
                    rules[rule.id] = rule
                }
            }

            var writtenRecords: [Record] = []
            for record in newRecords {
                guard let rule = rules[record.ruleID],
                      let root = roots[record.bundleID] else {
                    throw PatchEngineError.invalidPackage
                }
                let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
                try EngineTargetValidator.validateFileTarget(
                    target,
                    relativePath: record.relativePath,
                    containerRoot: root,
                    allowMissingParents: true
                )
                let parent = target.deletingLastPathComponent()
                do {
                    try GrantRetry.withGrant(path: parent.path, writable: true) {
                        try SafeFileWriter.write(rule.replacementData, to: target)
                    }
                } catch {
                    writtenRecords.append(record)
                    throw error
                }
                let attributes = try? fileManager.attributesOfItem(atPath: target.path)
                let size = (attributes?[.size] as? NSNumber)?.int64Value
                guard size == Int64(rule.replacementData.count) else {
                    writtenRecords.append(record)
                    throw PatchEngineError.writeFailed(
                        "el tamaño escrito no coincide en \(record.relativePath)"
                    )
                }
                writtenRecords.append(record)
            }

            // Solo se verifican y actualizan mtime de los registros NUEVOS.
            let newRuleIDs = Set(newRecords.map(\.ruleID))
            for index in journal.records.indices where newRuleIDs.contains(journal.records[index].ruleID) {
                let record = journal.records[index]
                guard let root = roots[record.bundleID] else {
                    throw PatchEngineError.invalidPackage
                }
                let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
                guard try SafeFileWriter.sha256File(at: target) == record.replacementSHA256 else {
                    throw PatchEngineError.writeFailed(
                        "la verificación final falló en \(record.relativePath)"
                    )
                }
                if let attrs = try? fileManager.attributesOfItem(atPath: target.path),
                   let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 {
                    journal.records[index].writtenMTime = mtime
                }
            }
            // Status sigue en `active`: solo se persisten los mtime nuevos.
            try writeJournal(journal)
        } catch {
            // Rollback de los destinos NUEVOS (restaurar el original sobre un
            // destino intacto es inocuo: mismos bytes). Si la reversión se
            // verifica, se quitan los registros nuevos del journal y la sesión
            // vuelve a ser la anterior (solo los paquetes previos, `active`).
            // Si no, el journal conserva los nuevos para DESACTIVAR/forzar.
            let rolledBack = rollbackActivation(
                records: newRecords,
                roots: roots,
                transactionDirectory: transactionDirectory,
                createdDirectories: newCreatedDirectories
            )
            if rolledBack {
                let newRuleIDs = Set(newRecords.map(\.ruleID))
                let newPackageIDs = Set(newIDs)
                let newDirKeys = Set(newCreatedDirectories.map { $0.bundleID + "\u{0}" + $0.relativePath })
                journal.packageIDs.removeAll { newPackageIDs.contains($0) }
                journal.records.removeAll { newRuleIDs.contains($0.ruleID) }
                journal.createdDirectories.removeAll {
                    newDirKeys.contains($0.bundleID + "\u{0}" + $0.relativePath)
                }
                for bundleID in fingerprints.keys
                where !journal.records.contains(where: { $0.bundleID == bundleID })
                    && !journal.createdDirectories.contains(where: { $0.bundleID == bundleID }) {
                    journal.containerFingerprints.removeValue(forKey: bundleID)
                }
                do {
                    try writeJournal(journal)
                } catch {
                    // El journal de newRecords sigue en disco: force-deactivate.
                }
            }
            throw error
        }
    }

    // MARK: - inspectRestore

    /// Clasifica el estado actual de cada destino sin tocar nada. Falla cerrado
    /// ante journal corrupto, contenedor cambiado o backup daÃ±ado.
    func inspectRestore() throws -> PatchRestoreInspection {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard fileManager.fileExists(atPath: journalURL.path) else {
            return PatchRestoreInspection(changedTargets: [])
        }
        guard let data = try? Data(contentsOf: journalURL),
              let journal = try? decodeJournal(data) else {
            throw PatchEngineError.journalCorrupt
        }
        switch journal.status {
        case .restored, .rolledBack:
            return PatchRestoreInspection(changedTargets: [])
        case .prepared, .applying, .active, .restoring:
            break
        }

        let resolvedRoots = try resolveRoots(journal)
        let roots = resolvedRoots.roots
        defer {
            for handle in resolvedRoots.leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }
        let resolved = try resolveRecords(
            journal.records,
            transactionDirectory: transactionDirectory(for: journal),
            roots: roots,
            allowMissingParents: journal.status == .prepared,
            verifyBackups: true
        )
        return PatchRestoreInspection(changedTargets: try changedTargets(in: resolved))
    }

    // MARK: - restore

    /// RestauraciÃ³n fail-closed: si algÃºn destino cambiÃ³ desde la activaciÃ³n,
    /// lanza `restoreTargetsChanged` y no toca nada.
    func restore() throws {
        try restore(allowChangedTargets: false)
    }

    /// `allowChangedTargets: true` restaura igualmente (pierde los cambios
    /// externos del juego) y deja el estado previo en `.recovery-<uuid>`.
    func restore(allowChangedTargets: Bool) throws {
        stateLock.lock()
        defer { stateLock.unlock() }
        try restoreLocked(allowChangedTargets: allowChangedTargets)
    }

    // MARK: - recoverIfNeeded

    /// Al arrancar: reanuda una restauraciÃ³n a medias o descarta una
    /// preparaciÃ³n que demostrablemente no escribiÃ³ nada. Nunca borra backups
    /// de un estado dudoso: en ese caso rellena `lastRecoveryReport`.
    ///
    /// Las comprobaciones del estado `prepared` se hacen **con root grants**
    /// (B-2); si no, en worse_query el `lstat` se deniega y el motor quedarÃ­a
    /// bloqueado sin poder limpiar la preparaciÃ³n.
    @discardableResult
    func recoverIfNeeded() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        lastRecoveryReport = nil

        guard fileManager.fileExists(atPath: journalURL.path) else {
            // Sin journal ninguna carpeta de Backups tiene dueÃ±o (crash entre
            // crear la carpeta de la transacciÃ³n y publicar el journal).
            removeOrphanTransactions(keeping: nil)
            return lastRecoveryReport != nil
        }
        guard let data = try? Data(contentsOf: journalURL) else {
            lastRecoveryReport = "No se pudo leer el registro del motor; no se ha borrado nada."
            return false
        }
        let journal: Journal
        do {
            journal = try decodeJournal(data)
        } catch PatchEngineError.journalUnsupportedVersion(let version) {
            lastRecoveryReport = "El registro del motor es de una versiÃ³n mÃ¡s nueva (v\(version)). Actualiza JARVIS: no se ha tocado nada."
            return false
        } catch {
            lastRecoveryReport = "El registro del motor estÃ¡ daÃ±ado. No se ha borrado ninguna copia; abre DiagnÃ³stico para archivar el registro o vuelve a preparar el paquete."
            return false
        }

        // Transacciones huÃ©rfanas: carpetas de Backups que este journal no
        // referencia (p. ej. crash entre crear la carpeta y publicar el journal).
        removeOrphanTransactions(keeping: journal.transactionID)

        switch journal.status {
        case .restored, .rolledBack:
            removeTransaction(journal)
            lastRecoveryReport = "Se limpiÃ³ un registro de parches que ya estaba cerrado."
            return true
        case .prepared:
            // B-1: `wroteTargets == false` garantiza cero escrituras (la marca
            // se persiste ANTES del primer write). No hace falta heurÃ­stico.
            if journal.wroteTargets == false {
                removeTransaction(journal)
                lastRecoveryReport = "Se descartÃ³ una preparaciÃ³n que no habÃ­a escrito nada en el juego."
                return true
            }
            switch journalHasNoWrites(journal) {
            case .some(true):
                removeTransaction(journal)
                lastRecoveryReport = "Se descartÃ³ una preparaciÃ³n que no habÃ­a escrito nada en el juego."
                return true
            case .some(false):
                return recoverWritten(journal, context: "preparaciÃ³n pendiente")
            case .none:
                lastRecoveryReport = "No se pudo comprobar la preparaciÃ³n pendiente; no se ha borrado nada y las copias siguen guardadas."
                return false
            }
        case .applying, .active, .restoring:
            return recoverWritten(journal, context: "sesiÃ³n de parches anterior")
        }
    }

    // MARK: - discardPrepared

    /// Descarta una preparaciÃ³n SIN tocar el juego. Devuelve `true` solo si el
    /// journal quedÃ³ limpio/archivado; si hay cualquier indicio de escritura (o
    /// la versiÃ³n es desconocida) no borra nada y lo informa en
    /// `lastRecoveryReport` (A-3).
    @discardableResult
    func discardPrepared() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return discardPreparedLocked(context: "descartar")
    }

    private func discardPreparedLocked(context: String) -> Bool {
        guard fileManager.fileExists(atPath: journalURL.path) else { return true }
        guard let data = try? Data(contentsOf: journalURL) else {
            lastRecoveryReport = "No se pudo leer el registro del motor; no se ha borrado nada."
            return false
        }
        let journal: Journal
        do {
            journal = try decodeJournal(data)
        } catch PatchEngineError.journalUnsupportedVersion(let version) {
            lastRecoveryReport = "El registro es de una versiÃ³n mÃ¡s nueva (v\(version)); actualiza la app. No se ha borrado nada."
            return false
        } catch {
            // Journal corrupto: se archiva con sus backups (nunca se borra).
            archiveCurrentJournal()
            guard !fileManager.fileExists(atPath: journalURL.path) else {
                if lastRecoveryReport == nil {
                    lastRecoveryReport = "El registro estÃ¡ daÃ±ado y no se pudo archivar; no se ha borrado nada."
                }
                return false
            }
            lastRecoveryReport = "El registro estaba daÃ±ado: se archivÃ³ con sus copias, sin borrar nada."
            return true
        }
        switch journal.status {
        case .restored, .rolledBack:
            return finishRemoval(journal)
        case .prepared:
            if journal.wroteTargets == false {
                return finishRemoval(journal)
            }
            // Solo para journals legacy (sin `wroteTargets`) se usa el heurÃ­stico.
            if journal.wroteTargets == nil, journalHasNoWrites(journal) == .some(true) {
                return finishRemoval(journal)
            }
            lastRecoveryReport = "No se descartÃ³ la preparaciÃ³n porque pudo haber escrituras (\(context)). Usa DESACTIVAR, Â«Forzar restauraciÃ³nÂ» o DiagnÃ³stico â†’ Â«Archivar registro del motorÂ»."
            return false
        case .applying, .active, .restoring:
            lastRecoveryReport = "No se descartÃ³ la sesiÃ³n porque hay escrituras en el juego. Usa DESACTIVAR, Â«Forzar restauraciÃ³nÂ» o DiagnÃ³stico â†’ Â«Archivar registro del motorÂ»."
            return false
        }
    }

    /// Borra la transacciÃ³n y comprueba que el journal desapareciÃ³ de verdad
    /// (A-3: `discardPrepared` no debe devolver Ã©xito si sigue bloqueando).
    private func finishRemoval(_ journal: Journal) -> Bool {
        removeTransaction(journal)
        guard !fileManager.fileExists(atPath: journalURL.path) else {
            if lastRecoveryReport == nil {
                lastRecoveryReport = "No se pudo borrar el registro del motor; sigue en su sitio y no se ha tocado el juego."
            }
            return false
        }
        return true
    }

    // MARK: - Archivado de emergencia

    /// Mueve el journal (y sus backups) a `OyeSiriEngine/Archived/<timestamp>/`
    /// sin borrar nada. Es la salida explÃ­cita cuando restore no puede completar
    /// (A-4): el juego queda en un estado conocido y las copias se conservan
    /// para inspecciÃ³n manual, pero el motor deja de bloquearse.
    func archiveCorruptJournal() {
        stateLock.lock()
        defer { stateLock.unlock() }
        archiveCurrentJournal()
    }

    /// Alias explÃ­cito para la UI de recuperaciÃ³n (mismo comportamiento).
    func archiveJournalForRecovery() {
        stateLock.lock()
        defer { stateLock.unlock() }
        archiveCurrentJournal()
    }

    // MARK: - Flujo de restauraciÃ³n interno

    private func restoreLocked(allowChangedTargets: Bool) throws {
        guard fileManager.fileExists(atPath: journalURL.path) else { return }
        guard let raw = try? Data(contentsOf: journalURL),
              var journal = try? decodeJournal(raw) else {
            throw PatchEngineError.journalCorrupt
        }
        let transactionDirectory = self.transactionDirectory(for: journal)

        switch journal.status {
        case .restored, .rolledBack:
            removeTransaction(journal)
            return
        case .prepared, .applying, .active, .restoring:
            break
        }

        let resolvedRoots = try resolveRoots(journal)
        let roots = resolvedRoots.roots
        defer {
            for handle in resolvedRoots.leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }

        let resolved = try resolveRecords(
            journal.records,
            transactionDirectory: transactionDirectory,
            roots: roots,
            allowMissingParents: journal.status == .prepared,
            verifyBackups: true
        )
        let changes = try changedTargets(in: resolved)
        if !changes.isEmpty, !allowChangedTargets {
            throw PatchEngineError.restoreTargetsChanged(changes.map(\.displayPath))
        }

        // Snapshot del estado actual ANTES de tocar ningÃºn destino: si algo
        // falla, se puede volver al estado previo sin perder datos.
        let recoveryDirectory = transactionDirectory
            .appendingPathComponent(".recovery-\(UUID().uuidString)", isDirectory: true)
        // Ruta rapida (DESACTIVAR normal): el restore es idempotente y los
        // backups + journal permiten reintentar, asi que no se copia el estado
        // actual (snapshot) para no duplicar la E/S de todos los archivos.
        // En "Forzar desactivación" (allowChangedTargets) si se conserva.
        let snapshots: [CurrentSnapshot]
        if allowChangedTargets {
            snapshots = try makeSnapshots(
                resolved: resolved,
                roots: roots,
                recoveryDirectory: recoveryDirectory
            )
        } else {
            snapshots = []
        }

        do {
            journal.status = .restoring
            try writeJournal(journal)
        } catch {
            try? fileManager.removeItem(at: recoveryDirectory)
            throw PatchEngineError.restoreFailed(
                "no se pudo escribir el registro de restauraciÃ³n; no se ha tocado ningÃºn archivo"
            )
        }

        do {
            for item in resolved.reversed() {
                guard let root = roots[item.record.bundleID] else {
                    throw PatchEngineError.containerUnavailable(item.record.bundleID)
                }
                try restoreRecord(
                    item,
                    transactionDirectory: transactionDirectory,
                    containerRoot: root
                )
            }
        } catch {
            let failure = error
            let recovered = recoverSnapshots(snapshots)
            if !recovered {
                lastRecoveryReport = "La restauraciÃ³n fallÃ³ y no se pudo volver al estado previo. No se ha borrado nada: las copias y el snapshot estÃ¡n en el registro del motor."
            } else {
                try? fileManager.removeItem(at: recoveryDirectory)
            }
            // Se conserva journal + backups (status restoring) para reintentar.
            journal.status = .restoring
            if !writeJournalRetrying(journal) {
                lastRecoveryReport = "No se pudo actualizar el registro tras el fallo de restauraciÃ³n; el siguiente arranque lo reintentarÃ¡."
            }
            throw PatchEngineError.restoreFailed(
                "no se pudieron restaurar todos los originales. Las copias se conservan para reintentar. Detalle: \((failure as? LocalizedError)?.errorDescription ?? "error de E/S")"
            )
        }

        // M-3: todas las escrituras estÃ¡n verificadas. Un fallo al publicar
        // `.restored` NO debe revertir un restore correcto: se reintenta una vez
        // y, si persiste, se conserva `.restoring` (idempotente al arrancar).
        journal.status = .restored
        if !writeJournalRetrying(journal) {
            journal.status = .restoring
            _ = writeJournalRetrying(journal)
            lastRecoveryReport = "Los originales se restauraron y verificaron, pero no se pudo guardar el estado final; se reintentarÃ¡ en el prÃ³ximo arranque."
            throw PatchEngineError.restoreFailed(
                "los originales ya estÃ¡n restaurados y verificados, pero no se pudo guardar el registro del motor (se reintentarÃ¡ al arrancar)"
            )
        }

        // Solo ahora que todo verificÃ³: carpetas creadas (si siguen vacÃ­as),
        // backups y journal.
        lastRestoreReport = makeRestoreReport(
            resolved: resolved,
            transactionDirectory: transactionDirectory
        )
        removeEmptyCreatedDirectories(journal.createdDirectories, roots: roots, quiet: false)
        removeTransaction(journal)
    }

    private func restoreRecord(
        _ item: ResolvedRecord,
        transactionDirectory: URL,
        containerRoot: URL
    ) throws {
        if item.record.originalExisted {
            guard let backupFilename = item.record.backupFilename,
                  let expected = item.record.originalSHA256 else {
                throw PatchEngineError.restoreFailed(
                    "falta la copia de seguridad de \(item.record.relativePath)"
                )
            }
            let backupURL = transactionDirectory.appendingPathComponent(backupFilename)
            guard let data = try? Data(contentsOf: backupURL, options: .mappedIfSafe),
                  SafeFileWriter.sha256(data) == expected else {
                throw PatchEngineError.restoreFailed(
                    "la copia de seguridad de \(item.record.relativePath) no coincide"
                )
            }
            // M-9/A-4: el juego pudo borrar la jerarquÃ­a; se recrea pidiendo el
            // grant del ancestro existente mÃ¡s cercano y validando cada nivel.
            try ensureParentDirectories(
                for: item.target,
                relativePath: item.record.relativePath,
                containerRoot: containerRoot
            )
            let parent = item.target.deletingLastPathComponent()
            try GrantRetry.withGrant(path: parent.path, writable: true) {
                try SafeFileWriter.write(data, to: item.target)
            }
            guard try SafeFileWriter.sha256File(at: item.target) == expected else {
                throw PatchEngineError.restoreFailed(
                    "la verificaciÃ³n de \(item.record.relativePath) fallÃ³ tras restaurar"
                )
            }
        } else {
            if EngineTargetValidator.kind(of: item.target) != .missing {
                let parent = item.target.deletingLastPathComponent()
                try GrantRetry.withGrant(path: parent.path, writable: true) {
                    try fileManager.removeItem(at: item.target)
                }
                guard EngineTargetValidator.kind(of: item.target) == .missing else {
                    throw PatchEngineError.restoreFailed(
                        "no se pudo eliminar \(item.record.relativePath)"
                    )
                }
            }
        }
    }

    /// M-9: garantiza que existe el Ã¡rbol del padre del destino. Recrea los
    /// niveles que falten pidiendo el grant del **ancestro existente mÃ¡s
    /// cercano** (el grant del padre directo fallarÃ­a si no existe) y valida
    /// que los niveles existentes sean directorios reales (sin symlink).
    private func ensureParentDirectories(
        for target: URL,
        relativePath: String,
        containerRoot: URL
    ) throws {
        let components = relativePath.split(separator: "/").map(String.init)
        guard components.count > 1 else { return }
        let parentComponents = Array(components.dropLast())

        var cursor = PatchPathValidator.canonicalFileURL(containerRoot)
        var missingIndex: Int?
        for (index, component) in parentComponents.enumerated() {
            cursor.appendPathComponent(component, isDirectory: true)
            switch EngineTargetValidator.kind(of: cursor) {
            case .directory:
                continue
            case .missing:
                missingIndex = index
            case .symbolicLink:
                throw PatchEngineError.symbolicLinkUnsupported(relativePath)
            case .regularFile, .other:
                throw PatchEngineError.unsafePath
            }
            if missingIndex != nil { break }
        }
        guard let start = missingIndex else { return }

        var current = PatchPathValidator.canonicalFileURL(containerRoot)
        for index in 0..<start {
            current.appendPathComponent(parentComponents[index], isDirectory: true)
        }
        for index in start..<parentComponents.count {
            let component = parentComponents[index]
            let parentPath = current.path
            let next = current.appendingPathComponent(component, isDirectory: true)
            try GrantRetry.withGrant(path: parentPath, writable: true) {
                do {
                    try fileManager.createDirectory(at: next, withIntermediateDirectories: false)
                } catch {
                    throw PatchEngineError.writeFailed(
                        "no se pudo recrear la carpeta \(component) al restaurar"
                    )
                }
            }
            current = next
        }
    }

    // MARK: - Snapshot de recuperaciÃ³n del restore

    private func makeSnapshots(
        resolved: [ResolvedRecord],
        roots: [String: URL],
        recoveryDirectory: URL
    ) throws -> [CurrentSnapshot] {
        do {
            try fileManager.createDirectory(at: recoveryDirectory, withIntermediateDirectories: false)
        } catch {
            throw PatchEngineError.restoreFailed(
                "no se pudo crear la copia de seguridad del estado actual"
            )
        }
        var snapshots: [CurrentSnapshot] = []
        do {
            for (index, item) in resolved.enumerated() {
                guard let root = roots[item.record.bundleID] else {
                    throw PatchEngineError.containerUnavailable(item.record.bundleID)
                }
                switch EngineTargetValidator.kind(of: item.target) {
                case .missing:
                    snapshots.append(
                        CurrentSnapshot(
                            target: item.target,
                            existed: false,
                            snapshotURL: nil,
                            relativePath: item.record.relativePath,
                            containerRoot: root
                        )
                    )
                case .regularFile:
                    let snapshotURL = recoveryDirectory
                        .appendingPathComponent("\(index).current")
                    try fileManager.copyItem(at: item.target, to: snapshotURL)
                    let currentDigest = try SafeFileWriter.sha256File(at: item.target)
                    let copyDigest = try SafeFileWriter.sha256File(at: snapshotURL)
                    guard currentDigest == copyDigest else {
                        throw PatchEngineError.restoreFailed(
                            "no se pudo copiar el estado actual de \(item.record.relativePath)"
                        )
                    }
                    snapshots.append(
                        CurrentSnapshot(
                            target: item.target,
                            existed: true,
                            snapshotURL: snapshotURL,
                            relativePath: item.record.relativePath,
                            containerRoot: root
                        )
                    )
                case .symbolicLink:
                    throw PatchEngineError.symbolicLinkUnsupported(item.record.relativePath)
                case .directory, .other:
                    throw PatchEngineError.restoreFailed(
                        "el destino \(item.record.relativePath) no es un archivo regular"
                    )
                }
            }
        } catch {
            try? fileManager.removeItem(at: recoveryDirectory)
            if let engineError = error as? PatchEngineError { throw engineError }
            throw PatchEngineError.restoreFailed(
                "no se pudo copiar el estado actual antes de restaurar"
            )
        }
        return snapshots
    }

    private func recoverSnapshots(_ snapshots: [CurrentSnapshot]) -> Bool {
        var recovered = true
        for snapshot in snapshots.reversed() {
            if snapshot.existed {
                guard let snapshotURL = snapshot.snapshotURL,
                      let data = try? Data(contentsOf: snapshotURL, options: .mappedIfSafe) else {
                    recovered = false
                    continue
                }
                do {
                    try ensureParentDirectories(
                        for: snapshot.target,
                        relativePath: snapshot.relativePath,
                        containerRoot: snapshot.containerRoot
                    )
                    let parent = snapshot.target.deletingLastPathComponent()
                    try GrantRetry.withGrant(path: parent.path, writable: true) {
                        try SafeFileWriter.write(data, to: snapshot.target)
                    }
                } catch {
                    recovered = false
                }
            } else if EngineTargetValidator.kind(of: snapshot.target) != .missing {
                do {
                    let parent = snapshot.target.deletingLastPathComponent()
                    try GrantRetry.withGrant(path: parent.path, writable: true) {
                        try fileManager.removeItem(at: snapshot.target)
                    }
                } catch {
                    recovered = false
                }
            }
        }
        return recovered
    }

    // MARK: - RecuperaciÃ³n por estado

    /// `true` si todos los destinos estÃ¡n demostrablemente sin escribir
    /// (coinciden con el original o siguen sin existir donde no existÃ­an).
    /// `nil` si no se pudo comprobar.
    ///
    /// B-2: las comprobaciones se hacen **con root grants**; sin ellos, en
    /// worse_query el `lstat` se deniega y el motor nunca podrÃ­a limpiar.
    private func journalHasNoWrites(_ journal: Journal) -> Bool? {
        do {
            return try withRootLeases(for: journal) { roots -> Bool? in
                guard let resolved = try? resolveRecords(
                    journal.records,
                    transactionDirectory: transactionDirectory(for: journal),
                    roots: roots,
                    allowMissingParents: true,
                    verifyBackups: false
                ) else {
                    return nil
                }
                for item in resolved {
                    switch EngineTargetValidator.kind(of: item.target) {
                    case .missing:
                        if item.record.originalExisted { return false }
                    case .regularFile:
                        guard let current = try? SafeFileWriter.sha256File(at: item.target) else {
                            return nil
                        }
                        if current != item.record.originalSHA256 { return false }
                    case .symbolicLink, .directory, .other:
                        return false
                    }
                }
                return true
            }
        } catch {
            return nil
        }
    }

    private func recoverWritten(_ journal: Journal, context: String) -> Bool {
        do {
            try restoreLocked(allowChangedTargets: false)
            lastRecoveryReport = "Se restauraron los originales de una \(context)."
            return true
        } catch {
            let engineError = error as? PatchEngineError
            if let engineError, case .restoreTargetsChanged = engineError,
               canForceRestore(journal) {
                do {
                    try restoreLocked(allowChangedTargets: true)
                    lastRecoveryReport = "Se restauraron los originales de una \(context); se descartaron cambios del juego en los archivos parcheados."
                    return true
                } catch {
                    lastRecoveryReport = recoveryFailureMessage(error)
                    return false
                }
            }
            lastRecoveryReport = recoveryFailureMessage(error)
            return false
        }
    }

    /// Solo se fuerza la restauraciÃ³n si TODOS los destinos son legibles como
    /// archivo regular (o no existen): nunca se deja el juego a medias.
    /// B-2: con root grants, igual que la inspecciÃ³n.
    private func canForceRestore(_ journal: Journal) -> Bool {
        do {
            return try withRootLeases(for: journal) { roots -> Bool in
                for record in journal.records {
                    guard let root = roots[record.bundleID],
                          let target = try? targetURL(
                            relativePath: record.relativePath,
                            containerRoot: root
                          ) else {
                        return false
                    }
                    switch EngineTargetValidator.kind(of: target) {
                    case .missing:
                        if record.originalExisted, record.backupFilename == nil { return false }
                    case .regularFile:
                        if (try? SafeFileWriter.sha256File(at: target)) == nil { return false }
                    case .symbolicLink, .directory, .other:
                        return false
                    }
                }
                return true
            }
        } catch {
            return false
        }
    }

    private func recoveryFailureMessage(_ error: Error) -> String {
        let detail = (error as? LocalizedError)?.errorDescription ?? "error desconocido"
        return "La recuperaciÃ³n automÃ¡tica no pudo completarse: \(detail) Las copias de seguridad siguen guardadas."
    }

    // MARK: - Plan de prepare

    private func planDirectories(
        packages: [PreparedPatchPackage],
        roots: [String: URL]
    ) throws -> [PlannedDirectory] {
        var requested: [String: DirectoryKey] = [:]
        for package in packages {
            for directory in package.project.directories {
                let bundleID = try canonicalBundle(directory.bundleID)
                let relativePath = try canonicalRelativePath(directory.relativePath)
                requested[bundleID + "\u{0}" + relativePath] = DirectoryKey(
                    bundleID: bundleID,
                    relativePath: relativePath
                )
            }
            for rule in package.project.rules {
                let bundleID = try canonicalBundle(rule.bundleID)
                let relativePath = try canonicalRelativePath(rule.relativePath)
                let components = relativePath.split(separator: "/").map(String.init)
                guard components.count > 1 else { continue }
                for count in 1..<components.count {
                    let ancestor = components.prefix(count).joined(separator: "/")
                    requested[bundleID + "\u{0}" + ancestor] = DirectoryKey(
                        bundleID: bundleID,
                        relativePath: ancestor
                    )
                }
            }
        }

        let ordered = requested.values.sorted { lhs, rhs in
            let leftDepth = lhs.relativePath.filter { $0 == "/" }.count
            let rightDepth = rhs.relativePath.filter { $0 == "/" }.count
            if leftDepth != rightDepth { return leftDepth < rightDepth }
            if lhs.bundleID != rhs.bundleID { return lhs.bundleID < rhs.bundleID }
            return lhs.relativePath < rhs.relativePath
        }

        var planned: [PlannedDirectory] = []
        for item in ordered {
            guard let root = roots[item.bundleID] else {
                throw PatchEngineError.containerUnavailable(item.bundleID)
            }
            let target = try targetURL(relativePath: item.relativePath, containerRoot: root)
            try EngineTargetValidator.validateDirectoryTarget(
                target,
                relativePath: item.relativePath,
                containerRoot: root
            )
            planned.append(
                PlannedDirectory(
                    bundleID: item.bundleID,
                    relativePath: item.relativePath,
                    target: target,
                    existed: EngineTargetValidator.kind(of: target) == .directory
                )
            )
        }
        return planned
    }

    private func planRules(
        packages: [PreparedPatchPackage],
        roots: [String: URL],
        directoryPaths: Set<String>
    ) throws -> [PlannedRule] {
        var planned: [PlannedRule] = []
        var targetPaths = Set<String>()
        var logicalKeys = Set<String>()
        var ruleIDs = Set<UUID>()
        for package in packages {
            for rule in package.project.rules {
                let bundleID = try canonicalBundle(rule.bundleID)
                let relativePath = try canonicalRelativePath(rule.relativePath)
                guard let root = roots[bundleID] else {
                    throw PatchEngineError.containerUnavailable(bundleID)
                }
                let target = try targetURL(relativePath: relativePath, containerRoot: root)
                let display = displayPath(bundleID: bundleID, relativePath: relativePath)
                guard ruleIDs.insert(rule.id).inserted else {
                    throw PatchEngineError.invalidPackage
                }
                guard targetPaths.insert(target.path).inserted,
                      logicalKeys.insert(bundleID + "\u{0}" + relativePath).inserted else {
                    throw PatchEngineError.duplicateTarget(display)
                }
                guard !directoryPaths.contains(target.path) else {
                    throw PatchEngineError.duplicateTarget(display)
                }
                try EngineTargetValidator.validateFileTarget(
                    target,
                    relativePath: relativePath,
                    containerRoot: root,
                    allowMissingParents: true
                )
                // Un shaders.* inexistente NO se crea: el juego solo carga el
                // bundle de su versión (Free Fire lo renombra en cada update).
                // Crearlo sería inerte (activación "exitosa" sin efecto en el
                // juego), así que se aborta con un mensaje accionable.
                if relativePath.contains("/gameassetbundles/shaders."),
                   EngineTargetValidator.kind(of: target) != .regularFile {
                    throw PatchEngineError.shaderTargetMissing(display)
                }
                planned.append(
                    PlannedRule(
                        rule: rule,
                        bundleID: bundleID,
                        relativePath: relativePath,
                        target: target
                    )
                )
            }
        }
        return planned
    }

    private func makeRecord(
        _ planned: PlannedRule,
        transactionDirectory: URL,
        fingerprints: [String: String]
    ) throws -> Record {
        let kind = EngineTargetValidator.kind(of: planned.target)
        let existed: Bool
        switch kind {
        case .missing:
            existed = false
        case .regularFile:
            existed = true
        case .symbolicLink:
            throw PatchEngineError.symbolicLinkUnsupported(planned.relativePath)
        case .directory:
            throw PatchEngineError.unsafePath
        case .other:
            throw PatchEngineError.targetNotRegularFile(planned.relativePath)
        }

        var backupFilename: String?
        var originalSHA: String?
        var originalSize: Int64?
        var originalMTime: Double?
        if existed {
            // Peso y mtime del original ANTES de copiar: alimentan la paridad de
            // pesos del journal v4 y el fast-path de drift/restore con un stat.
            if let attrs = try? fileManager.attributesOfItem(atPath: planned.target.path) {
                originalSize = (attrs[.size] as? NSNumber)?.int64Value
                originalMTime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970
            }
            let name = "\(planned.rule.id.uuidString).bak"
            let backupURL = transactionDirectory.appendingPathComponent(name)
            do {
                try fileManager.copyItem(at: planned.target, to: backupURL)
            } catch {
                throw PatchEngineError.writeFailed(
                    "no se pudo copiar el original de \(planned.relativePath)"
                )
            }
            let backupDigest = try SafeFileWriter.sha256File(at: backupURL)
            let originalDigest = try SafeFileWriter.sha256File(at: planned.target)
            guard backupDigest == originalDigest else {
                throw PatchEngineError.writeFailed(
                    "la copia de seguridad de \(planned.relativePath) no coincide con el original"
                )
            }
            // M-2: el backup debe ser durable antes de publicar el journal.
            guard fsyncFile(at: backupURL) else {
                throw PatchEngineError.writeFailed(
                    "no se pudo sincronizar la copia de seguridad de \(planned.relativePath)"
                )
            }
            backupFilename = name
            originalSHA = backupDigest
            // La copia quedÃ³ verificada byte a byte: su peso es el del original
            // (respaldo por si el stat del destino fallÃ³).
            if originalSize == nil,
               let backupAttrs = try? fileManager.attributesOfItem(atPath: backupURL.path) {
                originalSize = (backupAttrs[.size] as? NSNumber)?.int64Value
            }
        }

        return Record(
            ruleID: planned.rule.id,
            bundleID: planned.bundleID,
            relativePath: planned.relativePath,
            originalExisted: existed,
            backupFilename: backupFilename,
            originalSHA256: originalSHA,
            replacementSHA256: SafeFileWriter.sha256(planned.rule.replacementData),
            containerFingerprint: fingerprints[planned.bundleID] ?? "",
            originalSize: originalSize,
            replacementSize: Int64(planned.rule.replacementData.count),
            originalMTime: originalMTime,
            writtenMTime: nil
        )
    }

    // MARK: - Drift / directorios / rollback de activate

    /// P1-6: si un destino ya no es el original que se respaldÃ³, se aborta sin
    /// escribir. TambiÃ©n falla si apareciÃ³ contenido donde no existÃ­a nada.
    ///
    /// Rendimiento (0.9.6): con journal v4, si el peso y el mtime del destino
    /// coinciden con los del original no se lee su contenido (un stat basta);
    /// solo si algo no cuadra (o el journal es v3) se calcula el SHA-256.
    private func verifyNoDrift(journal: Journal, roots: [String: URL]) throws {
        for record in journal.records {
            guard let root = roots[record.bundleID] else {
                throw PatchEngineError.containerUnavailable(record.bundleID)
            }
            let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
            try EngineTargetValidator.validateFileTarget(
                target,
                relativePath: record.relativePath,
                containerRoot: root,
                allowMissingParents: true
            )
            let kind = EngineTargetValidator.kind(of: target)
            let display = displayPath(bundleID: record.bundleID, relativePath: record.relativePath)
            if record.originalExisted {
                guard kind == .regularFile else {
                    throw PatchEngineError.targetChanged(display)
                }
                if metadataMatchesOriginal(record, target: target) { continue }
                if let expected = record.originalSHA256 {
                    let current = try SafeFileWriter.sha256File(at: target)
                    guard current == expected else {
                        throw PatchEngineError.targetChanged(display)
                    }
                }
            } else {
                guard kind == .missing else {
                    throw PatchEngineError.targetChanged(display)
                }
            }
        }
    }

    // MARK: - Fast-path por metadatos (stat sin leer el contenido)

    /// Tolerancia al comparar el mtime guardado (Double) con el de un stat:
    /// el redondeo por JSON es menor; una modificaciÃ³n real desplaza el mtime
    /// mucho mÃ¡s (milisegundos o mÃ¡s).
    private static let metadataTimeTolerance: TimeInterval = 0.000_1

    /// Peso y mtime actuales; `nil` si el stat fallÃ³ (permisos/ausencia).
    private func fileMetadata(at url: URL) -> (size: Int64, mtime: TimeInterval)? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: url.path),
              let size = (attrs[.size] as? NSNumber)?.int64Value,
              let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 else {
            return nil
        }
        return (size, mtime)
    }

    /// `true` si el destino sigue siendo exactamente el original respaldado
    /// (mismo peso y mtime): no se ha tocado y no hace falta leer su contenido.
    /// Devuelve `false` si faltan metadatos (journals v3) o algo difiere; en
    /// ese caso el llamador decide por SHA-256, como siempre.
    private func metadataMatchesOriginal(_ record: Record, target: URL) -> Bool {
        guard let expectedSize = record.originalSize,
              let expectedMTime = record.originalMTime,
              let current = fileMetadata(at: target) else {
            return false
        }
        return current.size == expectedSize
            && abs(current.mtime - expectedMTime) < Self.metadataTimeTolerance
    }

    /// `true` si el destino sigue siendo exactamente lo que el parche escribiÃ³
    /// (activaciÃ³n verificada) o exactamente el original (preparaciÃ³n sin
    /// escrituras). Es el fast-path de `changedTargets`/`inspectRestore`.
    private func metadataMatchesWrittenOrOriginal(_ record: Record, target: URL) -> Bool {
        if metadataMatchesOriginal(record, target: target) { return true }
        guard let expectedSize = record.replacementSize,
              let expectedMTime = record.writtenMTime,
              let current = fileMetadata(at: target) else {
            return false
        }
        return current.size == expectedSize
            && abs(current.mtime - expectedMTime) < Self.metadataTimeTolerance
    }

    private func createMissingDirectories(journal: Journal, roots: [String: URL]) throws {
        for directory in journal.createdDirectories {
            guard let root = roots[directory.bundleID] else {
                throw PatchEngineError.containerUnavailable(directory.bundleID)
            }
            let target = try targetURL(relativePath: directory.relativePath, containerRoot: root)
            try EngineTargetValidator.validateDirectoryTarget(
                target,
                relativePath: directory.relativePath,
                containerRoot: root
            )
            switch EngineTargetValidator.kind(of: target) {
            case .missing:
                let parent = target.deletingLastPathComponent()
                try GrantRetry.withGrant(path: parent.path, writable: true) {
                    do {
                        try fileManager.createDirectory(
                            at: target,
                            withIntermediateDirectories: false
                        )
                    } catch {
                        throw PatchEngineError.writeFailed(
                            "no se pudo crear la carpeta \(directory.relativePath)"
                        )
                    }
                }
            case .directory:
                continue
            case .symbolicLink:
                throw PatchEngineError.symbolicLinkUnsupported(directory.relativePath)
            case .regularFile, .other:
                throw PatchEngineError.unsafePath
            }
        }
    }

    private func rollbackActivation(
        records: [Record],
        roots: [String: URL],
        transactionDirectory: URL,
        createdDirectories: [DirectoryRecord]
    ) -> Bool {
        var verified = true
        for record in records.reversed() {
            guard let root = roots[record.bundleID],
                  let target = try? targetURL(
                    relativePath: record.relativePath,
                    containerRoot: root
                  ) else {
                verified = false
                continue
            }
            let parent = target.deletingLastPathComponent()
            if record.originalExisted {
                guard let backupFilename = record.backupFilename,
                      let data = try? Data(
                        contentsOf: transactionDirectory.appendingPathComponent(backupFilename),
                        options: .mappedIfSafe
                      ),
                      SafeFileWriter.sha256(data) == record.originalSHA256 else {
                    verified = false
                    continue
                }
                do {
                    // M-9: el juego pudo borrar la jerarquÃ­a; se recrea antes.
                    try ensureParentDirectories(
                        for: target,
                        relativePath: record.relativePath,
                        containerRoot: root
                    )
                    let parent = target.deletingLastPathComponent()
                    try GrantRetry.withGrant(path: parent.path, writable: true) {
                        try SafeFileWriter.write(data, to: target)
                    }
                    if try SafeFileWriter.sha256File(at: target) != record.originalSHA256 {
                        verified = false
                    }
                } catch {
                    verified = false
                }
            } else {
                do {
                    if EngineTargetValidator.kind(of: target) != .missing {
                        try GrantRetry.withGrant(path: parent.path, writable: true) {
                            try fileManager.removeItem(at: target)
                        }
                    }
                    if EngineTargetValidator.kind(of: target) != .missing {
                        verified = false
                    }
                } catch {
                    verified = false
                }
            }
        }
        if !removeEmptyCreatedDirectories(createdDirectories, roots: roots, quiet: true) {
            verified = false
        }
        return verified
    }

    /// P0-6: solo elimina carpetas creadas por el parche que siguen **vacÃ­as** y
    /// son directorios reales (nunca `removeItem` recursivo).
    @discardableResult
    private func removeEmptyCreatedDirectories(
        _ directories: [DirectoryRecord],
        roots: [String: URL],
        quiet: Bool
    ) -> Bool {
        var clean = true
        for directory in directories.reversed() {
            guard let root = roots[directory.bundleID],
                  let target = try? targetURL(
                    relativePath: directory.relativePath,
                    containerRoot: root
                  ) else {
                clean = false
                continue
            }
            guard EngineTargetValidator.kind(of: target) == .directory else { continue }
            let contents = (try? fileManager.contentsOfDirectory(atPath: target.path)) ?? []
            guard contents.isEmpty else {
                if !quiet {
                    lastRecoveryReport = "Se conservÃ³ la carpeta \(directory.relativePath) porque el juego aÃ±adiÃ³ archivos."
                }
                continue
            }
            if rmdir(target.path) != 0 {
                clean = false
            }
        }
        return clean
    }

    // MARK: - ResoluciÃ³n de journal

    /// Resuelve los contenedores implicados **y adquiere sus root grants** antes
    /// de calcular/verificar el fingerprint (A-1). El llamador debe liberar
    /// `leases` al terminar la operaciÃ³n.
    private func resolveRoots(
        _ journal: Journal
    ) throws -> (roots: [String: URL], leases: [Int64]) {
        // Solo los bundles que participan en la transacciÃ³n: `containerFingerprints`
        // puede traer bundles declarativos que no se tocan.
        var expectations: [String: Set<String>] = [:]
        for record in journal.records {
            expectations[record.bundleID, default: []].insert(record.containerFingerprint)
        }
        for directory in journal.createdDirectories {
            expectations[directory.bundleID, default: []].insert(directory.containerFingerprint)
        }
        for (bundleID, fingerprint) in journal.containerFingerprints
        where expectations[bundleID] != nil {
            expectations[bundleID, default: []].insert(fingerprint)
        }

        var roots: [String: URL] = [:]
        var leases: [Int64] = []
        do {
            for bundleID in expectations.keys.sorted() {
                let root = try resolveContainer(bundleID)
                leases.append(try acquireRootGrant(root, bundleID: bundleID))
                let current = try containerFingerprint(root, bundleID: bundleID)
                for expected in expectations[bundleID] ?? [] {
                    guard fingerprintMatches(expected: expected, current: current) else {
                        throw PatchEngineError.containerChanged(bundleID)
                    }
                }
                roots[bundleID] = root
            }
        } catch {
            for handle in leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
            throw error
        }
        return (roots, leases)
    }

    /// Ejecuta `body` con los contenedores resueltos y sus root grants vivos
    /// (B-2). Los leases se liberan siempre al salir.
    private func withRootLeases<T>(
        for journal: Journal,
        _ body: ([String: URL]) throws -> T
    ) throws -> T {
        let resolved = try resolveRoots(journal)
        defer {
            for handle in resolved.leases where handle >= 0 {
                ExploitSupport.release(handle)
            }
        }
        return try body(resolved.roots)
    }

    private func makeRestoreReport(
        resolved: [ResolvedRecord],
        transactionDirectory: URL
    ) -> PatchRestoreReport {
        var asset = 0
        var shader = 0
        var bytes: Int64 = 0
        var paths: [String] = []
        for item in resolved {
            let path = item.record.relativePath.lowercased()
            if path.contains("shader") {
                shader += 1
            } else {
                asset += 1
            }
            paths.append(displayPath(bundleID: item.record.bundleID,
                                     relativePath: item.record.relativePath))
            if let backup = item.record.backupFilename {
                let url = transactionDirectory.appendingPathComponent(backup)
                if let size = (try? fileManager.attributesOfItem(atPath: url.path))?[.size] as? NSNumber {
                    bytes += size.int64Value
                }
            }
        }
        return PatchRestoreReport(restoredPaths: paths, assetCount: asset,
                                  shaderCount: shader, bytes: bytes)
    }

    private func resolveRecords(
        _ records: [Record],
        transactionDirectory: URL,
        roots: [String: URL],
        allowMissingParents: Bool,
        verifyBackups: Bool
    ) throws -> [ResolvedRecord] {
        var resolved: [ResolvedRecord] = []
        for record in records {
            guard let root = roots[record.bundleID] else {
                throw PatchEngineError.containerUnavailable(record.bundleID)
            }
            let target = try targetURL(relativePath: record.relativePath, containerRoot: root)
            do {
                try EngineTargetValidator.validateFileTarget(
                    target,
                    relativePath: record.relativePath,
                    containerRoot: root,
                    allowMissingParents: allowMissingParents
                )
            } catch let validationError {
                // A-4: si el destino (o su jerarquÃ­a) ya no existe â€”p. ej. el
                // juego borrÃ³ un directorio planificadoâ€” no se puede validar,
                // pero tampoco se puede escribir: se registra y el catÃ¡logo de
                // cambios decide (`missing`/`restoreTargetsChanged`/forzar/
                // archivar). Con ancestros existentes, el error sigue siendo fatal.
                let kind = EngineTargetValidator.kind(of: target)
                if kind != .missing {
                    throw validationError
                }
            }
            if verifyBackups, record.originalExisted {
                guard let backupFilename = record.backupFilename,
                      record.originalSHA256 != nil else {
                    throw PatchEngineError.restoreFailed(
                        "falta la copia de seguridad de \(record.relativePath)"
                    )
                }
                let backup = transactionDirectory.appendingPathComponent(backupFilename)
                // Pre-vuelo barato: existencia + peso (v4). El SHA-256 completo
                // del backup se verifica UNA sola vez al leerlo para escribirlo
                // (restoreRecord), asÃ­ DESACTIVAR no lee cada copia dos veces.
                var info = stat()
                guard lstat(backup.path, &info) == 0,
                      (info.st_mode & S_IFMT) == S_IFREG else {
                    throw PatchEngineError.restoreFailed(
                        "la copia de seguridad de \(record.relativePath) estÃ¡ daÃ±ada o no existe"
                    )
                }
                if let expectedSize = record.originalSize, Int64(info.st_size) != expectedSize {
                    throw PatchEngineError.restoreFailed(
                        "la copia de seguridad de \(record.relativePath) estÃ¡ daÃ±ada o no existe"
                    )
                }
            }
            resolved.append(ResolvedRecord(record: record, target: target))
        }
        return resolved
    }

    /// ClasificaciÃ³n fail-closed: solo se considera "sin cambios" el destino que
    /// coincide con el replacement o con el original (restore idempotente).
    private func changedTargets(in resolved: [ResolvedRecord]) throws -> [PatchTargetChange] {
        var changes: [PatchTargetChange] = []
        for item in resolved {
            switch EngineTargetValidator.kind(of: item.target) {
            case .missing:
                // Si el archivo no existÃ­a al preparar, "no existe" es el
                // estado restaurado correcto; solo es un cambio si el original
                // existÃ­a y ha desaparecido.
                if item.record.originalExisted {
                    changes.append(
                        PatchTargetChange(
                            bundleID: item.record.bundleID,
                            relativePath: item.record.relativePath,
                            kind: .missing
                        )
                    )
                }
            case .regularFile:
                // Fast-path (journal v4): peso + mtime intactos = sigue siendo
                // el parche o el original sin leer el archivo. Solo si algo no
                // cuadra (o el journal es v3) se calcula el SHA-256.
                if metadataMatchesWrittenOrOriginal(item.record, target: item.target) {
                    continue
                }
                let current = try? SafeFileWriter.sha256File(at: item.target)
                if current == item.record.replacementSHA256 { continue }
                if let original = item.record.originalSHA256, current == original { continue }
                changes.append(
                    PatchTargetChange(
                        bundleID: item.record.bundleID,
                        relativePath: item.record.relativePath,
                        kind: .modified
                    )
                )
            case .symbolicLink, .directory, .other:
                changes.append(
                    PatchTargetChange(
                        bundleID: item.record.bundleID,
                        relativePath: item.record.relativePath,
                        kind: .modified
                    )
                )
            }
        }
        return changes
    }

    // MARK: - Journal: lectura, escritura, migraciÃ³n y archivado

    private func writeJournal(_ journal: Journal) throws {
        // M-1: el journal se firma con un SHA-256 de sus campos crÃ­ticos para
        // detectar corrupciÃ³n/ediciÃ³n. Se recalcula en cada escritura.
        var signed = journal
        signed.integrity = Self.integrityToken(for: signed)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data: Data
        do {
            data = try encoder.encode(signed)
        } catch {
            throw PatchEngineError.writeFailed("no se pudo codificar el registro del motor")
        }
        let root = try engineRoot
        let tmp = root.appendingPathComponent("journal.json.tmp")
        if fileManager.fileExists(atPath: tmp.path) {
            try? fileManager.removeItem(at: tmp)
        }
        do {
            try data.write(to: tmp, options: [])
        } catch {
            throw PatchEngineError.writeFailed("no se pudo escribir el registro del motor")
        }
        do {
            let handle = try FileHandle(forWritingTo: tmp)
            defer { try? handle.close() }
            try handle.synchronize()
        } catch {
            try? fileManager.removeItem(at: tmp)
            throw PatchEngineError.writeFailed("no se pudo sincronizar el registro del motor")
        }
        // PublicaciÃ³n atÃ³mica: el journal anterior nunca queda a medias.
        guard rename(tmp.path, journalURL.path) == 0 else {
            try? fileManager.removeItem(at: tmp)
            throw PatchEngineError.writeFailed("no se pudo publicar el registro del motor")
        }
        syncDirectory(root)
    }

    /// Intenta publicar el journal hasta `attempts` veces sin lanzar; devuelve
    /// `false` y anota el problema en `lastRecoveryReport`. Se usa en los
    /// caminos donde el estado del juego ya estÃ¡ resuelto y no se debe revertir
    /// por un fallo de publicaciÃ³n (M-3/M-8).
    @discardableResult
    private func writeJournalRetrying(_ journal: Journal, attempts: Int = 2) -> Bool {
        var lastError: Error?
        for _ in 0..<max(1, attempts) {
            do {
                try writeJournal(journal)
                return true
            } catch {
                lastError = error
            }
        }
        if let lastError {
            let detail = (lastError as? LocalizedError)?.errorDescription ?? "error de E/S"
            lastRecoveryReport = "No se pudo guardar el registro del motor: \(detail)"
        }
        return false
    }

    /// SHA-256 de los campos crÃ­ticos del journal. Excluye `createdAt` (dato
    /// informativo) para que el token sea determinista tras el round-trip JSON.
    ///
    /// Depende de `schemaVersion`: v3 (y journals migrados de v2) usan la
    /// fÃ³rmula clÃ¡sica; v4 aÃ±ade los campos de peso/mtime de cada registro.
    private static func integrityToken(for journal: Journal) -> String {
        var parts: [String] = []
        parts.append("v\(journal.schemaVersion)")
        parts.append(journal.transactionID.uuidString)
        parts.append(journal.status.rawValue)
        switch journal.wroteTargets {
        case .none: parts.append("wrote=nil")
        case .some(true): parts.append("wrote=true")
        case .some(false): parts.append("wrote=false")
        }
        parts.append(journal.packageIDs.map(\.uuidString).sorted().joined(separator: ","))
        for record in journal.records {
            parts.append(
                [
                    record.ruleID.uuidString,
                    record.bundleID,
                    record.relativePath,
                    record.originalExisted ? "1" : "0",
                    record.backupFilename ?? "",
                    record.originalSHA256 ?? "",
                    record.replacementSHA256,
                    record.containerFingerprint
                ].joined(separator: "\u{0}")
            )
            if journal.schemaVersion >= 4 {
                parts.append(
                    [
                        record.originalSize.map(String.init) ?? "nil",
                        record.replacementSize.map(String.init) ?? "nil",
                        record.originalMTime.map { String($0) } ?? "nil",
                        record.writtenMTime.map { String($0) } ?? "nil"
                    ].joined(separator: "\u{0}")
                )
            }
        }
        for directory in journal.createdDirectories {
            parts.append(
                [
                    directory.bundleID,
                    directory.relativePath,
                    directory.containerFingerprint
                ].joined(separator: "\u{0}")
            )
        }
        for (bundleID, fingerprint) in journal.containerFingerprints.sorted(by: { $0.key < $1.key }) {
            parts.append(bundleID + "=" + fingerprint)
        }
        return SafeFileWriter.sha256(Data(parts.joined(separator: "\u{1}").utf8))
    }

    private struct JournalHeader: Codable {
        let schemaVersion: Int
    }

    /// Lectura estricta (M-1): versiÃ³n 4 exacta con `integrity` verificada,
    /// versiÃ³n 3 se decodifica con los campos nuevos en `nil` (token v3) y se
    /// opera en v4 a partir de ahÃ­, versiÃ³n 2 (o 1) se migra, versiÃ³n futura
    /// lanza `journalUnsupportedVersion` y el resto es `journalCorrupt`.
    private func decodeJournal(_ data: Data) throws -> Journal {
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(JournalHeader.self, from: data) else {
            throw PatchEngineError.journalCorrupt
        }
        if header.schemaVersion == Self.currentSchemaVersion {
            guard let current = try? decoder.decode(Journal.self, from: data) else {
                throw PatchEngineError.journalCorrupt
            }
            if let integrity = current.integrity,
               integrity != Self.integrityToken(for: current) {
                throw PatchEngineError.journalCorrupt
            }
            return current
        }
        if header.schemaVersion == Self.previousSchemaVersion {
            // Journal de JARVIS hasta 0.9.x: mismo formato sin los campos de
            // peso/mtime. Se verifica con la fÃ³rmula v3 (sin esos campos) y se
            // opera en v4; los campos nuevos quedan `nil` = fast-path desactivado
            // (drift/restore se verifican por SHA, como siempre).
            guard let previous = try? decoder.decode(Journal.self, from: data) else {
                throw PatchEngineError.journalCorrupt
            }
            if let integrity = previous.integrity,
               integrity != Self.integrityToken(for: previous) {
                throw PatchEngineError.journalCorrupt
            }
            var upgraded = previous
            upgraded.schemaVersion = Self.currentSchemaVersion
            return upgraded
        }
        if header.schemaVersion == Self.minimumSchemaVersion {
            guard let legacy = try? decoder.decode(LegacyJournal.self, from: data) else {
                throw PatchEngineError.journalCorrupt
            }
            return try migrate(legacy)
        }
        if header.schemaVersion > Self.currentSchemaVersion {
            throw PatchEngineError.journalUnsupportedVersion(header.schemaVersion)
        }
        throw PatchEngineError.journalCorrupt
    }

    /// MigraciÃ³n del journal v2 de JARVIS 0.4.4: conserva backups y estado para
    /// que una sesiÃ³n antigua se pueda restaurar tras actualizar la app.
    /// Un `status` desconocido es corrupciÃ³n (no se asume `prepared`).
    private func migrate(_ legacy: LegacyJournal) throws -> Journal {
        let status: TransactionStatus
        switch legacy.status {
        case "prepared": status = .prepared
        case "applying": status = .applying
        case "active": status = .active
        case "restoring": status = .restoring
        case "restored": status = .restored
        case "rolledBack": status = .rolledBack
        default:
            throw PatchEngineError.journalCorrupt
        }
        let fingerprints = legacy.containerFingerprints ?? [:]
        let records = try legacy.records.map { record -> Record in
            let bundleID = try canonicalBundle(record.bundleID)
            let relativePath = try canonicalRelativePath(record.relativePath)
            return Record(
                ruleID: record.ruleID,
                bundleID: bundleID,
                relativePath: relativePath,
                originalExisted: record.originalExisted,
                backupFilename: record.backupFilename,
                originalSHA256: record.originalSHA256,
                replacementSHA256: record.replacementSHA256,
                containerFingerprint: fingerprints[bundleID] ?? "",
                originalSize: nil,
                replacementSize: nil,
                originalMTime: nil,
                writtenMTime: nil
            )
        }
        let directories = try (legacy.createdDirectories ?? []).map { directory -> DirectoryRecord in
            let bundleID = try canonicalBundle(directory.bundleID)
            let relativePath = try canonicalRelativePath(directory.relativePath)
            return DirectoryRecord(
                bundleID: bundleID,
                relativePath: relativePath,
                containerFingerprint: fingerprints[bundleID] ?? ""
            )
        }
        return Journal(
            schemaVersion: Self.currentSchemaVersion,
            transactionID: legacy.transactionID,
            status: status,
            createdAt: legacy.createdAt,
            packageIDs: legacy.packageIDs,
            records: records,
            createdDirectories: directories,
            containerFingerprints: fingerprints,
            wroteTargets: nil,
            integrity: nil
        )
    }

    /// Un journal cerrado (o daÃ±ado) no debe bloquear el motor para siempre:
    /// se archiva completo, sin borrar backups. Una versiÃ³n futura NO se toca.
    private func clearClosedOrCorruptJournalIfNeeded() throws {
        guard fileManager.fileExists(atPath: journalURL.path) else { return }
        guard let data = try? Data(contentsOf: journalURL) else {
            archiveCurrentJournal()
            return
        }
        let journal: Journal
        do {
            journal = try decodeJournal(data)
        } catch PatchEngineError.journalUnsupportedVersion(let version) {
            throw PatchEngineError.journalUnsupportedVersion(version)
        } catch {
            archiveCurrentJournal()
            return
        }
        switch journal.status {
        case .restored, .rolledBack:
            archiveJournal(journal)
        case .prepared, .applying, .active, .restoring:
            throw PatchEngineError.alreadyActive
        }
    }

    private func archiveJournal(_ journal: Journal) {
        let destination = archivedRoot.appendingPathComponent(Self.archiveTimestamp(), isDirectory: true)
        do {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        } catch {
            lastRecoveryReport = "No se pudo crear la carpeta de archivado; el registro sigue intacto y no se ha borrado nada."
            return
        }
        var movedSomething = false
        let transactionDirectory = self.transactionDirectory(for: journal)
        if fileManager.fileExists(atPath: transactionDirectory.path) {
            do {
                try fileManager.moveItem(
                    at: transactionDirectory,
                    to: destination.appendingPathComponent(
                        journal.transactionID.uuidString,
                        isDirectory: true
                    )
                )
                movedSomething = true
            } catch {
                lastRecoveryReport = "No se pudieron mover las copias al archivo; siguen en su sitio y no se ha borrado nada."
            }
        }
        if fileManager.fileExists(atPath: journalURL.path) {
            do {
                try fileManager.moveItem(
                    at: journalURL,
                    to: destination.appendingPathComponent(Self.journalFilename)
                )
                movedSomething = true
            } catch {
                lastRecoveryReport = "No se pudo archivar el registro; sigue en su sitio y no se ha borrado nada."
            }
        }
        if movedSomething, lastRecoveryReport == nil {
            lastRecoveryReport = "Registro del motor archivado en Archived/\(destination.lastPathComponent) (no se ha borrado nada)."
        }
    }

    private func archiveCurrentJournal() {
        let destination = archivedRoot.appendingPathComponent(Self.archiveTimestamp(), isDirectory: true)
        do {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        } catch {
            lastRecoveryReport = "No se pudo crear la carpeta de archivado; el registro sigue intacto y no se ha borrado nada."
            return
        }
        var knownTransactionID: UUID?
        if let data = try? Data(contentsOf: journalURL),
           let journal = try? decodeJournal(data) {
            knownTransactionID = journal.transactionID
        }
        var movedSomething = false
        if let knownTransactionID {
            let transactionDirectory = backupsRoot
                .appendingPathComponent(knownTransactionID.uuidString, isDirectory: true)
            if fileManager.fileExists(atPath: transactionDirectory.path) {
                do {
                    try fileManager.moveItem(
                        at: transactionDirectory,
                        to: destination.appendingPathComponent(
                            knownTransactionID.uuidString,
                            isDirectory: true
                        )
                    )
                    movedSomething = true
                } catch {
                    lastRecoveryReport = "No se pudieron mover las copias al archivo; siguen en su sitio y no se ha borrado nada."
                }
            }
        } else if fileManager.fileExists(atPath: backupsRoot.path) {
            // Sin poder leer el journal no se sabe quÃ© carpeta es: se archiva
            // el Ã¡rbol completo de backups (mover, nunca borrar).
            do {
                try fileManager.moveItem(
                    at: backupsRoot,
                    to: destination.appendingPathComponent("Backups", isDirectory: true)
                )
                movedSomething = true
            } catch {
                lastRecoveryReport = "No se pudieron mover las copias al archivo; siguen en su sitio y no se ha borrado nada."
            }
        }
        if fileManager.fileExists(atPath: journalURL.path) {
            do {
                try fileManager.moveItem(
                    at: journalURL,
                    to: destination.appendingPathComponent(Self.journalFilename)
                )
                movedSomething = true
            } catch {
                lastRecoveryReport = "No se pudo archivar el registro; sigue en su sitio y no se ha borrado nada."
            }
        }
        ContainerResolver.invalidate(bundleID: nil)
        SupportPolicy.invalidateProbe()
        if movedSomething, lastRecoveryReport == nil {
            lastRecoveryReport = "Registro del motor archivado en Archived/\(destination.lastPathComponent) (no se ha borrado nada)."
        } else if !movedSomething, lastRecoveryReport == nil {
            lastRecoveryReport = "No habÃ­a registro que archivar."
        }
    }

    private func removeTransaction(_ journal: Journal) {
        let transactionDirectory = self.transactionDirectory(for: journal)
        if fileManager.fileExists(atPath: transactionDirectory.path) {
            do {
                try fileManager.removeItem(at: transactionDirectory)
            } catch {
                lastRecoveryReport = "Se restaurÃ³ el juego pero no se pudieron borrar las copias antiguas (quedan como basura recuperable)."
            }
        }
        if fileManager.fileExists(atPath: journalURL.path) {
            do {
                try fileManager.removeItem(at: journalURL)
            } catch {
                lastRecoveryReport = "Se restaurÃ³ el juego pero no se pudo borrar el registro antiguo."
            }
        }
    }

    /// Elimina carpetas de `Backups/` que ningún journal referencia (crash
    /// entre `createDirectory(transaction)` y publicar el journal). Solo se
    /// borra un directorio con nombre de UUID y **nunca** la transacción viva
    /// (`keeping`). Se ejecuta bajo `stateLock` al arrancar, cuando no puede
    /// haber un prepare en curso.
    private func removeOrphanTransactions(keeping current: UUID?) {
        guard let names = try? fileManager.contentsOfDirectory(atPath: backupsRoot.path) else {
            return
        }
        var removed = 0
        for name in names {
            guard let orphan = UUID(uuidString: name) else { continue }
            if let current, orphan == current { continue }
            let directory = backupsRoot.appendingPathComponent(name, isDirectory: true)
            guard fileManager.fileExists(atPath: directory.path) else { continue }
            do {
                try fileManager.removeItem(at: directory)
                removed += 1
            } catch {
                // Mejor esfuerzo: una carpeta que no se puede borrar no bloquea.
            }
        }
        if removed > 0 {
            let note = "Se limpiaron \(removed) transacción(es) huérfana(s) del motor (backups sin registro)."
            lastRecoveryReport = lastRecoveryReport.map { $0 + " " + note } ?? note
        }
    }

    /// BAJA-1: nombre de archivado Ãºnico (milisegundos + UUID corto) para que
    /// dos archivos del mismo segundo no compartan destino.
    private static func archiveTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let stamp = formatter.string(from: Date())
        let unique = UUID().uuidString.prefix(8)
        return "\(stamp)-\(unique)"
    }

    // MARK: - Contenedores, permisos y huellas

    private func ensureBackendUsable() throws {
        let backend = ExploitSupport.backend
        if backend != .unsupported {
            if backend == .worseQuery && !ExploitSupport.appGroupAvailable {
                // El backend worse_query exige App Group real para los grants.
                throw PatchEngineError.appGroupRequired
            }
            return
        }
        // M-10: `appGroupRequired` solo si la versiÃ³n tendrÃ­a motor pero le
        // falta el App Group; en el resto el motivo real es la versiÃ³n.
        let version = SupportPolicy.iosVersion
        let needsAppGroup =
            SupportPolicy.supportsWorseQuery(
                major: version.majorVersion,
                minor: version.minorVersion,
                patch: version.patchVersion,
                build: SupportPolicy.iosBuild
            ) && !SupportPolicy.appGroupAvailable
        if needsAppGroup {
            throw PatchEngineError.appGroupRequired
        }
        let detail = SupportPolicy.rejectionReason ?? SupportPolicy.backendDescription
        throw PatchEngineError.unsupportedOS(detail)
    }

    private func resolveContainer(_ bundleID: String) throws -> URL {
        do {
            return PatchPathValidator.canonicalFileURL(
                try ContainerResolver.resolve(bundleID: bundleID)
            )
        } catch let error as PatchEngineError {
            throw error
        } catch {
            throw PatchEngineError.containerUnavailable(bundleID)
        }
    }

    private func acquireRootGrant(_ root: URL, bundleID: String) throws -> Int64 {
        let handle = GrantRetry.grant(path: root.path, writable: true)
        if handle >= 0 { return handle }
        if ExploitSupport.backend == .badQuery {
            // bad_query histÃ³rico tolera handles negativos: el token real se
            // pide por directorio antes de cada escritura.
            return -1
        }
        throw PatchEngineError.grantFailed(
            code: handle,
            detail: "raÃ­z del contenedor de \(bundleID)"
        )
    }

    /// Huella del contenedor: `st_dev-st_ino` + SHA-256 del path canÃ³nico.
    /// A-1: exige el root grant ya adquirido; sin acceso lanza error de
    /// verificaciÃ³n en vez de devolver "unknown" (que desactivarÃ­a la detecciÃ³n
    /// de reinstalaciÃ³n).
    private func containerFingerprint(_ root: URL, bundleID: String) throws -> String {
        let canonical = PatchPathValidator.canonicalFileURL(root)
        var info = stat()
        guard lstat(canonical.path, &info) == 0 else {
            throw PatchEngineError.containerUnverified(bundleID)
        }
        let digest = SafeFileWriter.sha256(Data(canonical.path.utf8))
        return "\(info.st_dev)-\(info.st_ino)-\(digest.prefix(16))"
    }

    /// `expected` vacÃ­o o "unknown" solo puede venir de un journal legacy v2:
    /// se tolera. `current` nunca es "unknown" (se lanza antes).
    private func fingerprintMatches(expected: String, current: String) -> Bool {
        if expected.isEmpty || expected == "unknown" { return true }
        if expected == current { return true }
        // Journals v2 solo guardaban "st_dev-st_ino" (sin la huella del path).
        if current.hasPrefix(expected + "-") { return true }
        return false
    }

    // MARK: - Rutas y utilidades

    private func canonicalBundle(_ raw: String) throws -> String {
        do {
            return try PatchPathValidator.canonicalBundleIdentifier(raw)
        } catch {
            throw PatchEngineError.invalidPackage
        }
    }

    private func canonicalRelativePath(_ raw: String) throws -> String {
        do {
            return try PatchPathValidator.canonicalRelativePath(raw)
        } catch {
            throw PatchEngineError.unsafePath
        }
    }

    private func targetURL(relativePath: String, containerRoot: URL) throws -> URL {
        do {
            return try PatchPathValidator.resolveContainedTargetURL(
                relativePath: relativePath,
                containerRoot: containerRoot
            )
        } catch let error as PatchPackageError {
            if case .symbolicLinkUnsupported = error {
                throw PatchEngineError.symbolicLinkUnsupported(relativePath)
            }
            throw PatchEngineError.unsafePath
        } catch {
            throw PatchEngineError.unsafePath
        }
    }

    private func displayPath(bundleID: String, relativePath: String) -> String {
        bundleID + "/" + relativePath
    }

    private func syncDirectory(_ url: URL) {
        let descriptor = open(url.path, O_RDONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return }
        _ = fsync(descriptor)
        close(descriptor)
    }

    /// fsync de un archivo ya escrito (M-2). `false` si no se pudo sincronizar.
    private func fsyncFile(at url: URL) -> Bool {
        let descriptor = open(url.path, O_RDONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }
        return fsync(descriptor) == 0
    }
}
