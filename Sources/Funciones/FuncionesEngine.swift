import Combine
import CryptoKit
import Darwin
import Foundation

// MARK: - Motor real de la pestaña «Funciones»
//
// Construido sobre el motor de JARVIS (`ExploitSupport`, `ContainerResolver`,
// `SandboxPatchEngine`) para que las herramientas operen de verdad sobre los
// contenedores resueltos. Nada de datos mock.

/// Vista previa del contenido de un archivo.
struct FilePreview {
    enum Kind: String {
        case text = "Texto"
        case plist = "Property List"
        case image = "Imagen"
        case binary = "Binario"
        case empty = "Vacío"
        case tooLarge = "Demasiado grande"
    }

    let kind: Kind
    let text: String
    let data: Data
    let detail: String
}

/// Utilidades del dispositivo para la sección «Dispositivo».
enum FuncionesDevice {
    static var systemVersion: String {
        ProcessInfo.processInfo.operatingSystemVersionString
    }

    static var build: String {
        var size = 0
        sysctlbyname("kern.osversion", nil, &size, nil, 0)
        guard size > 0 else { return "—" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("kern.osversion", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }

    static var machine: String {
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        guard size > 0 else { return "—" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.machine", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }

    static var chipFamily: String {
        var family: UInt32 = 0
        var size = MemoryLayout<UInt32>.size
        sysctlbyname("hw.cpufamily", &family, &size, nil, 0)
        switch family {
        case 0x67CEEE93: return "A10 (Hurricane)"
        case 0x1D9CE3D9: return "A11 (Monsoon)"
        case 0x07D34B9F: return "A12 (Vortex)"
        case 0x462504D2: return "A13 (Lightning)"
        case 0x0010E4B8: return "A14 (Icestorm)"
        case 0x9F7A6D6E: return "A15 (Avalanche)"
        case 0x320E6A24: return "A16 (Everest)"
        case 0xD68A3C5A: return "A17 (Coll)"
        default:
            if family == 0 { return "Desconocido" }
            return String(format: "0x%08X", family)
        }
    }
}

/// Estado y operaciones del hub de Funciones. Singleton: las pantallas
/// comparten el mismo catálogo, los mismos diagnósticos y las mismas copias.
final class FuncionesEngine: ObservableObject {
    static let shared = FuncionesEngine()

    // MARK: Estado publicado

    @Published private(set) var assessment = SupportAssessment(
        supported: false,
        headline: "Comprobando",
        backendLabel: "—",
        reason: "Leyendo el entorno…",
        verifiedRanges: []
    )
    @Published private(set) var gestalt = GestaltInfo(
        regionCode: "—",
        regionInfo: "—",
        productType: "—",
        deviceClass: "—",
        buildVersion: "—",
        available: false
    )
    @Published private(set) var containers: [ContainerItem] = []
    @Published private(set) var isLoadingContainers = false
    @Published private(set) var containerStatus = "Sin cargar"

    @Published private(set) var cacheItems: [CacheItem] = []
    @Published private(set) var totalCacheBytes: Int64 = 0
    @Published private(set) var isScanningCache = false
    @Published private(set) var cacheStatus = "Sin escanear"
    @Published private(set) var isCleaningCache = false

    @Published private(set) var backups: [BackupItem] = []
    @Published private(set) var backupProgress: Double = 0
    @Published private(set) var backupStatus = ""
    @Published private(set) var isWorkingBackup = false

    @Published private(set) var packages: [LocalPackage] = []
    @Published private(set) var packageStatus = ""
    @Published private(set) var isWorkingPackage = false

    @Published private(set) var share = ShareSession()
    @Published private(set) var isWorkingDiagnostics = false
    @Published private(set) var lastError: String?

    private let fileManager = FileManager.default
    private var shareServer: ShareServer? = nil

    // MARK: Rutas propias

    private var baseRoot: URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("JARVIS/Funciones", isDirectory: true)
    }

    var backupsDirectory: URL { baseRoot.appendingPathComponent("Copias", isDirectory: true) }
    var packagesDirectory: URL { baseRoot.appendingPathComponent("Paquetes", isDirectory: true) }
    var shareDirectory: URL { baseRoot.appendingPathComponent("WiFi", isDirectory: true) }

    private init() {
        createDirectories()
        refreshAssessment()
        refreshGestalt()
        reloadBackups()
        reloadPackages()
    }

    private func createDirectories() {
        for url in [baseRoot, backupsDirectory, packagesDirectory, shareDirectory] {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    // MARK: - Entorno y compatibilidad

    func refreshAll() {
        refreshAssessment()
        refreshGestalt()
    }

    func refreshAssessment() {
        assessment = FuncionesEngine.assessSupport()
    }

    static func assessSupport() -> SupportAssessment {
        let version = SupportPolicy.iosVersion
        let build = SupportPolicy.iosBuild
        let backend = SupportPolicy.backendKind
        let supported = SupportPolicy.isSupported
        var ranges = SupportPolicy.verifiedRanges.map { item in
            (item.supported ? "✓ " : "✗ ") + item.label
        }
        let deviceLine = "Este dispositivo: iOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion) (\(build))"
        ranges.insert(deviceLine, at: 0)
        let reason: String
        if let rejection = SupportPolicy.rejectionReason {
            reason = rejection
        } else if backend == .badQuery {
            reason = "Acceso por motor A. No necesita App Group."
        } else {
            reason = "Acceso por worse_query con App Group detectado."
        }
        let headline: String
        if supported {
            headline = "SOPORTADO"
        } else if version.majorVersion == 26 || version.majorVersion == 27 {
            headline = "SIN ACCESO"
        } else {
            headline = "NO SOPORTADO"
        }
        return SupportAssessment(
            supported: supported,
            headline: headline,
            backendLabel: SupportPolicy.backendDescription,
            reason: reason,
            verifiedRanges: ranges
        )
    }

    func refreshGestalt() {
        // Build pública: sin API privada MobileGestalt. Solo datos públicos.
        gestalt = GestaltInfo(
            regionCode: "—",
            regionInfo: "—",
            productType: FuncionesDevice.machine,
            deviceClass: "—",
            buildVersion: FuncionesDevice.build,
            available: false
        )
    }

    // MARK: - Contenedores

    func reloadContainers(force: Bool = false) async {
        if isLoadingContainers { return }
        isLoadingContainers = true
        containerStatus = "Buscando contenedores…"
        let result = await Task.detached(priority: .userInitiated) { () -> [ContainerItem] in
            FuncionesEngine.discoverContainers()
        }.value
        await MainActor.run {
            self.containers = result
            self.isLoadingContainers = false
            self.containerStatus = result.isEmpty
                ? "No se encontraron contenedores. Revisa la firma con App Group."
                : "\(result.count) contenedores"
        }
    }

    /// Catálogo real de contenedores: mapa de worse_query → MCM → metadata.
    private static func discoverContainers() -> [ContainerItem] {
        var map: [String: String] = [:]
        do {
            let mapped = ExploitSupport.identifierPaths()
            for (identifier, rawPath) in mapped {
                guard let path = normalizedContainerPath(rawPath) else { continue }
                map[identifier] = path
            }
        }
        var enumerationError: NSString?
        let identifiers = (MCMEnumerateIdentifiersForClass(2, 4_096, &enumerationError) as? [String]) ?? []
        for identifier in identifiers where map[identifier] == nil {
            var error: NSString?
            if let raw = MCMContainerPathForIdentifier(2, identifier, false, &error),
               let path = normalizedContainerPath(raw) {
                map[identifier] = path
            }
        }
        if map.count < 5 {
            scanContainerMetadata(into: &map)
        }
        return map
            .map { entry in
                ContainerItem(
                    bundleID: entry.key,
                    displayName: friendlyName(entry.key),
                    path: entry.value,
                    isGame: isGameIdentifier(entry.key)
                )
            }
            .sorted { lhs, rhs in
                if lhs.isGame != rhs.isGame { return lhs.isGame }
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
    }

    private static func normalizedContainerPath(_ raw: String) -> String? {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("/var/") { path = "/private" + path }
        guard path.contains("/Containers/Data/Application/") else { return nil }
        let last = (path as NSString).lastPathComponent
        guard UUID(uuidString: last) != nil else { return nil }
        return path
    }

    private static func scanContainerMetadata(into map: inout [String: String]) {
        let roots = [
            "/private/var/mobile/Containers/Data/Application",
            "/var/mobile/Containers/Data/Application"
        ]
        for root in roots {
            let handle = ExploitSupport.grant(path: root, writable: false)
            defer { if handle >= 0 { ExploitSupport.release(handle) } }
            var names = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
            if names.isEmpty { names = badQueryDirectoryList(root) }
            for name in names {
                guard UUID(uuidString: name) != nil else { continue }
                let container = root + "/" + name
                let metadataPath = container + "/.com.apple.mobile_container_manager.metadata.plist"
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: metadataPath)),
                      let plist = try? PropertyListSerialization.propertyList(
                        from: data, options: [], format: nil
                      ) as? [String: Any],
                      let identifier = plist["MCMMetadataIdentifier"] as? String,
                      !identifier.isEmpty else { continue }
                if map[identifier] == nil {
                    map[identifier] = container
                }
            }
        }
    }

    private static func badQueryDirectoryList(_ path: String) -> [String] {
        var utf8 = path.utf8CString
        let pointer: UnsafeMutablePointer<CChar>? = utf8.withUnsafeMutableBufferPointer { buffer -> UnsafeMutablePointer<CChar>? in
            guard let base = buffer.baseAddress else { return nil }
            return bad_query_list(base, 2_000_000)
        }
        guard let pointer else { return [] }
        defer { free(UnsafeMutableRawPointer(pointer)) }
        return String(cString: pointer)
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
    }

    static func friendlyName(_ bundleID: String) -> String {
        let known: [String: String] = [
            "com.dts.freefireth": "Free Fire",
            "com.dts.freefiremax": "Free Fire MAX",
            "com.tencent.tmgp.sgame": "Honor of Kings",
            "com.garena.game.kgvn": "Garena KG",
            "com.apple.mobilesafari": "Safari",
            "com.apple.MobileSMS": "Mensajes",
            "com.apple.mobilemail": "Mail",
            "com.apple.MobileAddressBook": "Contactos",
            "com.apple.mobilenotes": "Notas",
            "com.apple.Photos": "Fotos",
            "com.apple.camera": "Cámara",
            "com.apple.Preferences": "Ajustes",
            "com.apple.AppStore": "App Store",
            "com.apple.Music": "Música",
            "com.apple.tv": "TV",
            "com.apple.Maps": "Mapas",
            "com.apple.MobileCal": "Calendario",
            "com.apple.reminders": "Recordatorios",
            "com.apple.Health": "Salud",
            "com.apple.weather": "Tiempo",
            "com.apple.DocumentsApp": "Archivos"
        ]
        if let name = known[bundleID] { return name }
        let lowered = bundleID.lowercased()
        if lowered.contains("freefire") { return lowered.contains("max") ? "Free Fire MAX" : "Free Fire" }
        if lowered.contains("garena") { return "Garena" }
        if lowered.hasSuffix(".app") { return bundleID }
        let tail = bundleID.components(separatedBy: ".").last ?? bundleID
        return tail.prefix(1).uppercased() + tail.dropFirst()
    }

    private static func isGameIdentifier(_ bundleID: String) -> Bool {
        let lowered = bundleID.lowercased()
        return lowered.contains("freefire") || lowered.contains("garena") || lowered.contains("dts.") || lowered.contains("tencent")
    }

    /// Tamaño aproximado de un contenedor con presupuesto (≈2,5 s).
    func measureContainer(_ container: ContainerItem) async -> Int64 {
        await Task.detached(priority: .utility) { () -> Int64 in
            FuncionesEngine.directorySize(container.path, budget: 2.5, maxFiles: 20_000)
        }.value
    }

    private static func directorySize(_ root: String, budget: TimeInterval, maxFiles: Int) -> Int64 {
        let deadline = Date().addingTimeInterval(budget)
        let handle = ExploitSupport.grant(path: root, writable: false)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        var total: Int64 = 0
        var files = 0
        let manager = FileManager.default
        guard let enumerator = manager.enumerator(atPath: root) else { return 0 }
        for case let relative as String in enumerator {
            if Date() > deadline || files >= maxFiles { break }
            files += 1
            let full = root + "/" + relative
            if let attributes = try? manager.attributesOfItem(atPath: full),
               let type = attributes[.type] as? FileAttributeType,
               type == .typeRegular,
               let size = attributes[.size] as? NSNumber {
                total += size.int64Value
            }
        }
        return total
    }

    // MARK: - Archivos

    /// Resuelve la ruta absoluta de una entrada relativa del contenedor.
    func absolutePath(container: ContainerItem, relativePath: String) throws -> String {
        let clean = relativePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if clean.contains("..") { throw FuncionesError.outsideContainer }
        if clean.isEmpty { return container.path }
        return container.path + "/" + clean
    }

    func listDirectory(container: ContainerItem, relativePath: String) throws -> [FsEntry] {
        let path = try absolutePath(container: container, relativePath: relativePath)
        let handle = ExploitSupport.grant(path: path, writable: false)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        var names = (try? fileManager.contentsOfDirectory(atPath: path)) ?? []
        if names.isEmpty && !fileManager.fileExists(atPath: path) {
            names = FuncionesEngine.badQueryDirectoryList(path)
        }
        var entries: [FsEntry] = []
        for name in names {
            if name == ".com.apple.mobile_container_manager.metadata.plist" { continue }
            let full = path + "/" + name
            var isDirectory = false
            var size: Int64 = 0
            var modified: Date?
            var permissions = "—"
            if let attributes = try? fileManager.attributesOfItem(atPath: full) {
                if let type = attributes[.type] as? FileAttributeType {
                    isDirectory = (type == .typeDirectory)
                }
                if let number = attributes[.size] as? NSNumber { size = number.int64Value }
                if let date = attributes[.modificationDate] as? Date { modified = date }
                if let mode = attributes[.posixPermissions] as? NSNumber {
                    permissions = String(mode.intValue, radix: 8)
                }
            } else {
                var directoryFlag: ObjCBool = false
                if fileManager.fileExists(atPath: full, isDirectory: &directoryFlag) {
                    isDirectory = directoryFlag.boolValue
                }
            }
            entries.append(
                FsEntry(
                    path: full,
                    name: name,
                    isDirectory: isDirectory,
                    size: size,
                    modified: modified,
                    permissions: permissions
                )
            )
        }
        return entries.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// Valida que una ruta absoluta pertenezca a un contenedor conocido.
    private func validatedContainerPath(for path: String) throws -> ContainerItem {
        guard let container = containers.first(where: { path.hasPrefix($0.path + "/") }) else {
            throw FuncionesError.outsideContainer
        }
        return container
    }

    func readPreview(_ entry: FsEntry, maxBytes: Int = 262_144) throws -> FilePreview {
        let container = try validatedContainerPath(for: entry.path)
        _ = container
        if entry.isDirectory {
            throw FuncionesError.io("La entrada es una carpeta.")
        }
        if entry.size > Int64(maxBytes) {
            let handle = ExploitSupport.grant(path: entry.path, writable: false)
            defer { if handle >= 0 { ExploitSupport.release(handle) } }
            let prefix = (try? Data(contentsOf: URL(fileURLWithPath: entry.path), options: .alwaysMapped))?.prefix(maxBytes) ?? Data()
            let text = String(decoding: prefix, as: UTF8.self)
                .replacingOccurrences(of: "\u{0}", with: ".")
            return FilePreview(
                kind: .tooLarge,
                text: text,
                data: Data(prefix),
                detail: "Solo se muestran los primeros \(Formatting.bytes(Int64(maxBytes)))."
            )
        }
        let handle = ExploitSupport.grant(path: entry.path, writable: false)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        let data = try Data(contentsOf: URL(fileURLWithPath: entry.path))
        if data.isEmpty {
            return FilePreview(kind: .empty, text: "", data: data, detail: "Archivo vacío.")
        }
        if let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           let jsonData = try? JSONSerialization.data(withJSONObject: FuncionesEngine.jsonSafe(plist), options: [.prettyPrinted, .sortedKeys]),
           let jsonText = String(data: jsonData, encoding: .utf8) {
            return FilePreview(kind: .plist, text: jsonText, data: data, detail: "Property list convertida a JSON.")
        }
        let lowered = entry.name.lowercased()
        if lowered.hasSuffix(".png") || lowered.hasSuffix(".jpg") || lowered.hasSuffix(".jpeg") || lowered.hasSuffix(".webp") {
            return FilePreview(kind: .image, text: "", data: data, detail: "Imagen de \(Formatting.bytes(Int64(data.count))).")
        }
        if let text = String(data: data, encoding: .utf8) {
            return FilePreview(kind: .text, text: text, data: data, detail: "Texto UTF-8.")
        }
        return FilePreview(
            kind: .binary,
            text: FuncionesEngine.hexDump(data, limit: 4096),
            data: data,
            detail: "Vista hexadecimal (primeros 4 KB de \(Formatting.bytes(Int64(data.count))))."
        )
    }

    static func hexDump(_ data: Data, limit: Int) -> String {
        let slice = data.prefix(limit)
        var lines: [String] = []
        var offset = 0
        let bytes = [UInt8](slice)
        while offset < bytes.count {
            let end = min(offset + 16, bytes.count)
            let chunk = bytes[offset..<end]
            let hex = chunk.map { String(format: "%02X", $0) }.joined(separator: " ")
            let padded = hex.count >= 47 ? hex : hex + String(repeating: " ", count: 47 - hex.count)
            let ascii = chunk.map { byte -> Character in
                if byte >= 32 && byte < 127 { return Character(UnicodeScalar(byte)) }
                return "."
            }
            let offsetText = String(format: "%08X  ", UInt32(truncatingIfNeeded: offset))
            lines.append(offsetText + padded + "  " + String(ascii))
            offset = end
        }
        return lines.joined(separator: "\n")
    }

    private static func jsonSafe(_ value: Any) -> Any {
        if let dict = value as? [String: Any] {
            var result: [String: Any] = [:]
            for (key, child) in dict { result[key] = jsonSafe(child) }
            return result
        }
        if let array = value as? [Any] {
            return array.map { jsonSafe($0) }
        }
        if let data = value as? Data {
            return "<\(data.count) bytes>"
        }
        if let date = value as? Date {
            return ISO8601DateFormatter().string(from: date)
        }
        return value
    }

    func delete(_ entry: FsEntry) throws {
        _ = try validatedContainerPath(for: entry.path)
        let containerPath = try validatedContainerPath(for: entry.path).path
        let handle = ExploitSupport.grant(path: containerPath, writable: true)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        do {
            try fileManager.removeItem(atPath: entry.path)
        } catch {
            throw FuncionesError.io(error.localizedDescription)
        }
    }

    func rename(_ entry: FsEntry, to newName: String) throws {
        _ = try validatedContainerPath(for: entry.path)
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("/") else {
            throw FuncionesError.io("Nombre no válido.")
        }
        let containerPath = try validatedContainerPath(for: entry.path).path
        let handle = ExploitSupport.grant(path: containerPath, writable: true)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        let destination = (entry.path as NSString).deletingLastPathComponent + "/" + clean
        do {
            try fileManager.moveItem(atPath: entry.path, toPath: destination)
        } catch {
            throw FuncionesError.io(error.localizedDescription)
        }
    }

    func createFolder(in container: ContainerItem, relativePath: String, name: String) throws {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("/") else {
            throw FuncionesError.io("Nombre no válido.")
        }
        let parent = try absolutePath(container: container, relativePath: relativePath)
        let handle = ExploitSupport.grant(path: container.path, writable: true)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        do {
            try fileManager.createDirectory(atPath: parent + "/" + clean, withIntermediateDirectories: false)
        } catch {
            throw FuncionesError.io(error.localizedDescription)
        }
    }

    func changePermissions(_ entry: FsEntry, octal: String) throws {
        _ = try validatedContainerPath(for: entry.path)
        guard let mode = Int(octal, radix: 8) else {
            throw FuncionesError.io("Permisos no válidos. Usa octal, por ejemplo 0644.")
        }
        let containerPath = try validatedContainerPath(for: entry.path).path
        let handle = ExploitSupport.grant(path: containerPath, writable: true)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        let result = chmod(entry.path, mode_t(mode))
        guard result == 0 else {
            throw FuncionesError.io("chmod falló (errno \(errno)).")
        }
    }

    /// Copia la entrada al directorio temporal para compartirla con el sistema.
    func exportCopy(_ entry: FsEntry) throws -> URL {
        _ = try validatedContainerPath(for: entry.path)
        let handle = ExploitSupport.grant(path: entry.path, writable: false)
        defer { if handle >= 0 { ExploitSupport.release(handle) } }
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisExport", isDirectory: true)
        try? FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        let destination = temp.appendingPathComponent(entry.name)
        try? FileManager.default.removeItem(at: destination)
        do {
            try FileManager.default.copyItem(at: URL(fileURLWithPath: entry.path), to: destination)
        } catch {
            throw FuncionesError.io(error.localizedDescription)
        }
        return destination
    }

    func noteError(_ error: Error) {
        lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    func clearError() {
        lastError = nil
    }

    // MARK: - Limpiador de caché

    /// Escanea `Library/Caches` y `tmp` de todos los contenedores resueltos.
    /// Solo lectura: mide con presupuesto para no bloquear la app.
    func scanCaches() async {
        if isScanningCache { return }
        isScanningCache = true
        cacheStatus = "Midiendo cachés…"
        let targets = containers
        let result = await Task.detached(priority: .userInitiated) { () -> [CacheItem] in
            var items: [CacheItem] = []
            let deadline = Date().addingTimeInterval(9)
            let manager = FileManager.default
            for container in targets {
                if Date() > deadline { break }
                let candidates: [(String, String)] = [
                    ("Library/Caches", "Caché"),
                    ("tmp", "Temporales")
                ]
                for (relative, title) in candidates {
                    let path = container.path + "/" + relative
                    let handle = ExploitSupport.grant(path: path, writable: false)
                    if handle < 0 && ExploitSupport.backend != .badQuery { continue }
                    defer { if handle >= 0 { ExploitSupport.release(handle) } }
                    guard manager.fileExists(atPath: path) else { continue }
                    let bytes = FuncionesEngine.directorySize(path, budget: 1.0, maxFiles: 8_000)
                    guard bytes > 0 else { continue }
                    items.append(
                        CacheItem(
                            path: path,
                            containerID: container.bundleID,
                            title: title,
                            bytes: bytes,
                            safe: true
                        )
                    )
                }
            }
            return items.sorted { $0.bytes > $1.bytes }
        }.value
        cacheItems = result
        totalCacheBytes = result.reduce(Int64(0)) { $0 + $1.bytes }
        cacheStatus = result.isEmpty
            ? "Sin caché que liberar"
            : "\(result.count) grupos · \(Formatting.bytes(totalCacheBytes))"
        isScanningCache = false
    }

    /// Borra el contenido de los grupos medidos (nunca el directorio raíz).
    /// Limpia todos los grupos medidos o solo los indicados por la UI.
    func cleanCaches(only selection: [CacheItem]? = nil) async -> Int64 {
        guard !isCleaningCache else { return 0 }
        isCleaningCache = true
        cacheStatus = "Liberando espacio…"
        let items = selection ?? cacheItems
        guard !items.isEmpty else {
            isCleaningCache = false
            return 0
        }
        let currentContainers = containers
        let freed = await Task.detached(priority: .userInitiated) { () -> Int64 in
            var freedBytes: Int64 = 0
            let manager = FileManager.default
            let protectedNames: Set<String> = [
                ".com.apple.mobile_container_manager.metadata.plist",
                ".wq-caches-preserved"
            ]
            for item in items {
                guard let container = currentContainers.first(where: { $0.bundleID == item.containerID }) else { continue }
                let handle = ExploitSupport.grant(path: container.path, writable: true)
                if handle < 0 && ExploitSupport.backend != .badQuery { continue }
                let names = (try? manager.contentsOfDirectory(atPath: item.path)) ?? []
                for name in names where !protectedNames.contains(name) {
                    let full = item.path + "/" + name
                    _ = try? manager.removeItem(atPath: full)
                }
                let after = FuncionesEngine.directorySize(item.path, budget: 0.8, maxFiles: 4_000)
                freedBytes += max(0, item.bytes - after)
                if handle >= 0 { ExploitSupport.release(handle) }
            }
            return freedBytes
        }.value
        isCleaningCache = false
        await rescanAfterClean()
        cacheStatus = freed > 0
            ? "Liberados \(Formatting.bytes(freed))"
            : "No se pudo liberar nada"
        return freed
    }

    /// Vuelve a medir solo lo que quedó tras la limpieza (sin bloquear la UI).
    private func rescanAfterClean() async {
        let items = cacheItems
        let remain = await Task.detached(priority: .utility) { () -> [CacheItem] in
            var result: [CacheItem] = []
            for item in items {
                let bytes = FuncionesEngine.directorySize(item.path, budget: 0.4, maxFiles: 1_500)
                if bytes > 0 {
                    result.append(
                        CacheItem(
                            path: item.path,
                            containerID: item.containerID,
                            title: item.title,
                            bytes: bytes,
                            safe: item.safe
                        )
                    )
                }
            }
            return result
        }.value
        cacheItems = remain
        totalCacheBytes = remain.reduce(Int64(0)) { $0 + $1.bytes }
    }

    // MARK: - Copias de seguridad

    func reloadBackups() {
        let manager = FileManager.default
        let folders = (try? manager.contentsOfDirectory(
            at: backupsDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var items: [BackupItem] = []
        for folder in folders {
            let manifest = folder.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifest),
                  let item = try? JSONDecoder().decode(BackupItem.self, from: data) else { continue }
            items.append(item)
        }
        backups = items.sorted { $0.date > $1.date }
    }

    /// Crea una copia de `Documents`, `Library/Preferences` y
    /// `Library/Application Support` de las apps seleccionadas.
    /// Límite de 350 MB por copia; los archivos de más de 100 MB se omiten.
    func createBackup(name: String, containerIDs: [String]) async -> String? {
        guard !isWorkingBackup else { return "Ya hay una copia en curso." }
        let selected = containers.filter { containerIDs.contains($0.bundleID) }
        guard !selected.isEmpty else { return "Selecciona al menos una app." }
        isWorkingBackup = true
        backupProgress = 0
        backupStatus = "Preparando la copia…"
        let identifier = FuncionesEngine.backupIdentifier(Date())
        let destination = backupsDirectory.appendingPathComponent(identifier, isDirectory: true)
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = await Task.detached(priority: .userInitiated) { () -> Result<BackupItem, Error> in
            do {
                let manager = FileManager.default
                try manager.createDirectory(at: destination, withIntermediateDirectories: true)
                let subtrees = ["Documents", "Library/Preferences", "Library/Application Support"]
                let maximumTotal: Int64 = 350 * 1024 * 1024
                let maximumFile: Int64 = 100 * 1024 * 1024
                var copiedBytes: Int64 = 0
                var fileCount = 0
                var savedContainers: [String] = []
                for (index, container) in selected.enumerated() {
                    DispatchQueue.main.async {
                        self.backupProgress = Double(index) / Double(max(1, selected.count))
                        self.backupStatus = "Copiando \(container.displayName)…"
                    }
                    let containerRoot = destination.appendingPathComponent(container.bundleID, isDirectory: true)
                    try? manager.createDirectory(at: containerRoot, withIntermediateDirectories: true)
                    let handle = ExploitSupport.grant(path: container.path, writable: false)
                    if handle < 0 && ExploitSupport.backend != .badQuery {
                        continue
                    }
                    for subtree in subtrees {
                        let source = container.path + "/" + subtree
                        guard manager.fileExists(atPath: source) else { continue }
                        guard let enumerator = manager.enumerator(atPath: source) else { continue }
                        for case let relative as String in enumerator {
                            if copiedBytes >= maximumTotal { break }
                            let sourcePath = source + "/" + relative
                            let attributes = try? manager.attributesOfItem(atPath: sourcePath)
                            let isDirectory = (attributes?[.type] as? FileAttributeType) == .typeDirectory
                            let destinationPath = containerRoot.appendingPathComponent(subtree + "/" + relative)
                            if isDirectory {
                                try? manager.createDirectory(at: destinationPath, withIntermediateDirectories: true)
                                continue
                            }
                            let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
                            if size > maximumFile { continue }
                            if copiedBytes + size > maximumTotal { continue }
                            try? manager.createDirectory(
                                at: destinationPath.deletingLastPathComponent(),
                                withIntermediateDirectories: true
                            )
                            if (try? manager.copyItem(atPath: sourcePath, toPath: destinationPath.path)) != nil {
                                copiedBytes += size
                                fileCount += 1
                            }
                        }
                    }
                    if handle >= 0 { ExploitSupport.release(handle) }
                    savedContainers.append(container.bundleID)
                }
                let item = BackupItem(
                    id: identifier,
                    name: cleanName.isEmpty ? "Copia \(Formatting.timestamp(Date()))" : cleanName,
                    date: Date(),
                    bytes: copiedBytes,
                    fileCount: fileCount,
                    containers: savedContainers
                )
                let data = try JSONEncoder().encode(item)
                try data.write(to: destination.appendingPathComponent("manifest.json"))
                return .success(item)
            } catch {
                return .failure(error)
            }
        }.value
        isWorkingBackup = false
        backupProgress = 0
        switch result {
        case .success(let item):
            backupStatus = "Copia creada · \(Formatting.bytes(item.bytes))"
            reloadBackups()
            return nil
        case .failure(let error):
            backupStatus = "Error al copiar"
            return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Restaura una copia. Antes guarda una copia automática del estado actual.
    func restoreBackup(_ backup: BackupItem) async -> String? {
        guard !isWorkingBackup else { return "Hay una operación en curso." }
        guard !backup.containers.isEmpty else { return "La copia está vacía." }
        if let error = await createBackup(name: "Antes de restaurar", containerIDs: backup.containers) {
            return "No se pudo crear la copia de seguridad previa: \(error)"
        }
        isWorkingBackup = true
        backupProgress = 0
        backupStatus = "Restaurando…"
        let sourceRoot = backupsDirectory.appendingPathComponent(backup.id, isDirectory: true)
        let currentContainers = containers
        let result = await Task.detached(priority: .userInitiated) { () -> String? in
            let manager = FileManager.default
            var restored = 0
            for (index, bundleID) in backup.containers.enumerated() {
                guard let container = currentContainers.first(where: { $0.bundleID == bundleID }) else { continue }
                let sourceContainer = sourceRoot.appendingPathComponent(bundleID, isDirectory: true)
                guard manager.fileExists(atPath: sourceContainer.path) else { continue }
                DispatchQueue.main.async {
                    self.backupProgress = Double(index) / Double(max(1, backup.containers.count))
                    self.backupStatus = "Restaurando \(container.displayName)…"
                }
                let handle = ExploitSupport.grant(path: container.path, writable: true)
                if handle < 0 && ExploitSupport.backend != .badQuery { continue }
                defer { if handle >= 0 { ExploitSupport.release(handle) } }
                guard let enumerator = manager.enumerator(atPath: sourceContainer.path) else { continue }
                for case let relative as String in enumerator {
                    let sourcePath = sourceContainer.path + "/" + relative
                    let attributes = try? manager.attributesOfItem(atPath: sourcePath)
                    let isDirectory = (attributes?[.type] as? FileAttributeType) == .typeDirectory
                    let targetPath = container.path + "/" + relative
                    if isDirectory {
                        try? manager.createDirectory(atPath: targetPath, withIntermediateDirectories: true)
                        continue
                    }
                    try? manager.createDirectory(
                        atPath: (targetPath as NSString).deletingLastPathComponent,
                        withIntermediateDirectories: true
                    )
                    try? manager.removeItem(atPath: targetPath)
                    if (try? manager.copyItem(atPath: sourcePath, toPath: targetPath)) != nil {
                        restored += 1
                    }
                }
            }
            return restored > 0 ? nil : "No se restauró ningún archivo (¿la app cambió de contenedor?)."
        }.value
        isWorkingBackup = false
        backupProgress = 0
        backupStatus = result == nil ? "Restauración completada" : "Error al restaurar"
        return result
    }

    func deleteBackup(_ backup: BackupItem) {
        let folder = backupsDirectory.appendingPathComponent(backup.id, isDirectory: true)
        try? fileManager.removeItem(at: folder)
        reloadBackups()
    }

    private static func backupIdentifier(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    // MARK: - Paquetes .3106

    func reloadPackages() {
        let manager = FileManager.default
        let files = (try? manager.contentsOfDirectory(
            at: packagesDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var items: [LocalPackage] = []
        for file in files {
            let ext = file.pathExtension.lowercased()
            guard ext == "3106" || ext == "3105" else { continue }
            guard let data = try? Data(contentsOf: file) else { continue }
            let attributes = try? manager.attributesOfItem(atPath: file.path)
            let size = (attributes?[.size] as? NSNumber)?.int64Value ?? Int64(data.count)
            let date = (attributes?[.modificationDate] as? Date) ?? Date()
            let summary = try? PatchPackageCodec.inspect(data)
            let decoded = try? PatchPackageCodec.decode(data, password: nil)
            let rules = decoded?.project.rules ?? []
            items.append(
                LocalPackage(
                    id: file.deletingPathExtension().lastPathComponent,
                    name: decoded?.project.name ?? file.deletingPathExtension().lastPathComponent,
                    path: file.path,
                    date: date,
                    bytes: size,
                    ruleCount: rules.count,
                    bundleIDs: Array(Set(rules.map(\.bundleID))).sorted(),
                    isPasswordProtected: summary?.isPasswordProtected ?? false
                )
            )
        }
        packages = items.sorted { $0.date > $1.date }
    }

    /// Importa un `.3106` desde el selector de archivos. Devuelve el error o nil.
    func importPackage(from url: URL) -> String? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard data.count > 8 else { throw FuncionesError.io("El archivo está vacío.") }
            _ = try PatchPackageCodec.inspect(data)
            let decoded = try PatchPackageCodec.decode(data, password: nil)
            let identifier = FuncionesEngine.sha256Hex(data)
            let destination = packagesDirectory.appendingPathComponent(identifier + ".3106")
            try? fileManager.removeItem(at: destination)
            try data.write(to: destination)
            reloadPackages()
            packageStatus = "Importado: \(decoded.project.name) · \(decoded.project.rules.count) reglas"
            return nil
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            packageStatus = "Error: \(message)"
            return message
        }
    }

    func deletePackage(_ package: LocalPackage) {
        try? fileManager.removeItem(atPath: package.path)
        reloadPackages()
    }

    /// Estado real del motor (M-4): incluye «recuperación pendiente» y registro
    /// dañado en vez de asumir «Preparado»/«Activo».
    var patchSessionState: String {
        SandboxPatchEngine.shared.statusSummary
    }

    /// `true` si el motor tiene un journal (sesión preparada, activa o a medias).
    /// La UI de Diagnóstico lo usa para ofrecer «Forzar restauración».
    var hasPatchSession: Bool {
        SandboxPatchEngine.shared.hasJournal
    }

    /// Informe de la última recuperación automática del motor (si lo hubo).
    var patchRecoveryReport: String? {
        SandboxPatchEngine.shared.lastRecoveryReport
    }

    /// Aplica un paquete importado con el motor real (backup + verificación).
    func applyPackage(_ package: LocalPackage) async -> String? {
        guard !isWorkingPackage else { return "Hay un paquete aplicándose." }
        // No pisar un journal de Aim/Holo: si hay parches preparados o activos,
        // aplicar un .3106 local podría descartar los backups de la sesión
        // anterior y dejar el juego sin restauración fiable.
        guard !SandboxPatchEngine.shared.hasJournal else {
            return "Hay una sesión de parches activa. Desactívala antes de aplicar un .3106 local."
        }
        isWorkingPackage = true
        packageStatus = "Preparando \(package.name)…"
        let result = await Task.detached(priority: .userInitiated) { () -> String? in
            do {
                guard !SandboxPatchEngine.shared.hasJournal else {
                    throw FuncionesError.io("Hay una sesión de parches activa. Desactívala primero.")
                }
                let data = try Data(contentsOf: URL(fileURLWithPath: package.path))
                let decoded = try PatchPackageCodec.decode(data, password: nil)
                guard !decoded.project.rules.isEmpty else {
                    throw FuncionesError.io("El paquete no tiene reglas.")
                }
                let prepared = PreparedPatchPackage(
                    label: package.name,
                    project: decoded.project,
                    sha256: package.id
                )
                try SandboxPatchEngine.shared.prepare(packages: [prepared])
                try SandboxPatchEngine.shared.activatePrepared(packages: [prepared])
                return nil
            } catch {
                return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }.value
        isWorkingPackage = false
        packageStatus = result == nil
            ? "Aplicado y verificado · \(package.name)"
            : "Error: \(result ?? "")"
        return result
    }

    /// Restaura los originales de la sesión de parches activa.
    ///
    /// Fail-closed: si algún destino cambió tras aplicar el parche, el motor
    /// lanza `restoreTargetsChanged` y no toca nada. La UI consulta antes
    /// `inspectPatchRestore()` y ofrece «Restaurar de todos modos».
    func restorePackageSession() async -> String? {
        await restorePackageSession(allowChangedTargets: false)
    }

    /// `allowChangedTargets: true` restaura igualmente (pierde los cambios
    /// externos del juego en los archivos parcheados).
    func restorePackageSession(allowChangedTargets: Bool) async -> String? {
        guard !isWorkingPackage else { return "Hay una operación en curso." }
        isWorkingPackage = true
        packageStatus = allowChangedTargets ? "Restaurando (forzado)…" : "Restaurando originales…"
        let result = await Task.detached(priority: .userInitiated) { () -> String? in
            do {
                try SandboxPatchEngine.shared.restore(allowChangedTargets: allowChangedTargets)
                return nil
            } catch let engineError as PatchEngineError {
                if case .restoreTargetsChanged(let paths) = engineError {
                    return "Destinos cambiados: " + paths.prefix(5).joined(separator: ", ")
                }
                return engineError.errorDescription ?? "No se pudo restaurar."
            } catch {
                return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }.value
        isWorkingPackage = false
        packageStatus = result == nil ? "Originales restaurados" : "Error: \(result ?? "")"
        return result
    }

    /// Inspecciona la restauración sin tocar el juego: lista los destinos
    /// cambiados o ausentes. Devuelve `nil` si no se pudo inspeccionar.
    func inspectPatchRestore() async -> PatchRestoreInspection? {
        await Task.detached(priority: .userInitiated) { () -> PatchRestoreInspection? in
            try? SandboxPatchEngine.shared.inspectRestore()
        }.value
    }

    /// Restauración forzada desde Diagnóstico: recupera los originales aunque
    /// el juego haya modificado los archivos parcheados.
    func forceRestorePackageSession() async -> String? {
        await restorePackageSession(allowChangedTargets: true)
    }

    /// Descarta una preparación sin escrituras. Devuelve `nil` si se descartó;
    /// si el motor se negó (hay indicios de escritura), devuelve el motivo para
    /// que la UI avise en vez de mentir con «Preparación descartada» (A-3).
    func discardPatchSession() async -> String? {
        let discarded = await Task.detached(priority: .userInitiated) { () -> Bool in
            SandboxPatchEngine.shared.discardPrepared()
        }.value
        if discarded {
            packageStatus = "Sesión descartada"
            return nil
        }
        let report = SandboxPatchEngine.shared.lastRecoveryReport
            ?? "El motor no pudo descartar la preparación."
        packageStatus = "No se descartó: \(report)"
        return report
    }

    /// A-4: archiva el registro del motor (journal + backups) en
    /// `OyeSiriEngine/Archived/<ts>/` **sin borrar nada**. Es la salida de
    /// emergencia cuando restore no puede completar. Devuelve `nil` si archivó.
    func archivePatchJournal() async -> String? {
        let report = await Task.detached(priority: .userInitiated) { () -> String? in
            SandboxPatchEngine.shared.archiveJournalForRecovery()
            if SandboxPatchEngine.shared.hasJournal {
                return SandboxPatchEngine.shared.lastRecoveryReport
                    ?? "No se pudo archivar el registro del motor."
            }
            return nil
        }.value
        if let report {
            packageStatus = "Archivado fallido: \(report)"
            return report
        }
        packageStatus = "Registro del motor archivado (no se borró nada)"
        return nil
    }

    // MARK: - Diagnóstico

    @Published private(set) var diagnostics: SandboxReport? = nil
    @Published private(set) var shareStatusText: String = ""

    func runDiagnostics() async {
        if isWorkingDiagnostics { return }
        isWorkingDiagnostics = true
        let count = containers.count
        let report = await Task.detached(priority: .userInitiated) { () -> SandboxReport in
            let probe = ExploitSupport.probe()
            let mapCount = ExploitSupport.identifierPaths().count
            let engine = SandboxPatchEngine.shared
            let journal: String
            if engine.hasJournal {
                journal = engine.isActive ? "Activo (parches escritos)" : "Preparado (sin escribir)"
            } else {
                journal = "Limpio"
            }
            let parity: String
            if let metrics = engine.lastPrepareMetrics, metrics.comparedSizeCount > 0 {
                if metrics.sizeDifferences.isEmpty {
                    parity = "OK · \(metrics.sameSizeCount)/\(metrics.comparedSizeCount) iguales"
                } else {
                    parity = "\(metrics.sameSizeCount)/\(metrics.comparedSizeCount) iguales · \(metrics.sizeDifferences.count) con delta"
                }
            } else {
                parity = "Sin preparación reciente"
            }
            let security = SecurityGuard.blockReason ?? "Sin bloqueos"
            var notes: [String] = []
            if !probe {
                notes.append("La prueba de acceso falló: revisa la firma con App Group y pulsa «Reiniciar caché de acceso».")
            }
            // El mapa path↔identifier solo lo sirve worse_query en iOS 27.2+
            // (ahí el xattr y el metadata plist ya no se leen); en 26.x MCM
            // resuelve sin él y un 0 es NORMAL, no una falla del swap.
            let mapApplies = SupportPolicy.iosVersion.majorVersion > 27
                || (SupportPolicy.iosVersion.majorVersion == 27 && SupportPolicy.iosVersion.minorVersion >= 2)
            if mapCount == 0 && ExploitSupport.backend == .worseQuery && mapApplies {
                notes.append("worse_query no devolvió el mapa de contenedores; puede que el swap de Caches esté a medias.")
            }
            if ExploitSupport.backend == .unsupported {
                notes.append("Este iOS no tiene backend de acceso disponible.")
            }
            if ExploitSupport.backend == .kernel {
                notes.append(
                    KernelSupport.hasAccess
                        ? "Backend kernel activo en esta sesión; el acceso se pierde al cerrar la app (vuelve a desbloquear)."
                        : "Backend kernel: pulsa DESBLOQUEAR en Aim (una vez por lanzamiento) antes de preparar paquetes o usar archivos."
                )
            }
            if probe && mapCount > 0 {
                notes.append("Acceso y mapa de contenedores correctos.")
            } else if probe && !mapApplies {
                notes.append("Acceso correcto. En este iOS el mapa de contenedores no aplica (MCM resuelve sin él).")
            }
            if let recovery = engine.lastRecoveryReport {
                notes.append("Recuperación: " + recovery)
            }
            return SandboxReport(
                generatedAt: Date(),
                backend: ExploitSupport.backend.displayName,
                backendDetail: ExploitSupport.backendDescription,
                appGroup: ExploitSupport.appGroupIdentifier ?? "—",
                appGroupAvailable: ExploitSupport.appGroupAvailable,
                probeOK: probe,
                identifierMapCount: mapCount,
                containerCount: count,
                journalState: journal,
                parityState: parity,
                securityState: security,
                systemLine: "iOS \(FuncionesDevice.systemVersion) · \(FuncionesDevice.machine)",
                notes: notes
            )
        }.value
        diagnostics = report
        isWorkingDiagnostics = false
    }

    /// Repara la caché de acceso de worse_query y vuelve a sondear.
    /// Delegado en `SupportPolicy` para que la reparación invalide también la
    /// caché C (tokens + mapa de contenedores), no solo el swap.
    func resetAccessCache() -> Bool {
        let repaired = SupportPolicy.resetAccessCache()
        refreshAssessment()
        return repaired
    }

    // MARK: - Transferencia Wi-Fi

    func startShare() -> String? {
        // Build pública: el servidor HTTP Wi-Fi local está deshabilitado.
        return "No disponible en la build pública."
    }

    func stopShare() {
        shareServer?.stop()
        shareServer = nil
        share = ShareSession()
        shareStatusText = "Servidor detenido"
    }

    func refreshShareCounters() {
        guard let server = shareServer, share.running else { return }
        share.downloads = server.downloads
        share.uploads = server.uploads
    }

    /// Copia un archivo al directorio compartido para servirlo por Wi-Fi.
    func copyToShare(_ entry: FsEntry) -> String? {
        do {
            let destination = shareDirectory.appendingPathComponent(entry.name)
            try? fileManager.removeItem(at: destination)
            let handle = ExploitSupport.grant(path: entry.path, writable: false)
            defer { if handle >= 0 { ExploitSupport.release(handle) } }
            try fileManager.copyItem(atPath: entry.path, toPath: destination.path)
            return nil
        } catch {
            return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    // MARK: - Utilidades

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
