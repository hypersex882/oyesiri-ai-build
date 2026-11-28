import Darwin
import Foundation

// MARK: - Reemplazo manual de archivos
//
// Reimplementación adaptada a JARVIS del «File Replace» de 3106 3.2.8
// (GPL-3.0-or-later; ver THIRD-PARTY-NOTICES.md): el usuario elige un archivo
// dentro del contenedor de una app, elige un sustituto del selector de
// documentos y JARVIS escribe el sustituto guardando antes una copia verificada
// del original. El registro de operaciones es persistente, de modo que la copia
// se puede restaurar incluso después de reiniciar la app.
//
// Diferencias de seguridad frente a 3106 (que escribía con `Data.write` a
// ciegas): aquí la escritura pasa por `SafeFileWriter` y se relee el destino
// para comprobar su SHA-256; además se validan symlinks, contención en el
// contenedor y las mismas rutas protegidas de 3106.
//
// Correcciones de la revisión lógica (REVISION-LOGICA.md):
// - A-2: la resolución/validación del destino corre DENTRO del grant de la
//   raíz (en worse_query un lstat sin token da EACCES); EACCES/EPERM es
//   fail-closed. `restore` solo acepta copias dentro de `FileReplaceBackups`.
// - M-5: reemplazar un archivo existente exige copia del original; los fallos
//   de persistencia del log/presets se exponen a la UI; se valida `backupPath`.
// - M-6: si la caché de `ContainerResolver` apunta a un contenedor que ya no
//   existe (reinstalación), se invalida y se reintenta una vez.
// - M-7: sidecars SQLite truncados con open(O_NOFOLLOW)+fstat de identidad+
//   ftruncate+fsync y fsync del directorio.
// - BAJA-5/6/12: export con contención, asides con prefijo propio
//   `.jarvis-pre-restore-` saneado/truncado y filtrado de symlinks en el
//   navegador.

// MARK: - Modelos

/// Registro persistente de una operación de reemplazo, borrado o escritura.
struct FileReplaceRecord: Codable, Identifiable, Equatable {
    enum Operation: String, Codable {
        case replace
        case delete
        case writeNew

        /// Etiqueta en español para la interfaz.
        var label: String {
            switch self {
            case .replace: return "Reemplazo"
            case .delete: return "Borrado"
            case .writeNew: return "Archivo nuevo"
            }
        }
    }

    let id: UUID
    let date: Date
    let bundleID: String
    let appName: String
    /// Ruta absoluta del archivo reemplazado o borrado.
    let targetPath: String
    let operation: Operation
    /// Ruta de la copia previa, si se pidió y el destino ya existía.
    let backupPath: String?
    /// SHA-256 del contenido original (idéntico al de la copia de seguridad).
    let originalSHA256: String?
    /// SHA-256 del contenido escrito (nil en un borrado).
    let replacementSHA256: String?
    let replacementSizeBytes: Int64
}

/// Receta guardada: app + ruta absoluta del archivo + preferencia de copia.
struct FileReplacePreset: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let bundleID: String
    let appName: String
    let targetPath: String
    let backupRequested: Bool
    let createdAt: Date
}

/// Errores del reemplazo manual. Descripciones en español porque la UI las
/// muestra tal cual como `errorDescription`.
enum FileReplaceError: LocalizedError, Equatable {
    /// 3106: `nil` si la ruta se puede escribir; motivo concreto si no.
    case protectedSystemPath(String)
    case targetMissing
    case sourceMissing
    case backupFailed
    /// M-5/P1-7: reemplazar un archivo existente sin copia del original se
    /// rechaza (no hay red de seguridad ante un fallo de escritura).
    case backupRequired
    case notRegularFile(String)
    case unsafePath(String)
    case sameFile
    case targetTooLarge(Int64)
    case writeVerificationFailed

    var errorDescription: String? {
        switch self {
        case .protectedSystemPath(let reason):
            return "No se puede escribir ahí: \(reason)."
        case .targetMissing:
            return "El archivo de destino no existe o el contenedor de la app ya no está disponible."
        case .sourceMissing:
            return "No se encuentra la copia de seguridad que apunta el registro."
        case .backupFailed:
            return "No se pudo crear o verificar la copia de seguridad del original."
        case .backupRequired:
            return "Reemplazar un archivo existente exige guardar antes una copia verificada del original. Activa «Guardar copia del original»."
        case .notRegularFile(let path):
            return "No es un archivo normal (enlace simbólico, carpeta u otro tipo): \(path)"
        case .unsafePath(let detail):
            return "Ruta no segura: \(detail)"
        case .sameFile:
            return "La copia de seguridad y el archivo de destino son el mismo archivo."
        case .targetTooLarge(let bytes):
            return "El archivo que se quiere escribir es demasiado grande (\(bytes) bytes; el límite es 64 MB)."
        case .writeVerificationFailed:
            return "No se pudo completar la escritura o la comprobación de integridad SHA-256 posterior."
        }
    }
}

// MARK: - Servicio

/// Servicio del reemplazo manual de archivos. Todos los métodos son estáticos:
/// no hay estado en memoria más allá de los ficheros persistidos en
/// `Documents/JARVIS/` (registro, presets y copias de seguridad).
enum FileReplaceService {

    // MARK: Límites

    /// Tamaño máximo del archivo sustituto (64 MB), igual en servicio y UI.
    static let maximumPayloadBytes = 64 * 1024 * 1024

    private static let maximumLogEntries = 200
    private static let maximumPresets = 50
    private static let maximumRestoreAsides = 4
    /// Prefijo propio de los apartados creados al restaurar (BAJA-6): la poda
    /// sólo toca estos nombres, nunca `.pre-restore-*` ajenos.
    private static let restoreAsidePrefix = ".jarvis-pre-restore-"
    /// Longitud máxima del nombre completo de un apartado, en bytes UTF-8.
    private static let restoreAsideMaximumBytes = 180

    // MARK: Rutas protegidas (rails EXACTOS de 3106 3.2.8)

    /// Nombres de archivo protegidos; se comparan en minúsculas contra el
    /// último componente de la ruta estandarizada.
    static let protectedFileNames: Set<String> = [
        "com.apple.mobilegestalt.plist",
        "cloudconfigurationdetails.plist",
        "keychain-2.db",
        "truststore.sqlite3"
    ]

    /// Prefijos de ruta protegidos; coinciden por igualdad o por `prefijo + "/"`.
    static let protectedPathPrefixes: [String] = [
        "/system", "/private/preboot", "/usr", "/bin", "/sbin", "/dev",
        "/var/keychains", "/private/var/keychains",
        "/var/db", "/private/var/db",
        "/var/MobileAsset"
    ]

    /// Motivo por el que una ruta está protegida, o `nil` si se puede escribir.
    /// Misma semántica que `blockedSystemPathReason(for:)` de 3106: estandariza,
    /// pasa a minúsculas y compara nombres exactos y prefijos protegidos.
    static func protectedPathReason(for path: String) -> String? {
        let standardized = (path as NSString).standardizingPath
        let lowered = standardized.lowercased()
        let lastComponent = (standardized as NSString).lastPathComponent.lowercased()
        if protectedFileNames.contains(lastComponent) {
            return "es un archivo de sistema protegido («\(lastComponent)»)"
        }
        for prefix in protectedPathPrefixes {
            let loweredPrefix = prefix.lowercased()
            if lowered == loweredPrefix || lowered.hasPrefix(loweredPrefix + "/") {
                return "está dentro de una zona del sistema protegida («\(prefix)»)"
            }
        }
        return nil
    }

    // MARK: Persistencia

    private static let fileManager = FileManager.default
    private static let logLock = NSLock()
    private static let presetLock = NSLock()
    private static let persistenceLock = NSLock()

    /// Último aviso de fallo al guardar log/presets. La UI lo consume tras cada
    /// operación para no dar por buena una persistencia que no ocurrió (M-5b).
    private static var pendingPersistenceWarning: String?

    private static var dataDirectory: URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents", isDirectory: true)
        return documents.appendingPathComponent("JARVIS", isDirectory: true)
    }

    private static func ensureDataDirectory() throws {
        try fileManager.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
    }

    /// `Documents/JARVIS/FileReplaceLog.plist`.
    static var logFileURL: URL {
        dataDirectory.appendingPathComponent("FileReplaceLog.plist", isDirectory: false)
    }

    /// `Documents/JARVIS/FileReplacePresets.plist`.
    static var presetsFileURL: URL {
        dataDirectory.appendingPathComponent("FileReplacePresets.plist", isDirectory: false)
    }

    /// `Documents/JARVIS/FileReplaceBackups/`.
    static var backupDirectory: URL {
        dataDirectory.appendingPathComponent("FileReplaceBackups", isDirectory: true)
    }

    /// Devuelve (y limpia) el último aviso de persistencia. La UI lo usa para
    /// avisar de «operación hecha, pero sin registro guardado» (M-5b).
    static func consumePersistenceWarning() -> String? {
        persistenceLock.lock()
        defer { persistenceLock.unlock() }
        let warning = pendingPersistenceWarning
        pendingPersistenceWarning = nil
        return warning
    }

    private static func notePersistenceFailure(_ message: String) {
        persistenceLock.lock()
        pendingPersistenceWarning = message
        persistenceLock.unlock()
    }

    // MARK: Registro de operaciones

    /// Carga el registro ordenado de más reciente a más antiguo.
    static func loadLog() -> [FileReplaceRecord] {
        logLock.lock()
        defer { logLock.unlock() }
        return loadLogLocked()
    }

    private static func loadLogLocked() -> [FileReplaceRecord] {
        guard let data = try? Data(contentsOf: logFileURL),
              let entries = try? PropertyListDecoder().decode([FileReplaceRecord].self, from: data) else {
            return []
        }
        return entries.sorted { $0.date > $1.date }
    }

    /// Inserta una entrada al principio del registro y poda a 200.
    @discardableResult
    static func appendLog(_ record: FileReplaceRecord) -> [FileReplaceRecord] {
        logLock.lock()
        defer { logLock.unlock() }
        var entries = loadLogLocked()
        entries.insert(record, at: 0)
        if entries.count > maximumLogEntries {
            entries.removeLast(entries.count - maximumLogEntries)
        }
        persistLogLocked(entries)
        return entries
    }

    /// Borra el registro de operaciones (no borra las copias de seguridad).
    static func clearLog() {
        logLock.lock()
        defer { logLock.unlock() }
        guard fileManager.fileExists(atPath: logFileURL.path) else { return }
        do {
            try fileManager.removeItem(at: logFileURL)
        } catch {
            notePersistenceFailure("No se pudo borrar el archivo del registro de reemplazos; se mantiene el registro anterior.")
        }
    }

    private static func persistLogLocked(_ entries: [FileReplaceRecord]) {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(entries) else {
            notePersistenceFailure(
                "La operación se completó, pero no se pudo guardar el registro de reemplazos. Si reinicias la app podrías no poder restaurar la copia del original."
            )
            return
        }
        do {
            try ensureDataDirectory()
        } catch {
            notePersistenceFailure(
                "La operación se completó, pero no se pudo crear la carpeta del registro (Documents/JARVIS). Si reinicias la app podrías no poder restaurar la copia del original."
            )
            return
        }
        do {
            try data.write(to: logFileURL, options: .atomic)
        } catch {
            notePersistenceFailure(
                "La operación se completó, pero no se pudo guardar el registro de reemplazos. Si reinicias la app podrías no poder restaurar la copia del original."
            )
        }
    }

    // MARK: Presets

    /// Carga los presets ordenados de más reciente a más antiguo.
    static func loadPresets() -> [FileReplacePreset] {
        presetLock.lock()
        defer { presetLock.unlock() }
        return loadPresetsLocked()
    }

    private static func loadPresetsLocked() -> [FileReplacePreset] {
        guard let data = try? Data(contentsOf: presetsFileURL),
              let presets = try? PropertyListDecoder().decode([FileReplacePreset].self, from: data) else {
            return []
        }
        return presets.sorted { $0.createdAt > $1.createdAt }
    }

    /// Guarda un preset. El mismo `targetPath` reemplaza el preset existente
    /// (una receta actualizada, no un duplicado). Máximo 50.
    @discardableResult
    static func savePreset(
        name: String,
        bundleID: String,
        appName: String,
        targetPath: String,
        backupRequested: Bool
    ) -> [FileReplacePreset] {
        presetLock.lock()
        defer { presetLock.unlock() }
        var presets = loadPresetsLocked()
        let normalizedTarget = normalizedPath(targetPath)
        presets.removeAll {
            normalizedPath($0.targetPath).caseInsensitiveCompare(normalizedTarget) == .orderedSame
        }
        var cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanName.isEmpty {
            let fileName = (targetPath as NSString).lastPathComponent
            cleanName = appName.isEmpty ? fileName : "\(appName) · \(fileName)"
        }
        presets.insert(
            FileReplacePreset(
                id: UUID(),
                name: cleanName,
                bundleID: bundleID,
                appName: appName,
                targetPath: normalizedTarget,
                backupRequested: backupRequested,
                createdAt: Date()
            ),
            at: 0
        )
        if presets.count > maximumPresets {
            presets.removeLast(presets.count - maximumPresets)
        }
        persistPresetsLocked(presets)
        return presets
    }

    static func deletePreset(id: UUID) {
        presetLock.lock()
        defer { presetLock.unlock() }
        var presets = loadPresetsLocked()
        presets.removeAll { $0.id == id }
        persistPresetsLocked(presets)
    }

    private static func persistPresetsLocked(_ presets: [FileReplacePreset]) {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(presets) else {
            notePersistenceFailure("Los presets no se pudieron guardar; los cambios de esta sesión no se conservarán al reiniciar.")
            return
        }
        do {
            try ensureDataDirectory()
        } catch {
            notePersistenceFailure("Los presets no se pudieron guardar; los cambios de esta sesión no se conservarán al reiniciar.")
            return
        }
        do {
            try data.write(to: presetsFileURL, options: .atomic)
        } catch {
            notePersistenceFailure("Los presets no se pudieron guardar; los cambios de esta sesión no se conservarán al reiniciar.")
        }
    }

    // MARK: - Operaciones principales

    /// Reemplaza (o crea) el destino con el contenido dado.
    ///
    /// Pasos: validar ruta protegida → resolver el contenedor (sin token) →
    /// **dentro del grant de la raíz**: validar contención/ancestros, tipo del
    /// destino, exigir copia si el archivo existe, copiar y verificar la copia,
    /// escribir con `SafeFileWriter` y releer el SHA-256. Si la verificación
    /// falla se devuelve la copia anterior. Al final se registra la operación.
    ///
    /// - Note: se pide grant de la raíz y del directorio padre. Todo `lstat`
    ///   corre con token: en `worse_query` un `lstat` sin grant da EACCES y se
    ///   trata como error (fail-closed), no como «no existe» (A-2).
    static func replace(
        targetPath: String,
        payload: Data,
        bundleID: String,
        appName: String,
        backupRequested: Bool
    ) throws -> FileReplaceRecord {
        if let reason = protectedPathReason(for: targetPath) {
            throw FileReplaceError.protectedSystemPath(reason)
        }
        guard payload.count <= maximumPayloadBytes else {
            throw FileReplaceError.targetTooLarge(Int64(payload.count))
        }
        let payloadDigest = SafeFileWriter.sha256(payload)

        var backup: VerifiedBackup?
        var operation: FileReplaceRecord.Operation = .writeNew

        let targetURL = try withContainerRoot(bundleID: bundleID) { root -> URL in
            let target = try validatedTargetURL(targetPath, containerRoot: root)
            if let reason = protectedPathReason(for: target.path) {
                throw FileReplaceError.protectedSystemPath(reason)
            }
            let directory = target.deletingLastPathComponent()
            try GrantRetry.withGrant(path: directory.path, writable: true) {
                let kind = entryKind(atPath: target.path)
                switch kind {
                case .regular:
                    operation = .replace
                case .missing:
                    operation = .writeNew
                case .symbolicLink:
                    throw FileReplaceError.notRegularFile("El destino es un enlace simbólico: \(target.path)")
                case .directory:
                    throw FileReplaceError.notRegularFile("El destino es una carpeta: \(target.path)")
                case .other:
                    throw FileReplaceError.notRegularFile("El destino no es un archivo normal: \(target.path)")
                case .unreadable:
                    throw FileReplaceError.unsafePath("No se pudo comprobar el destino (permiso denegado): \(target.path)")
                }

                // M-5/P1-7: escribir un archivo existente sin copia no tiene
                // red de seguridad; se prohíbe en vez de arriesgar corrupción.
                if operation == .replace, !backupRequested {
                    throw FileReplaceError.backupRequired
                }
                if operation == .replace, backup == nil {
                    backup = try makeVerifiedBackup(of: target)
                }

                if operation == .writeNew, !fileManager.fileExists(atPath: directory.path) {
                    do {
                        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
                    } catch {
                        throw FileReplaceError.unsafePath("No se pudo preparar la carpeta destino: \(directory.path)")
                    }
                }

                do {
                    try SafeFileWriter.write(payload, to: target)
                } catch {
                    // Deja el destino como estaba antes de propagar el error;
                    // si es de permisos, `withGrant` reintenta con token nuevo.
                    if let backup {
                        try? restoreVerifiedBackup(backup, to: target)
                    } else if operation == .writeNew {
                        try? fileManager.removeItem(at: target)
                    }
                    throw error
                }

                guard let writtenDigest = try? SafeFileWriter.sha256File(at: target),
                      writtenDigest.caseInsensitiveCompare(payloadDigest) == .orderedSame else {
                    if let backup {
                        try? restoreVerifiedBackup(backup, to: target)
                    } else if operation == .writeNew {
                        try? fileManager.removeItem(at: target)
                    }
                    throw FileReplaceError.writeVerificationFailed
                }
            }
            return target
        }

        let record = FileReplaceRecord(
            id: UUID(),
            date: Date(),
            bundleID: bundleID,
            appName: appName,
            targetPath: targetURL.path,
            operation: operation,
            backupPath: backup?.path,
            originalSHA256: backup?.sha256,
            replacementSHA256: payloadDigest,
            replacementSizeBytes: Int64(payload.count)
        )
        appendLog(record)
        return record
    }

    /// Borra el destino. La copia de seguridad es obligatoria: un borrado sin
    /// copia sería irrecuperable por diseño.
    static func deleteTarget(
        targetPath: String,
        bundleID: String,
        appName: String
    ) throws -> FileReplaceRecord {
        if let reason = protectedPathReason(for: targetPath) {
            throw FileReplaceError.protectedSystemPath(reason)
        }
        var backup: VerifiedBackup?

        let targetURL = try withContainerRoot(bundleID: bundleID) { root -> URL in
            let target = try validatedTargetURL(targetPath, containerRoot: root)
            if let reason = protectedPathReason(for: target.path) {
                throw FileReplaceError.protectedSystemPath(reason)
            }
            let directory = target.deletingLastPathComponent()
            try GrantRetry.withGrant(path: directory.path, writable: true) {
                let kind = entryKind(atPath: target.path)
                switch kind {
                case .missing:
                    throw FileReplaceError.targetMissing
                case .regular:
                    break
                case .symbolicLink:
                    throw FileReplaceError.notRegularFile("El destino es un enlace simbólico: \(target.path)")
                case .directory:
                    throw FileReplaceError.notRegularFile("El destino es una carpeta: \(target.path)")
                case .other:
                    throw FileReplaceError.notRegularFile("El destino no es un archivo normal: \(target.path)")
                case .unreadable:
                    throw FileReplaceError.unsafePath("No se pudo comprobar el destino (permiso denegado): \(target.path)")
                }

                if backup == nil {
                    backup = try makeVerifiedBackup(of: target)
                }
                guard backup != nil else {
                    throw FileReplaceError.backupFailed
                }
                do {
                    try fileManager.removeItem(at: target)
                } catch {
                    // Un error de permisos se propaga tal cual para que
                    // `withGrant` invalide el token y reintente una vez.
                    if GrantRetry.isPermissionError(error) {
                        throw error
                    }
                    throw FileReplaceError.writeVerificationFailed
                }
                guard entryKind(atPath: target.path) == .missing else {
                    throw FileReplaceError.writeVerificationFailed
                }
            }
            return target
        }

        let record = FileReplaceRecord(
            id: UUID(),
            date: Date(),
            bundleID: bundleID,
            appName: appName,
            targetPath: targetURL.path,
            operation: .delete,
            backupPath: backup?.path,
            originalSHA256: backup?.sha256,
            replacementSHA256: nil,
            replacementSizeBytes: 0
        )
        appendLog(record)
        return record
    }

    /// Restaura la copia que apunta un registro.
    ///
    /// - El backup debe existir, estar dentro de `FileReplaceBackups` (M-5c) y
    ///   su SHA-256 coincidir con el registrado.
    /// - El archivo actual (si lo hay) se aparta a
    ///   `.jarvis-pre-restore-<ms>-<nombre>` en la misma carpeta: nunca se borra.
    /// - Si algo falla después del apartado, se revierte el apartado.
    /// - Si el destino es una base de datos SQLite se neutralizan sus sidecars
    ///   `-wal`/`-shm` (copia verificada + truncado con `O_NOFOLLOW` + fsync),
    ///   rechazando enlaces y entradas que no sean archivos normales.
    /// - Al terminar se podan los apartados propios antiguos (quedan 4).
    static func restore(record: FileReplaceRecord) throws {
        guard let rawBackupPath = record.backupPath, !rawBackupPath.isEmpty else {
            throw FileReplaceError.sourceMissing
        }
        // M-5c/A-2: la copia solo puede ser un archivo directo de
        // Documents/JARVIS/FileReplaceBackups.
        let backupURL = try validatedBackupURL(rawBackupPath)

        let backupDigest: String
        do {
            backupDigest = try SafeFileWriter.sha256File(at: backupURL)
        } catch {
            throw FileReplaceError.backupFailed
        }
        guard !backupDigest.isEmpty else {
            throw FileReplaceError.backupFailed
        }
        if let expected = record.originalSHA256, !expected.isEmpty,
           backupDigest.caseInsensitiveCompare(expected) != .orderedSame {
            throw FileReplaceError.backupFailed
        }

        try withContainerRoot(bundleID: record.bundleID) { root in
            let target = try validatedTargetURL(record.targetPath, containerRoot: root)
            if let reason = protectedPathReason(for: target.path) {
                throw FileReplaceError.protectedSystemPath(reason)
            }
            guard target.path != backupURL.path else {
                throw FileReplaceError.sameFile
            }
            let directory = target.deletingLastPathComponent()
            try GrantRetry.withGrant(path: directory.path, writable: true) {
                let kind = entryKind(atPath: target.path)
                if kind == .unreadable {
                    throw FileReplaceError.unsafePath("No se pudo comprobar el destino (permiso denegado): \(target.path)")
                }
                if kind == .symbolicLink || kind == .directory || kind == .other {
                    throw FileReplaceError.notRegularFile("El destino actual no es un archivo normal: \(target.path)")
                }

                // Valida los sidecars SQLite ANTES de tocar el archivo
                // principal: si alguno es sospechoso no se restaura nada.
                let sidecars = try collectSQLiteSidecars(for: target.path)

                var asideURL: URL?
                if kind == .regular {
                    let aside = restoreAsideURL(in: directory, targetName: target.lastPathComponent)
                    do {
                        try fileManager.moveItem(at: target, to: aside)
                    } catch {
                        throw FileReplaceError.writeVerificationFailed
                    }
                    asideURL = aside
                }

                do {
                    // La carpeta existe salvo que se haya desinstalado la app;
                    // en ese caso se recrea para poder devolver el archivo.
                    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
                    try fileManager.copyItem(at: backupURL, to: target)
                    guard let restoredDigest = try? SafeFileWriter.sha256File(at: target),
                          restoredDigest.caseInsensitiveCompare(backupDigest) == .orderedSame else {
                        throw FileReplaceError.writeVerificationFailed
                    }
                    try neutralizeSQLiteSidecars(sidecars)
                } catch {
                    // Revierte el apartado: el estado previo vuelve a su sitio.
                    if let asideURL {
                        try? fileManager.removeItem(at: target)
                        try? fileManager.moveItem(at: asideURL, to: target)
                    } else {
                        try? fileManager.removeItem(at: target)
                    }
                    throw error
                }

                pruneRestoreAsides(inDirectory: directory.path)
            }
        }
    }

    /// Copia el archivo actual a `temporaryDirectory/JARVIS-Export/<uuid>/<nombre>`
    /// y devuelve la URL, para compartirlo con el selector del sistema.
    /// El origen se valida dentro del grant de la raíz: nunca exporta rutas
    /// fuera del contenedor que la UI ya validó (BAJA-5).
    static func exportTarget(targetPath: String, bundleID: String) throws -> URL {
        let trimmed = targetPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw FileReplaceError.targetMissing
        }
        if let reason = protectedPathReason(for: trimmed) {
            throw FileReplaceError.protectedSystemPath(reason)
        }
        let exportRoot = fileManager.temporaryDirectory
            .appendingPathComponent("JARVIS-Export", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        var exported: URL?

        try withContainerRoot(bundleID: bundleID, writable: false) { root in
            let sourceURL = try validatedTargetURL(trimmed, containerRoot: root)
            if let reason = protectedPathReason(for: sourceURL.path) {
                throw FileReplaceError.protectedSystemPath(reason)
            }
            switch entryKind(atPath: sourceURL.path) {
            case .regular:
                break
            case .missing:
                throw FileReplaceError.targetMissing
            default:
                throw FileReplaceError.notRegularFile("Solo se puede exportar un archivo normal: \(sourceURL.path)")
            }
            let parent = sourceURL.deletingLastPathComponent()
            try GrantRetry.withGrant(path: parent.path, writable: false) {
                do {
                    try fileManager.createDirectory(at: exportRoot, withIntermediateDirectories: true)
                    let fileName = sourceURL.lastPathComponent
                    let destination = exportRoot.appendingPathComponent(
                        fileName.isEmpty ? "archivo" : fileName,
                        isDirectory: false
                    )
                    try fileManager.copyItem(at: sourceURL, to: destination)
                    exported = destination
                } catch {
                    // Permite el reintento con token nuevo de `withGrant`.
                    if GrantRetry.isPermissionError(error) {
                        throw error
                    }
                    throw FileReplaceError.sourceMissing
                }
            }
        }

        guard let exported else {
            throw FileReplaceError.sourceMissing
        }
        return exported
    }

    /// Conserva solo los 4 apartados `.jarvis-pre-restore-*` más nuevos de una
    /// carpeta. La poda ignora cualquier otro nombre (BAJA-6).
    static func pruneRestoreAsides(inDirectory directoryPath: String) {
        let directory = URL(fileURLWithPath: normalizedPath(directoryPath), isDirectory: true)
        guard let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: []
        ) else { return }
        let asides = contents.filter { $0.lastPathComponent.hasPrefix(restoreAsidePrefix) }
        guard asides.count > maximumRestoreAsides else { return }
        let sorted = asides.sorted { left, right in
            let leftDate = ((try? left.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate) ?? .distantPast
            let rightDate = ((try? right.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate) ?? .distantPast
            return leftDate > rightDate
        }
        for stale in sorted.dropFirst(maximumRestoreAsides) {
            try? fileManager.removeItem(at: stale)
        }
    }

    // MARK: - Utilidades para la UI

    /// `true` si la ruta existente es un enlace simbólico. El navegador de la
    /// UI lo usa para no atravesar symlinks (bug conocido de 3106, §12.10).
    /// Si no hay token para `lstat`, se pide un grant de solo lectura al padre.
    static func isSymbolicLink(atPath path: String) -> Bool {
        let canonical = normalizedPath(path)
        guard !canonical.isEmpty else { return false }
        var info = stat()
        if lstat(canonical, &info) == 0 {
            return (info.st_mode & S_IFMT) == S_IFLNK
        }
        let parent = (canonical as NSString).deletingLastPathComponent
        var result = false
        _ = try? GrantRetry.withGrant(path: parent, writable: false) {
            var grantedInfo = stat()
            if lstat(canonical, &grantedInfo) == 0 {
                result = (grantedInfo.st_mode & S_IFMT) == S_IFLNK
            }
        }
        return result
    }

    /// Rutas de `candidates` que son enlaces simbólicos, comprobadas con un
    /// solo grant de la raíz del contenedor (BAJA-12: el navegador filtra los
    /// symlinks para que no aparezcan como carpetas). Si no se puede conceder
    /// el grant, devuelve un conjunto vacío: el rechazo individual al pulsar
    /// (`isSymbolicLink` + servicio) sigue actuando como barrera.
    static func symbolicLinkPaths(among candidates: [String], containerRoot: String) -> Set<String> {
        guard !candidates.isEmpty else { return [] }
        var links: Set<String> = []
        _ = try? GrantRetry.withGrant(path: containerRoot, writable: false) {
            for path in candidates {
                var info = stat()
                guard lstat(path, &info) == 0 else { continue }
                if (info.st_mode & S_IFMT) == S_IFLNK {
                    links.insert(path)
                }
            }
        }
        return links
    }

    /// SHA-256 en hexadecimal minúsculas (delegado en `SafeFileWriter`).
    static func sha256Hex(_ data: Data) -> String {
        SafeFileWriter.sha256(data)
    }

    /// Ruta relativa de `targetPath` dentro de `containerPath`, o `nil` si
    /// queda fuera (usado por los presets y por la UI).
    static func relativePath(of targetPath: String, in containerPath: String) -> String? {
        let target = normalizedPath(targetPath)
        let container = normalizedPath(containerPath)
        guard !target.isEmpty, !container.isEmpty else { return nil }
        if target == container { return "" }
        guard target.hasPrefix(container + "/") else { return nil }
        return String(target.dropFirst(container.count + 1))
    }

    // MARK: - Copias de seguridad

    private struct VerifiedBackup {
        let path: String
        /// SHA-256 del contenido copiado (verificado tras la copia).
        let sha256: String
    }

    /// Copia `target` a `Documents/JARVIS/FileReplaceBackups/<ms>_<nombre>` y
    /// verifica el SHA-256 de la copia antes de devolverla.
    private static func makeVerifiedBackup(of target: URL) throws -> VerifiedBackup {
        do {
            try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        } catch {
            throw FileReplaceError.backupFailed
        }
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let baseName = sanitizedBackupName(target.lastPathComponent)
        var backupURL = backupDirectory.appendingPathComponent("\(stamp)_\(baseName)", isDirectory: false)
        if fileManager.fileExists(atPath: backupURL.path) {
            backupURL = backupDirectory.appendingPathComponent(
                "\(stamp)_\(UUID().uuidString.prefix(8))_\(baseName)",
                isDirectory: false
            )
        }
        do {
            try fileManager.copyItem(at: target, to: backupURL)
        } catch {
            // Permite el reintento con token nuevo de `withGrant`.
            if GrantRetry.isPermissionError(error) {
                throw error
            }
            throw FileReplaceError.backupFailed
        }
        do {
            let digest = try SafeFileWriter.sha256File(at: backupURL)
            guard !digest.isEmpty else {
                throw FileReplaceError.backupFailed
            }
            return VerifiedBackup(path: backupURL.path, sha256: digest)
        } catch let error as FileReplaceError {
            throw error
        } catch {
            try? fileManager.removeItem(at: backupURL)
            throw FileReplaceError.backupFailed
        }
    }

    /// Devuelve una copia verificada al destino (rollback del reemplazo).
    private static func restoreVerifiedBackup(_ backup: VerifiedBackup, to target: URL) throws {
        try? fileManager.removeItem(at: target)
        do {
            try fileManager.copyItem(at: URL(fileURLWithPath: backup.path), to: target)
        } catch {
            throw FileReplaceError.backupFailed
        }
        guard let digest = try? SafeFileWriter.sha256File(at: target),
              digest.caseInsensitiveCompare(backup.sha256) == .orderedSame else {
            throw FileReplaceError.writeVerificationFailed
        }
    }

    private static func sanitizedBackupName(_ raw: String) -> String {
        let name = raw.isEmpty ? "archivo" : raw
        let replaced = name
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        return String(replaced.prefix(120))
    }

    /// Nombre del apartado previo a una restauración: prefijo propio, nombre
    /// saneado y nombre completo de como máximo 180 bytes UTF-8 (BAJA-6).
    private static func restoreAsideURL(in directory: URL, targetName: String) -> URL {
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let prefix = "\(restoreAsidePrefix)\(stamp)-"
        var name = targetName
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        while !name.isEmpty, (prefix + name).utf8.count > restoreAsideMaximumBytes {
            name.removeLast()
        }
        if name.isEmpty {
            name = "archivo"
        }
        return directory.appendingPathComponent(prefix + name, isDirectory: false)
    }

    // MARK: - SQLite (sidecars -wal / -shm)

    /// Sidecar validado: se guarda la identidad (`stat`) para compararla con la
    /// del descriptor abierto y evitar TOCTOU al truncar (M-7).
    private struct SQLiteSidecar {
        let path: String
        let identity: stat

        var size: Int64 { Int64(identity.st_size) }
    }

    /// Sidecars `-wal`/`-shm` que hay que neutralizar al restaurar. Se validan
    /// los tipos aquí (antes de tocar el archivo principal); un symlink o una
    /// entrada que no sea un archivo normal aborta la restauración.
    private static func collectSQLiteSidecars(for targetPath: String) throws -> [SQLiteSidecar] {
        let lowered = targetPath.lowercased()
        let isSQLiteName = lowered.hasSuffix(".sqlite")
            || lowered.hasSuffix(".sqlite3")
            || lowered.hasSuffix(".db")
        var sidecars: [SQLiteSidecar] = []
        for suffix in ["-wal", "-shm"] {
            let sidecarPath = targetPath + suffix
            var info = stat()
            guard lstat(sidecarPath, &info) == 0 else { continue }
            let mode = info.st_mode & S_IFMT
            if mode == S_IFLNK || mode != S_IFREG {
                throw FileReplaceError.notRegularFile("La copia auxiliar de SQLite no es un archivo normal: \(sidecarPath)")
            }
            sidecars.append(SQLiteSidecar(path: sidecarPath, identity: info))
        }
        guard isSQLiteName || !sidecars.isEmpty else { return [] }
        return sidecars
    }

    /// Copia verificada de cada sidecar con contenido y truncado a 0 con
    /// `O_NOFOLLOW` + identidad + `ftruncate` + `fsync` + fsync del directorio.
    /// Un `-wal` viejo junto a una base restaurada haría que SQLite deshiciera
    /// la restauración en la siguiente apertura. La app destino debe estar
    /// cerrada: la UI lo pide en la confirmación de restaurar (M-7).
    private static func neutralizeSQLiteSidecars(_ sidecars: [SQLiteSidecar]) throws {
        for sidecar in sidecars where sidecar.size > 0 {
            _ = try makeVerifiedBackup(of: URL(fileURLWithPath: sidecar.path, isDirectory: false))
            try truncateRegularFile(atPath: sidecar.path, expected: sidecar.identity)
            syncDirectory((sidecar.path as NSString).deletingLastPathComponent)
        }
    }

    /// Trunca a 0 un archivo regular ya validado, comprobando con `fstat` que
    /// el descriptor abierto es el mismo inodo (anti-TOCTOU) y con `fsync`.
    private static func truncateRegularFile(atPath path: String, expected: stat) throws {
        let descriptor = open(path, O_WRONLY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else {
            throw FileReplaceError.notRegularFile("No se pudo abrir la copia auxiliar de SQLite: \(path)")
        }
        defer { close(descriptor) }
        var opened = stat()
        guard fstat(descriptor, &opened) == 0,
              opened.st_dev == expected.st_dev,
              opened.st_ino == expected.st_ino else {
            throw FileReplaceError.notRegularFile("La copia auxiliar de SQLite cambió mientras se abría: \(path)")
        }
        guard (opened.st_mode & S_IFMT) == S_IFREG else {
            throw FileReplaceError.notRegularFile("La copia auxiliar de SQLite no es un archivo normal: \(path)")
        }
        guard ftruncate(descriptor, 0) == 0 else {
            throw FileReplaceError.backupFailed
        }
        guard fsync(descriptor) == 0 else {
            throw FileReplaceError.backupFailed
        }
    }

    /// Mejor esfuerzo: hace durable el `ftruncate` del sidecar en el directorio.
    private static func syncDirectory(_ directoryPath: String) {
        guard !directoryPath.isEmpty else { return }
        let descriptor = open(directoryPath, O_RDONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return }
        _ = fsync(descriptor)
        close(descriptor)
    }

    // MARK: - Validación de rutas

    private enum EntryKind: Equatable {
        case missing
        case regular
        case directory
        case symbolicLink
        case other
        case unreadable
    }

    /// Marca interna: el root resuelto por `ContainerResolver` ya no existe
    /// (app reinstalada con JARVIS abierto). Se captura en `withContainerRoot`
    /// para invalidar la caché y reintentar una vez (M-6).
    private struct StaleContainerRoot: Error {}

    private static func entryKind(atPath path: String) -> EntryKind {
        var info = stat()
        guard lstat(path, &info) == 0 else {
            return errno == ENOENT ? .missing : .unreadable
        }
        let mode = info.st_mode & S_IFMT
        if mode == S_IFREG { return .regular }
        if mode == S_IFDIR { return .directory }
        if mode == S_IFLNK { return .symbolicLink }
        return .other
    }

    /// Ruta estandarizada sin canonicalizar `/var` (misma forma que usa 3106
    /// para las rutas protegidas y los presets).
    private static func normalizedPath(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        var standardized = (trimmed as NSString).standardizingPath
        if standardized.hasPrefix("/var/") {
            standardized = "/private" + standardized
        }
        return standardized
    }

    /// Ruta absoluta, estandarizada, con `/var` → `/private/var` y sin `..`.
    private static func canonicalPath(_ rawPath: String) throws -> String {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw FileReplaceError.unsafePath("La ruta está vacía.")
        }
        guard trimmed.hasPrefix("/") else {
            throw FileReplaceError.unsafePath("La ruta debe ser absoluta: \(trimmed)")
        }
        guard !trimmed.contains("\\") else {
            throw FileReplaceError.unsafePath("La ruta contiene barras invertidas.")
        }
        guard !trimmed.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
            throw FileReplaceError.unsafePath("La ruta contiene caracteres de control.")
        }
        var standardized = (trimmed as NSString).standardizingPath
        if standardized.hasPrefix("/var/") {
            standardized = "/private" + standardized
        }
        let components = standardized.split(separator: "/", omittingEmptySubsequences: false)
        if components.contains("..") || components.contains(".") {
            throw FileReplaceError.unsafePath("La ruta contiene componentes «.» o «..».")
        }
        guard standardized != "/" else {
            throw FileReplaceError.unsafePath("La raíz del sistema no es un destino válido.")
        }
        return standardized
    }

    /// Resuelve el contenedor del bundle y ejecuta `body` con un grant writable
    /// (o de solo lectura) de la raíz. La resolución en sí no requiere token;
    /// la comprobación de que el root existe/es carpeta se hace DENTRO del grant
    /// para que `lstat` funcione en `worse_query` (A-2). Si el root cacheado ya
    /// no existe se invalida `ContainerResolver` y se reintenta una vez (M-6).
    private static func withContainerRoot<T>(
        bundleID: String,
        writable: Bool = true,
        _ body: (String) throws -> T
    ) throws -> T {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw FileReplaceError.unsafePath("Falta el identificador de la app destino.")
        }
        // Un reintento único tras invalidar la caché del resolver (M-6).
        for attempt in 0..<2 {
            let root: String
            do {
                let url = try ContainerResolver.resolve(bundleID: trimmed)
                root = normalizedPath(url.path)
            } catch {
                throw FileReplaceError.unsafePath(
                    "No se pudo verificar el contenedor de \(trimmed). Abre la app una vez y vuelve a intentarlo."
                )
            }
            do {
                return try GrantRetry.withGrant(path: root, writable: writable) {
                    switch entryKind(atPath: root) {
                    case .directory:
                        return try body(root)
                    case .missing:
                        throw StaleContainerRoot()
                    case .unreadable:
                        throw FileReplaceError.unsafePath(
                            "No se pudo verificar el contenedor de \(trimmed) (permiso denegado). Reinicia el acceso del motor en Diagnóstico y vuelve a intentarlo."
                        )
                    case .symbolicLink, .regular, .other:
                        throw FileReplaceError.unsafePath(
                            "La ruta del contenedor de \(trimmed) no es una carpeta normal."
                        )
                    }
                }
            } catch is StaleContainerRoot {
                ContainerResolver.invalidate(bundleID: trimmed)
                if attempt == 1 {
                    throw FileReplaceError.unsafePath(
                        "El contenedor de \(trimmed) cambió o ya no existe. Abre la app destino y vuelve a intentarlo."
                    )
                }
            }
        }
        // Sólo se alcanza si las dos vueltas se quedaron en «root obsoleto».
        throw FileReplaceError.unsafePath(
            "El contenedor de \(trimmed) cambió o ya no existe. Abre la app destino y vuelve a intentarlo."
        )
    }

    /// Valida que la ruta destino sea absoluta, quede dentro del contenedor y
    /// que los componentes intermedios (los que se pueden comprobar) sean
    /// carpetas normales y no enlaces simbólicos. Debe llamarse DENTRO del
    /// grant de la raíz: un fallo de `lstat` que no sea ENOENT se considera
    /// error (fail-closed) y nunca se salta la validación (A-2).
    private static func validatedTargetURL(_ rawPath: String, containerRoot: String) throws -> URL {
        let canonical = try canonicalPath(rawPath)
        guard canonical != containerRoot else {
            throw FileReplaceError.unsafePath("El destino no puede ser la raíz del contenedor.")
        }
        guard canonical.hasPrefix(containerRoot + "/") else {
            throw FileReplaceError.unsafePath("El destino queda fuera del contenedor de la app.")
        }
        let relative = String(canonical.dropFirst(containerRoot.count + 1))
        let components = relative.split(separator: "/", omittingEmptySubsequences: false)
        guard !components.isEmpty, components.allSatisfy({ !$0.isEmpty }) else {
            throw FileReplaceError.unsafePath("La ruta destino no es válida.")
        }
        var current = containerRoot
        for component in components.dropLast() {
            current += "/" + String(component)
            var info = stat()
            if lstat(current, &info) != 0 {
                if errno == ENOENT {
                    // Ancestro inexistente: los descendientes tampoco pueden
                    // existir (salvo carrera); no hay nodo que validar.
                    break
                }
                throw FileReplaceError.unsafePath(
                    "No se pudo verificar la ruta (permiso denegado): \(current)"
                )
            }
            let mode = info.st_mode & S_IFMT
            if mode == S_IFLNK {
                throw FileReplaceError.unsafePath("La ruta contiene un enlace simbólico: \(current)")
            }
            if mode != S_IFDIR {
                throw FileReplaceError.unsafePath("Un componente de la ruta no es una carpeta: \(current)")
            }
        }
        return URL(fileURLWithPath: canonical, isDirectory: false)
    }

    /// Valida que `record.backupPath` sea un archivo directo de
    /// `Documents/JARVIS/FileReplaceBackups` (prefijo exacto + nombre sin «/»)
    /// y que siga siendo un archivo regular. Impide que un registro manipulado
    /// copie hacia el contenedor un archivo arbitrario de la app (M-5c/A-2).
    private static func validatedBackupURL(_ rawPath: String) throws -> URL {
        let backupPath = normalizedPath(rawPath)
        let backupRoot = normalizedPath(backupDirectory.path)
        guard !backupPath.isEmpty, backupPath.hasPrefix(backupRoot + "/") else {
            throw FileReplaceError.sourceMissing
        }
        let parentPath = (backupPath as NSString).deletingLastPathComponent
        guard parentPath == backupRoot else {
            throw FileReplaceError.sourceMissing
        }
        let name = (backupPath as NSString).lastPathComponent
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else {
            throw FileReplaceError.sourceMissing
        }
        switch entryKind(atPath: backupPath) {
        case .regular:
            return URL(fileURLWithPath: backupPath, isDirectory: false)
        case .missing:
            throw FileReplaceError.sourceMissing
        default:
            // symlink / carpeta / otro tipo: no se sigue ni se copia.
            throw FileReplaceError.backupFailed
        }
    }
}
