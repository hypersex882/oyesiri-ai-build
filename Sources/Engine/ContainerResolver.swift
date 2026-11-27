import Foundation

/// Resuelve la ruta del contenedor de datos de una app instalada.
enum ContainerResolver {
    private static var cache: [String: URL] = [:]
    private static let lock = NSLock()

    static func resolve(bundleID: String) throws -> URL {
        lock.lock()
        if let cached = cache[bundleID] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var error: NSString?
        if let path = MCMActivateContainerPath(2, bundleID, false, &error),
           isApplicationContainer(path) {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            store(url, for: bundleID)
            return url
        }

        if let mapped = ExploitSupport.identifierPaths()[bundleID],
           isApplicationContainer(mapped) {
            let url = URL(fileURLWithPath: mapped, isDirectory: true)
            store(url, for: bundleID)
            return url
        }

        throw PatchEngineError.containerUnavailable(bundleID)
    }

    static func invalidate(bundleID: String? = nil) {
        lock.lock()
        if let bundleID {
            cache.removeValue(forKey: bundleID)
        } else {
            cache.removeAll()
        }
        lock.unlock()
    }

    private static func store(_ url: URL, for bundleID: String) {
        lock.lock()
        cache[bundleID] = url
        lock.unlock()
    }

    private static func isApplicationContainer(_ path: String) -> Bool {
        guard path.contains("/Containers/Data/Application/") else { return false }
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }
}
