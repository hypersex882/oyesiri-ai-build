import CryptoKit
import Foundation

/// Resultado de un acierto de caché. Solo expone la URL local y la fecha: el
/// UID, el nickname, el avatar y las prendas **no** se persisten ni se devuelven
/// desde el índice.
struct CachedOutfit {
    let url: URL
    let storedAt: TimeInterval
}

/// Caché en disco de los GLB de outfit.
///
/// Layout (v2, solo digests):
/// ```
/// Library/Application Support/JARVIS/OutfitCache/v1/
/// ├── index.json                     // [{accountDigest, cacheKeyDigest, sha256, size, storedAt, lastAccess}]
/// └── <cacheKeyDigest>/
///     ├── model.glb                 // bytes exactos verificados (SHA-256)
///     └── meta.json                 // {version, accountDigest, cacheKeyDigest, sha256, size, storedAt}
/// ```
///
/// **Privacidad (A-FF3):** ni `index.json` ni `meta.json` guardan el UID, el
/// nickname, el `avatar_id` ni la lista de prendas. `accountDigest` es
/// SHA-256(uid|región) y `cacheKeyDigest` es SHA-256(avatar_id + prendas), que
/// es justo lo necesario para localizar/validar el GLB sin poder reconstruir la
/// identidad. El nickname que se muestra sale de Keychain (`FFIdentity`) o de la
/// respuesta viva en memoria, nunca de esta caché. Un índice v1 (que sí guardaba
/// `uid`) se detecta y se borra completo al arrancar.
///
/// Reglas:
/// - Todo el directorio queda excluido de iCloud/iTunes (`isExcludedFromBackup`).
/// - `model.glb` y `meta.json` con `completeUntilFirstUserAuthentication`.
/// - LRU: 6 entradas / 120 MB; nunca se expulsa la que se acaba de escribir.
/// - Los errores de disco **no son fatales**: si no se puede cachear se sigue
///   renderizando desde el fichero temporal.
actor OutfitCache {
    static let shared = OutfitCache()

    /// Versión del formato de `index.json`/`meta.json`. v2 = solo digests.
    static let indexVersion = 2

    private let fileManager = FileManager.default
    private let indexFileName = "index.json"
    private let metaFileName = "meta.json"
    private let modelFileName = "model.glb"
    private var cachedIndex: CacheIndex?

    private init() {}

    // MARK: - API

    /// URL local de un GLB ya verificado para ese outfit, o `nil` si no hay
    /// caché válida. No re-hashea en cada hit: compara los digests de cuenta y
    /// de outfit, el `sha256` y el tamaño del `meta.json` con el descriptor del
    /// servidor.
    func cachedModelURL(for outfit: FFOutfit) -> URL? {
        guard outfit.isGLBUsable, let expectedHash = outfit.glbSHA256?.lowercased() else { return nil }
        let cacheKeyDigest = Self.digest(for: outfit.cacheKey)
        let accountDigest = Self.accountDigest(uid: outfit.uid, region: outfit.region)
        let folder = baseDirectory.appendingPathComponent(cacheKeyDigest, isDirectory: true)
        let modelURL = folder.appendingPathComponent(modelFileName)
        let metaURL = folder.appendingPathComponent(metaFileName)

        guard let metaData = try? Data(contentsOf: metaURL),
              let meta = try? JSONDecoder().decode(CacheMeta.self, from: metaData),
              meta.version == Self.indexVersion else {
            return nil
        }
        guard meta.accountDigest == accountDigest,
              meta.cacheKeyDigest == cacheKeyDigest,
              meta.sha256.lowercased() == expectedHash else {
            return nil
        }
        guard let attributes = try? fileManager.attributesOfItem(atPath: modelURL.path),
              let size = attributes[.size] as? Int, size == meta.size, size > 0 else {
            return nil
        }
        touch(cacheKeyDigest: cacheKeyDigest, accountDigest: accountDigest)
        return modelURL
    }

    /// Mueve/copia un fichero ya verificado a la caché y devuelve su URL final.
    /// Si el disco falla, devuelve el temporal para que el render no se bloquee.
    @discardableResult
    func store(downloadedFile: URL, for outfit: FFOutfit) -> URL {
        guard outfit.isGLBUsable else { return downloadedFile }
        do {
            try prepareBaseDirectory()
            let cacheKeyDigest = Self.digest(for: outfit.cacheKey)
            let accountDigest = Self.accountDigest(uid: outfit.uid, region: outfit.region)
            let folder = baseDirectory.appendingPathComponent(cacheKeyDigest, isDirectory: true)
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            try applyProtection(to: folder, isDirectory: true)

            let modelURL = folder.appendingPathComponent(modelFileName)
            if fileManager.fileExists(atPath: modelURL.path) {
                try? fileManager.removeItem(at: modelURL)
            }
            do {
                try fileManager.moveItem(at: downloadedFile, to: modelURL)
            } catch {
                // Distinto volumen o temporal bloqueado: se copia.
                try fileManager.copyItem(at: downloadedFile, to: modelURL)
                try? fileManager.removeItem(at: downloadedFile)
            }
            try applyProtection(to: modelURL, isDirectory: false)

            let size = (try? fileManager.attributesOfItem(atPath: modelURL.path))?[.size] as? Int ?? 0
            let meta = CacheMeta(
                version: Self.indexVersion,
                accountDigest: accountDigest,
                cacheKeyDigest: cacheKeyDigest,
                sha256: (outfit.glbSHA256 ?? "").lowercased(),
                size: size,
                storedAt: Date().timeIntervalSince1970
            )
            if let data = try? JSONEncoder().encode(meta) {
                let metaURL = folder.appendingPathComponent(metaFileName)
                try? data.write(to: metaURL, options: .atomic)
                try? applyProtection(to: metaURL, isDirectory: false)
            }

            remember(
                accountDigest: accountDigest,
                cacheKeyDigest: cacheKeyDigest,
                sha256: meta.sha256,
                size: size
            )
            evictIfNeeded(keeping: cacheKeyDigest)
            return modelURL
        } catch {
            return downloadedFile
        }
    }

    /// Último outfit cacheado para una cuenta: permite pintar el GLB al instante
    /// (y en modo avión) mientras se refresca en segundo plano. No devuelve
    /// nickname ni UID: la vista usa el que ya tiene en Keychain/memoria.
    func lastOutfit(uid: String, region: FFRegion) -> CachedOutfit? {
        let index = loadIndex()
        let accountDigest = Self.accountDigest(uid: uid, region: region.serverCode)
        let candidates = index.entries
            .filter { $0.accountDigest == accountDigest }
            .sorted { $0.lastAccess > $1.lastAccess }
        for entry in candidates {
            let modelURL = baseDirectory
                .appendingPathComponent(entry.cacheKeyDigest, isDirectory: true)
                .appendingPathComponent(modelFileName)
            guard fileManager.fileExists(atPath: modelURL.path),
                  let attributes = try? fileManager.attributesOfItem(atPath: modelURL.path),
                  let size = attributes[.size] as? Int,
                  size == entry.size,
                  size > 0 else {
                continue
            }
            touch(cacheKeyDigest: entry.cacheKeyDigest, accountDigest: entry.accountDigest)
            return CachedOutfit(url: modelURL, storedAt: entry.storedAt)
        }
        return nil
    }

    func purge() {
        cachedIndex = CacheIndex(version: Self.indexVersion, entries: [])
        try? fileManager.removeItem(at: baseDirectory)
    }

    func totalBytes() -> Int {
        guard let enumerator = fileManager.enumerator(
            at: baseDirectory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }
        var total = 0
        for case let url as URL in enumerator {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            total += size
        }
        return total
    }

    // MARK: - Índice

    private struct CacheIndex: Codable {
        var version: Int
        var entries: [CacheEntry]
    }

    /// Solo digests y metadatos del fichero. Nunca uid/nickname/avatar/clothes.
    private struct CacheEntry: Codable {
        var accountDigest: String
        var cacheKeyDigest: String
        var sha256: String
        var size: Int
        var storedAt: TimeInterval
        var lastAccess: TimeInterval
    }

    /// `meta.json`: tampoco guarda datos de la cuenta; los digests permiten
    /// validar el cache hit contra el descriptor del servidor.
    private struct CacheMeta: Codable {
        var version: Int
        var accountDigest: String
        var cacheKeyDigest: String
        var sha256: String
        var size: Int
        var storedAt: TimeInterval
    }

    private func remember(
        accountDigest: String,
        cacheKeyDigest: String,
        sha256: String,
        size: Int
    ) {
        var index = loadIndex()
        let now = Date().timeIntervalSince1970
        if let position = index.entries.firstIndex(where: {
            $0.accountDigest == accountDigest && $0.cacheKeyDigest == cacheKeyDigest
        }) {
            index.entries[position].sha256 = sha256
            index.entries[position].size = size
            index.entries[position].lastAccess = now
        } else {
            index.entries.append(
                CacheEntry(
                    accountDigest: accountDigest,
                    cacheKeyDigest: cacheKeyDigest,
                    sha256: sha256,
                    size: size,
                    storedAt: now,
                    lastAccess: now
                )
            )
        }
        save(index)
    }

    private func touch(cacheKeyDigest: String, accountDigest: String) {
        var index = loadIndex()
        guard let position = index.entries.firstIndex(where: {
            $0.accountDigest == accountDigest && $0.cacheKeyDigest == cacheKeyDigest
        }) else { return }
        index.entries[position].lastAccess = Date().timeIntervalSince1970
        save(index)
    }

    /// Expulsa las entradas menos usadas hasta cumplir los límites. La entrada
    /// recién escrita (`keeping`) nunca se toca. Si la carpeta del GLB está
    /// compartida por otra cuenta, solo se borra cuando ya nadie la referencia.
    private func evictIfNeeded(keeping cacheKeyDigest: String) {
        var index = loadIndex()
        guard !index.entries.isEmpty else { return }

        func measure() -> Int {
            index.entries.reduce(0) { partial, entry in
                let modelURL = baseDirectory
                    .appendingPathComponent(entry.cacheKeyDigest, isDirectory: true)
                    .appendingPathComponent(modelFileName)
                let size = (try? modelURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                return partial + size
            }
        }

        var total = measure()
        var changed = false
        while index.entries.count > OutfitLimits.maxCacheEntries
                || total > OutfitLimits.maxCacheBytes {
            let removable = index.entries
                .filter { $0.cacheKeyDigest != cacheKeyDigest }
                .sorted { $0.lastAccess < $1.lastAccess }
            guard let victim = removable.first else { break }
            index.entries.removeAll {
                $0.cacheKeyDigest == victim.cacheKeyDigest
                    && $0.accountDigest == victim.accountDigest
            }
            let stillReferenced = index.entries.contains {
                $0.cacheKeyDigest == victim.cacheKeyDigest
            }
            if !stillReferenced {
                let folder = baseDirectory.appendingPathComponent(
                    victim.cacheKeyDigest,
                    isDirectory: true
                )
                try? fileManager.removeItem(at: folder)
            }
            total = measure()
            changed = true
        }
        if changed {
            save(index)
        }
    }

    private func loadIndex() -> CacheIndex {
        if let cachedIndex { return cachedIndex }
        guard fileManager.fileExists(atPath: indexURL.path) else {
            let empty = CacheIndex(version: Self.indexVersion, entries: [])
            cachedIndex = empty
            return empty
        }
        guard let data = try? Data(contentsOf: indexURL),
              let index = try? JSONDecoder().decode(CacheIndex.self, from: data),
              index.version == Self.indexVersion else {
            // Índice v1 (guardaba `uid`/`region`/`nickname`) o corrupto: se
            // borra todo el directorio para no dejar metadatos antiguos en disco.
            try? fileManager.removeItem(at: baseDirectory)
            let empty = CacheIndex(version: Self.indexVersion, entries: [])
            cachedIndex = empty
            return empty
        }
        cachedIndex = index
        return index
    }

    private func save(_ index: CacheIndex) {
        cachedIndex = index
        guard let data = try? JSONEncoder().encode(index) else { return }
        try? prepareBaseDirectory()
        try? data.write(to: indexURL, options: .atomic)
        try? applyProtection(to: indexURL, isDirectory: false)
    }

    // MARK: - Rutas y protección

    private var baseDirectory: URL {
        let support = (try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? fileManager.temporaryDirectory
        return support
            .appendingPathComponent("JARVIS", isDirectory: true)
            .appendingPathComponent("OutfitCache", isDirectory: true)
            .appendingPathComponent("v1", isDirectory: true)
    }

    private var indexURL: URL {
        baseDirectory.appendingPathComponent(indexFileName)
    }

    private func prepareBaseDirectory() throws {
        try fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var directory = baseDirectory
        try? directory.setResourceValues(values)
    }

    private func applyProtection(to url: URL, isDirectory: Bool) throws {
        #if os(iOS)
        let attributes: [FileAttributeKey: Any] = [
            .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
        ]
        try? fileManager.setAttributes(attributes, ofItemAtPath: url.path)
        #endif
        _ = isDirectory
    }

    static func digest(for cacheKey: String) -> String {
        let hash = SHA256.hash(data: Data(cacheKey.utf8))
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    /// SHA-256 del UID normalizado + región canónica. No se puede revertir y
    /// solo sirve para separar la caché de dos cuentas en esta instalación.
    static func accountDigest(uid: String, region: String) -> String {
        let cleanUID = FFUID.normalize(uid)
        let canonicalRegion = FFRegion.from(region)?.serverCode
            ?? region.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let material = "ff-account|\(cleanUID)|\(canonicalRegion)"
        let hash = SHA256.hash(data: Data(material.utf8))
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}
