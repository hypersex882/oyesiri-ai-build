import CryptoKit
import Foundation

/// Paquete preparado + selección, cifrado con AES-GCM y una clave de Keychain.
/// Permite que el Atajo ACTIVAR del 40 % siga funcionando si iOS mató JARVIS:
/// el paquete ya no vive solo en RAM. Queda excluido de iCloud/iTunes.
struct PreparedPackageEnvelope: Codable {
    let configKey: String
    /// Clave de lo que está escrito en el journal `active` (puede diferir de
    /// `configKey` si hay una selección más nueva aún no aplicada). `nil` en
    /// sobrescripciones anteriores a 0.10.14 → se asume `configKey`.
    let activeConfigKey: String?
    let aimRaw: String
    let holoEnabled: Bool
    let holoArtRaw: String
    let holoGameRaw: String
    /// Ajustes del holograma; nil en sobrescripciones anteriores a 0.10.5.
    let holoSpeed: Double?
    let holoIntensity: Double?
    let savedAt: Date
    let packages: [PreparedPatchPackage]
}

enum PreparedPackageStore {
    private static let keyAccount = "engine.prepared.key.v1"
    private static let maxBytes = 128 * 1024 * 1024
    /// Evita que un guardado asíncrono que empezó antes de desactivar termine
    /// escribiendo el paquete DESPUÉS de haberlo borrado (bytes de más).
    private static let writeLock = NSLock()
    private static var generation = 0

    static func currentGeneration() -> Int {
        writeLock.lock()
        defer { writeLock.unlock() }
        return generation
    }

    private static var directoryURL: URL {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        )) ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base
            .appendingPathComponent("OyeSiriEngine", isDirectory: true)
            .appendingPathComponent("Prepared", isDirectory: true)
    }

    private static var fileURL: URL {
        directoryURL.appendingPathComponent("packages.bin")
    }

    private static func key() -> SymmetricKey? {
        if let data = KeychainStore.data(for: keyAccount), data.count == 32 {
            return SymmetricKey(data: data)
        }
        let fresh = SymmetricKey(size: .bits256)
        let raw = fresh.withUnsafeBytes { Data($0) }
        guard KeychainStore.set(raw, for: keyAccount) else { return nil }
        return fresh
    }

    static func save(_ envelope: PreparedPackageEnvelope, generation expected: Int) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let raw = try encoder.encode(envelope)
        guard raw.count <= maxBytes else { return }
        guard let key = key(),
              let sealed = try? AES.GCM.seal(raw, using: key).combined else {
            throw CocoaError(.fileWriteUnknown)
        }
        let fm = FileManager.default
        try fm.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var dir = directoryURL
        try? dir.setResourceValues(values)
        let tmp = directoryURL.appendingPathComponent("packages.tmp")
        if fm.fileExists(atPath: tmp.path) { try? fm.removeItem(at: tmp) }
        // La escritura grande del temporal va FUERA del lock: así clear() no
        // bloquea el hilo principal esperando a que se escriban varios MB.
        try sealed.write(to: tmp, options: [.atomic])
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
        writeLock.lock()
        defer { writeLock.unlock() }
        let valid = generation == expected
        if valid {
            if fm.fileExists(atPath: fileURL.path) { try? fm.removeItem(at: fileURL) }
            try fm.moveItem(at: tmp, to: fileURL)
        } else {
            try? fm.removeItem(at: tmp)
        }
    }

    static func load() -> PreparedPackageEnvelope? {
        guard let blob = try? Data(contentsOf: fileURL),
              let key = key(),
              let box = try? AES.GCM.SealedBox(combined: blob),
              let raw = try? AES.GCM.open(box, using: key) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(PreparedPackageEnvelope.self, from: raw)
    }

    static func clear() {
        writeLock.lock()
        defer { writeLock.unlock() }
        generation += 1
        let fm = FileManager.default
        try? fm.removeItem(at: fileURL)
        try? fm.removeItem(at: directoryURL.appendingPathComponent("packages.tmp"))
    }
}
