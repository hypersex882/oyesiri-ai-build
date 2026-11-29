import Foundation

/// Anti-replay de paquetes: recuerda los `package_id` aceptados y su
/// expiración. Se persiste en Keychain para que un reinicio de la app no
/// permita reintroducir el mismo paquete capturado.
final class PackageReplayGuard {
    static let shared = PackageReplayGuard()

    private let lock = NSLock()
    private let storageKey = "package.replay.guard.v1"
    private let maxEntries = 512
    private var seen: [String: Double] = [:]
    private var loaded = false

    private init() {}

    /// Devuelve false si el `package_id` ya se aceptó antes.
    func accept(packageID: String, expiresAt: Int64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        loadLocked()
        let now = Date().timeIntervalSince1970
        let expired = seen.filter { entry in entry.value < now }.map(\.key)
        for key in expired {
            seen.removeValue(forKey: key)
        }
        if seen[packageID] != nil {
            return false
        }
        seen[packageID] = max(now, Double(expiresAt))
        if seen.count > maxEntries {
            let sorted = seen.sorted { $0.value < $1.value }
            for pair in sorted.prefix(seen.count - maxEntries) {
                seen.removeValue(forKey: pair.key)
            }
        }
        persistLocked()
        return true
    }

    private func loadLocked() {
        guard !loaded else { return }
        loaded = true
        guard let data = KeychainStore.data(for: storageKey),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        let now = Date().timeIntervalSince1970
        for (key, value) in raw {
            if let number = value as? NSNumber {
                let expiry = number.doubleValue
                if expiry >= now { seen[key] = expiry }
            }
        }
    }

    private func persistLocked() {
        guard let data = try? JSONSerialization.data(withJSONObject: seen) else { return }
        _ = KeychainStore.set(data, for: storageKey)
    }
}
