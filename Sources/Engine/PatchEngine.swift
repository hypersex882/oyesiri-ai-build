import CommonCrypto
import CryptoKit
import Darwin
import Foundation

/// Paquete preparado en memoria (nunca se guarda en disco).
struct PreparedPatchPackage {
    let label: String
    let project: EnginePatchProject
    let sha256: String
}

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

    var errorDescription: String? {
        switch self {
        case .unsupportedOS(let detail):
            return "Este iOS no es compatible con la inyección: \(detail)."
        case .missingAppGroup:
            return "Falta el App Group en la firma. iOS 26.7+ y 27.x lo necesitan para inyectar."
        case .accessDenied:
            return "No se pudo obtener acceso al contenedor de Free Fire."
        case .containerUnavailable(let bundleID):
            return "No se encontró el contenedor de \(bundleID). ¿Está instalado el juego?"
        case .containerUnavailableDetail(let detail):
            return detail
        case .containerChanged(let bundleID):
            return "El contenedor de \(bundleID) cambió desde que se preparó el paquete (¿reinstalaste el juego?). Vuelve a preparar y pulsa ACTIVAR en el partido."
        case .unsafePath:
            return "El paquete contiene una ruta no segura."
        case .alreadyActive:
            return "Ya hay parches aplicados. Desactiva antes de volver a activar."
        case .noPreparedSession:
            return "No hay una preparación lista. Vuelve a intentarlo."
        case .invalidPackage:
            return "El paquete del servidor no es válido."
        case .writeFailed(let detail):
            return "No se pudo escribir el parche: \(detail)"
        case .restoreFailed(let detail):
            return "No se pudo restaurar el original: \(detail)"
        }
    }
}

/// Aplica/restaura paquetes .3106 con backup y journal, sin dejar archivos
/// del parche en la app.
///
/// GPLv3: el motor de acceso al sandbox deriva de 3106 (GPLv3) y de
/// worse_query/bad_query (GPLv3). Ver THIRD-PARTY-NOTICES.md.
final class SandboxPatchEngine {
    static let shared = SandboxPatchEngine()

    private struct Record: Codable {
        let ruleID: UUID
        let bundleID: String
        let relativePath: String
        let originalExisted: Bool
        let backupFilename: String?
        let originalSHA256: String?
        let replacementSHA256: String
    }

    private struct DirectoryRecord: Codable {
        let bundleID: String
        let relativePath: String
    }

    private struct Journal: Codable {
        let schemaVersion: Int
        let transactionID: UUID
        var status: String // prepared | active
        let createdAt: Date
        let packageIDs: [UUID]
        let records: [Record]
        var createdDirectories: [DirectoryRecord]
        /// Huella del contenedor (st_dev-st_ino) por bundle al preparar.
        /// Sirve para detectar que el juego se reinstaló entre preparar y activar.
        var containerFingerprints: [String: String]? = nil
    }

    private let fileManager = FileManager.default
    private let stateLock = NSLock()

    // MARK: - Rutas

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
            return root
        }
    }

    private var journalURL: URL { (try? engineRoot)?.appendingPathComponent("journal.json") ?? URL(fileURLWithPath: "/dev/null") }
    private var backupsRoot: URL { (try? engineRoot)?.appendingPathComponent("Backups", isDirectory: true) ?? URL(fileURLWithPath: "/tmp") }

    var hasJournal: Bool {
        fileManager.fileExists(atPath: journalURL.path)
    }

    var isActive: Bool {
        (try? readJournal())?.status == "active"
    }

    // MARK: - API

    /// Resuelve contenedores, hace backup de los originales y deja todo listo.
    /// No escribe ningún parche todavía.
    func prepare(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }

        let backend = ExploitSupport.backend
        guard backend != .unsupported else {
            if backend == .worseQuery {
                throw PatchEngineError.missingAppGroup
            }
            throw PatchEngineError.unsupportedOS(ExploitSupport.backendDescription)
        }
        guard !hasJournal else { throw PatchEngineError.alreadyActive }
        guard !packages.isEmpty else { throw PatchEngineError.invalidPackage }

        let transactionID = UUID()
        let txnDir = backupsRoot.appendingPathComponent(transactionID.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: txnDir, withIntermediateDirectories: true)

        var records: [Record] = []
        var leases: [(bundleID: String, handle: Int64)] = []
        var fingerprints: [String: String] = [:]
        defer { leases.forEach { ExploitSupport.release($0.handle) } }

        do {
            let bundleIDs = orderedBundleIDs(packages: packages)
            try bundleIDs.forEach { bundleID in
                let root = try ContainerResolver.resolve(bundleID: bundleID)
                let handle = GrantRetry.grant(path: root.path, writable: true)
                guard handle >= 0 || ExploitSupport.backend == .badQuery else {
                    throw PatchEngineError.accessDenied
                }
                leases.append((bundleID, handle))
                fingerprints[bundleID] = containerFingerprint(root)
            }

            // IMPORTANTE: la preparación NO escribe nada en el contenedor del
            // juego. Solo resuelve rutas y copia los originales al almacén de
            // la app. Los directorios que falten se crean al pulsar ACTIVAR.
            for package in packages {
                for rule in package.project.rules {
                    let root = try ContainerResolver.resolve(bundleID: rule.bundleID)
                    let target = try safeTarget(root: root, relativePath: rule.relativePath)
                    let existed = fileManager.fileExists(atPath: target.path)
                    var backupName: String?
                    var originalSHA: String?
                    if existed {
                        let backup = txnDir.appendingPathComponent("\(rule.id.uuidString).bak")
                        if fileManager.fileExists(atPath: backup.path) {
                            try? fileManager.removeItem(at: backup)
                        }
                        try fileManager.copyItem(at: target, to: backup)
                        backupName = backup.lastPathComponent
                        let originalData = try Data(contentsOf: backup, options: .mappedIfSafe)
                        originalSHA = Self.sha256(originalData)
                    }
                    records.append(
                        Record(
                            ruleID: rule.id,
                            bundleID: rule.bundleID,
                            relativePath: rule.relativePath,
                            originalExisted: existed,
                            backupFilename: backupName,
                            originalSHA256: originalSHA,
                            replacementSHA256: Self.sha256(rule.replacementData)
                        )
                    )
                }
            }

            let journal = Journal(
                schemaVersion: 2,
                transactionID: transactionID,
                status: "prepared",
                createdAt: Date(),
                packageIDs: packages.map(\.project.id),
                records: records,
                createdDirectories: [],
                containerFingerprints: fingerprints
            )
            try writeJournal(journal)
        } catch {
            cleanup(txnDir: txnDir, createdDirectories: [])
            throw error
        }
    }

    /// Aplica los reemplazos ya preparados. Rápido (solo escrituras).
    /// Los directorios que falten se crean aquí, no en la preparación.
    func activatePrepared(packages: [PreparedPatchPackage]) throws {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard var journal = try? readJournal(), journal.status == "prepared" else {
            throw PatchEngineError.noPreparedSession
        }
        guard Set(journal.packageIDs) == Set(packages.map(\.project.id)) else {
            throw PatchEngineError.noPreparedSession
        }

        var rules: [UUID: EnginePatchRule] = [:]
        for package in packages {
            for rule in package.project.rules { rules[rule.id] = rule }
        }

        var leases: [(bundleID: String, handle: Int64)] = []
        var written: [Record] = []
        defer { leases.forEach { ExploitSupport.release($0.handle) } }
        do {
            // 1) El contenedor debe ser el mismo que se preparó.
            if let fingerprints = journal.containerFingerprints, !fingerprints.isEmpty {
                for (bundleID, expected) in fingerprints {
                    let root = try ContainerResolver.resolve(bundleID: bundleID)
                    if containerFingerprint(root) != expected {
                        throw PatchEngineError.containerChanged(bundleID)
                    }
                }
            }

            // 2) Accesso por contenedor con reintento de caché/tokens.
            for bundleID in Set(journal.records.map(\.bundleID)).sorted() {
                let root = try ContainerResolver.resolve(bundleID: bundleID)
                let handle = GrantRetry.grant(path: root.path, writable: true)
                guard handle >= 0 || ExploitSupport.backend == .badQuery else {
                    throw PatchEngineError.accessDenied
                }
                leases.append((bundleID, handle))
            }

            // 3) Directorios que falten: se crean ahora y quedan en el journal
            //    para poder borrarlos al restaurar.
            var created: [DirectoryRecord] = []
            for package in packages {
                for directory in package.project.directories {
                    let root = try ContainerResolver.resolve(bundleID: directory.bundleID)
                    let target = try safeTarget(root: root, relativePath: directory.relativePath)
                    if !fileManager.fileExists(atPath: target.path) {
                        for url in missingDirectories(from: root, to: target) {
                            try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
                            created.append(
                                DirectoryRecord(
                                    bundleID: directory.bundleID,
                                    relativePath: relativePath(from: root, to: url)
                                )
                            )
                        }
                    }
                }
            }
            for record in journal.records {
                let root = try ContainerResolver.resolve(bundleID: record.bundleID)
                let target = try safeTarget(root: root, relativePath: record.relativePath)
                let parent = target.deletingLastPathComponent()
                if !fileManager.fileExists(atPath: parent.path) {
                    for url in missingDirectories(from: root, to: parent) {
                        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
                        created.append(
                            DirectoryRecord(
                                bundleID: record.bundleID,
                                relativePath: relativePath(from: root, to: url)
                            )
                        )
                    }
                }
            }
            if !created.isEmpty {
                journal.createdDirectories = created
                try writeJournal(journal)
            }

            // 4) Escritura in-place verificada, con grant del directorio destino
            //    y un reintento ante EPERM/EACCES.
            for record in journal.records {
                guard let rule = rules[record.ruleID] else {
                    throw PatchEngineError.invalidPackage
                }
                let root = try ContainerResolver.resolve(bundleID: record.bundleID)
                let target = try safeTarget(root: root, relativePath: record.relativePath)
                let parentHandle = GrantRetry.grant(
                    path: target.deletingLastPathComponent().path,
                    writable: true
                )
                defer { if parentHandle >= 0 { ExploitSupport.release(parentHandle) } }
                try GrantRetry.retryWrite {
                    try writeReplacement(rule.replacementData, to: target)
                }
                let verify = try Data(contentsOf: target, options: .mappedIfSafe)
                guard Self.sha256(verify) == record.replacementSHA256 else {
                    throw PatchEngineError.writeFailed("verificación fallida")
                }
                written.append(record)
            }

            journal.status = "active"
            try writeJournal(journal)
        } catch {
            rollback(records: written, journal: journal)
            throw error
        }
    }

    /// Restaura los originales y borra backups/journal.
    func restore() throws {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard let journal = try? readJournal() else { return }
        var leases: [(bundleID: String, handle: Int64)] = []
        defer { leases.forEach { ExploitSupport.release($0.handle) } }
        do {
            for bundleID in Set(journal.records.map(\.bundleID)) {
                let root = try ContainerResolver.resolve(bundleID: bundleID)
                let handle = GrantRetry.grant(path: root.path, writable: true)
                if handle >= 0 || ExploitSupport.backend == .badQuery {
                    leases.append((bundleID, handle))
                }
            }

            var failures: [String] = []
            for record in journal.records.reversed() {
                do {
                    let root = try ContainerResolver.resolve(bundleID: record.bundleID)
                    let target = try safeTarget(root: root, relativePath: record.relativePath)
                    if record.originalExisted, let backup = record.backupFilename {
                        let backupURL = backupsRoot
                            .appendingPathComponent(journal.transactionID.uuidString, isDirectory: true)
                            .appendingPathComponent(backup)
                        let data = try Data(contentsOf: backupURL, options: .mappedIfSafe)
                        let parentHandle = GrantRetry.grant(
                            path: target.deletingLastPathComponent().path,
                            writable: true
                        )
                        defer { if parentHandle >= 0 { ExploitSupport.release(parentHandle) } }
                        try GrantRetry.retryWrite {
                            try writeReplacement(data, to: target)
                        }
                        if let expected = record.originalSHA256 {
                            let check = try Data(contentsOf: target, options: .mappedIfSafe)
                            if Self.sha256(check) != expected {
                                failures.append(record.relativePath)
                            }
                        }
                    } else if fileManager.fileExists(atPath: target.path) {
                        try fileManager.removeItem(at: target)
                    }
                } catch {
                    failures.append(record.relativePath)
                }
            }

            removeCreatedDirectories(journal.createdDirectories)
            let txnDir = backupsRoot.appendingPathComponent(journal.transactionID.uuidString, isDirectory: true)
            try? fileManager.removeItem(at: txnDir)
            try? fileManager.removeItem(at: journalURL)

            if !failures.isEmpty {
                throw PatchEngineError.restoreFailed(failures.prefix(3).joined(separator: ", "))
            }
        }
    }

    /// Al arrancar: si quedó una sesión activa, restaura el juego por seguridad.
    /// Si quedó una preparación a medias, borra los backups.
    @discardableResult
    func recoverIfNeeded() -> Bool {
        guard let journal = try? readJournal() else { return false }
        if journal.status == "active" {
            try? restore()
            return true
        }
        let txnDir = backupsRoot.appendingPathComponent(journal.transactionID.uuidString, isDirectory: true)
        try? fileManager.removeItem(at: txnDir)
        try? fileManager.removeItem(at: journalURL)
        return true
    }

    func discardPrepared() {
        guard let journal = try? readJournal() else { return }
        let txnDir = backupsRoot.appendingPathComponent(journal.transactionID.uuidString, isDirectory: true)
        try? fileManager.removeItem(at: txnDir)
        try? fileManager.removeItem(at: journalURL)
    }

    // MARK: - Escritura / rollback

    /// Escritura in-place (sin archivo temporal ni rename en el contenedor del
    /// juego). Si el filesystem la rechaza, cae al modo atómico.
    private func writeReplacement(_ data: Data, to target: URL) throws {
        do {
            try data.write(to: target, options: [])
        } catch {
            try data.write(to: target, options: .atomic)
        }
    }

    /// Huella estable del contenedor: dispositivo + inodo. Detecta reinstalaciones
    /// entre la preparación y la activación.
    private func containerFingerprint(_ root: URL) -> String {
        var info = stat()
        guard stat(root.path, &info) == 0 else { return "unknown" }
        return "\(info.st_dev)-\(info.st_ino)"
    }

    private func rollback(records: [Record], journal: Journal) {
        let txnDir = backupsRoot.appendingPathComponent(journal.transactionID.uuidString, isDirectory: true)
        for record in records.reversed() {
            guard let root = try? ContainerResolver.resolve(bundleID: record.bundleID),
                  let target = try? safeTarget(root: root, relativePath: record.relativePath) else { continue }
            if record.originalExisted, let backup = record.backupFilename,
               let data = try? Data(contentsOf: txnDir.appendingPathComponent(backup)) {
                try? writeReplacement(data, to: target)
            } else {
                try? fileManager.removeItem(at: target)
            }
        }
        removeCreatedDirectories(journal.createdDirectories)
        try? fileManager.removeItem(at: txnDir)
        try? fileManager.removeItem(at: journalURL)
    }

    private func cleanup(txnDir: URL, createdDirectories: [DirectoryRecord]) {
        removeCreatedDirectories(createdDirectories)
        try? fileManager.removeItem(at: txnDir)
        try? fileManager.removeItem(at: journalURL)
    }

    private func removeCreatedDirectories(_ directories: [DirectoryRecord]) {
        for directory in directories.reversed() {
            guard let root = try? ContainerResolver.resolve(bundleID: directory.bundleID) else { continue }
            let url = root.appendingPathComponent(directory.relativePath, isDirectory: true)
            try? fileManager.removeItem(at: url)
        }
    }

    // MARK: - Journal

    private func readJournal() throws -> Journal {
        let data = try Data(contentsOf: journalURL)
        return try JSONDecoder().decode(Journal.self, from: data)
    }

    private func writeJournal(_ journal: Journal) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(journal)
        try fileManager.createDirectory(at: backupsRoot, withIntermediateDirectories: true)
        let tmp = journalURL.appendingPathExtension("tmp")
        try data.write(to: tmp, options: .atomic)
        try? fileManager.removeItem(at: journalURL)
        try fileManager.moveItem(at: tmp, to: journalURL)
    }

    // MARK: - Utilidades

    private func orderedBundleIDs(packages: [PreparedPatchPackage]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for package in packages {
            for bundleID in package.project.allBundleIdentifiers where seen.insert(bundleID).inserted {
                result.append(bundleID)
            }
        }
        return result
    }

    private func safeTarget(root: URL, relativePath: String) throws -> URL {
        guard !relativePath.hasPrefix("/"),
              !relativePath.contains("\\"),
              !relativePath.contains(".."),
              !relativePath.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
            throw PatchEngineError.unsafePath
        }
        let components = relativePath.split(separator: "/", omittingEmptySubsequences: false)
        guard !components.isEmpty,
              components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else {
            throw PatchEngineError.unsafePath
        }
        let target = root.appendingPathComponent(relativePath).standardizedFileURL
        guard target.path.hasPrefix(root.standardizedFileURL.path + "/") else {
            throw PatchEngineError.unsafePath
        }
        return target
    }

    private func missingDirectories(from root: URL, to parent: URL) -> [URL] {
        var missing: [URL] = []
        var current = parent
        let rootPath = root.standardizedFileURL.path
        while current.standardizedFileURL.path != rootPath,
              !fileManager.fileExists(atPath: current.path) {
            missing.append(current)
            current = current.deletingLastPathComponent()
        }
        return missing.reversed()
    }

    private func relativePath(from root: URL, to url: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(rootPath + "/") else { return url.lastPathComponent }
        return String(path.dropFirst(rootPath.count + 1))
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
