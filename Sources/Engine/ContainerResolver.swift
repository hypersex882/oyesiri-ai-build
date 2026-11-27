import Darwin
import Foundation

/// Resuelve el contenedor de datos de una app instalada. iOS 26 cambia las
/// reglas de MCM; si la activación falla se consultan rutas, mapa de
/// contenedores y, como último recurso, el metadata plist de cada contenedor.
enum ContainerResolver {
    private static var cache: [String: URL] = [:]
    private static var diagnosticsCache: [String: [String]] = [:]
    private static let lock = NSLock()

    static func resolve(bundleID: String) throws -> URL {
        lock.lock()
        if let cached = cache[bundleID] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var diagnostics: [String] = []

        // 1) Activación MCM (la vía rápida; devuelve la ruta y activa el token).
        var activationError: NSString?
        if let raw = MCMActivateContainerPath(2, bundleID, false, &activationError),
           let url = canonicalContainerURL(raw) {
            store(url, for: bundleID)
            return url
        }
        if let activationError {
            diagnostics.append("MCM activate: \(activationError)")
        }

        // 2) Consulta de ruta sin activación (algunas builds no dan el token
        //    pero sí la ruta; el grant de bad_query/worse_query se hace luego).
        var lookupError: NSString?
        if let raw = MCMContainerPathForIdentifier(2, bundleID, false, &lookupError),
           let url = canonicalContainerURL(raw) {
            store(url, for: bundleID)
            return url
        }
        if let lookupError {
            diagnostics.append("MCM path: \(lookupError)")
        }

        // 3) Índice de contenedores de worse_query (iOS 26.7+/27.x).
        if let mapped = ExploitSupport.identifierPaths()[bundleID],
           let url = canonicalContainerURL(mapped) {
            store(url, for: bundleID)
            return url
        }

        // 4) Enumeración MCM: detecta el bundle real instalado y ayuda a
        //    distinguir Free Fire normal de MAX.
        var enumerationError: NSString?
        let identifiers = (MCMEnumerateIdentifiersForClass(2, 2_048, &enumerationError) as? [String]) ?? []
        var freeFireIDs: [String] = []
        var matchedIdentifier: String?
        for identifier in identifiers {
            if identifier.caseInsensitiveCompare(bundleID) == .orderedSame {
                matchedIdentifier = identifier
            }
            let lowered = identifier.lowercased()
            if lowered.contains("freefire") || lowered.contains("garena") {
                freeFireIDs.append(identifier)
            }
        }
        if let matchedIdentifier {
            var matchedError: NSString?
            if let raw = MCMContainerPathForIdentifier(2, matchedIdentifier, false, &matchedError),
               let url = canonicalContainerURL(raw) {
                store(url, for: bundleID)
                return url
            }
            diagnostics.append("MCM id \(matchedIdentifier) encontrado, sin ruta")
        }
        if let enumerationError {
            diagnostics.append("MCM enumerate: \(enumerationError)")
        }

        // 5) Metadatos del contenedor en disco (la ruta que usa 3106 cuando
        //    MCM no coopera). Primero se concede acceso a la raíz de datos.
        if let raw = scanByContainerMetadata(bundleID: bundleID, diagnostics: &diagnostics),
           let url = canonicalContainerURL(raw) {
            store(url, for: bundleID)
            return url
        }

        if !freeFireIDs.isEmpty {
            diagnostics.append("MCM lista Free Fire: " + freeFireIDs.joined(separator: ", "))
            let lowered = freeFireIDs.map { $0.lowercased() }
            if (lowered.contains(where: { $0.contains("freefiremax") }) && bundleID.lowercased() == "com.dts.freefireth") {
                diagnostics.append("Parece instalado Free Fire MAX; selecciona MAX en Holo Arma.")
            }
            if (lowered.contains(where: { $0 == "com.dts.freefireth" }) && bundleID.lowercased().contains("freefiremax")) {
                diagnostics.append("Parece instalado Free Fire normal; selecciona NORMAL en Holo Arma.")
            }
        } else {
            diagnostics.append("MCM no devolvió ningún contenedor de Free Fire. ¿El juego está instalado en este dispositivo?")
        }

        diagnosticsCache[bundleID] = diagnostics
        throw PatchEngineError.containerUnavailableDetail(
            "com.dts.freefireth".caseInsensitiveCompare(bundleID) == .orderedSame
                ? "No se pudo abrir el contenedor de \(bundleID). " + diagnostics.joined(separator: " · ")
                : "No se pudo abrir el contenedor de \(bundleID). " + diagnostics.joined(separator: " · ")
        )
    }

    static func invalidate(bundleID: String? = nil) {
        lock.lock()
        if let bundleID {
            cache.removeValue(forKey: bundleID)
            diagnosticsCache.removeValue(forKey: bundleID)
        } else {
            cache.removeAll()
            diagnosticsCache.removeAll()
        }
        lock.unlock()
    }

    // MARK: - Metadata scan

    private static func scanByContainerMetadata(bundleID: String, diagnostics: inout [String]) -> String? {
        let roots = [
            "/private/var/mobile/Containers/Data/Application",
            "/var/mobile/Containers/Data/Application"
        ]
        for root in roots {
            var handle = ExploitSupport.grant(path: root, writable: false)
            if handle < 0 {
                handle = ExploitSupport.grant(path: root, writable: true)
            }
            defer { ExploitSupport.release(handle) }

            var names = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
            if names.isEmpty {
                names = badQueryDirectoryList(root)
            }
            if names.isEmpty {
                diagnostics.append("metadata: sin acceso/entradas en \(root) (grant \(handle))")
                continue
            }

            var freeFireHits: [String] = []
            for name in names {
                guard UUID(uuidString: name) != nil else { continue }
                let container = root + "/" + name
                guard let metadata = readContainerMetadata(containerPath: container) else { continue }
                if metadata.bundleIDCaseInsensitiveCaseInsensitive == bundleID.lowercased() {
                    return container
                }
                if metadata.bundleIDCaseInsensitiveCaseInsensitive.contains("freefire") ||
                    metadata.bundleIDCaseInsensitiveCaseInsensitive.contains("garena") {
                    freeFireHits.append(metadata.bundleIDCaseInsensitive)
                }
            }
            if !freeFireHits.isEmpty {
                diagnostics.append("metadata lista: " + freeFireHits.joined(separator: ", "))
            }
        }
        return nil
    }

    private struct ContainerMetadata {
        let bundleIDCaseInsensitive: String
    }

    private static func readContainerMetadata(containerPath: String) -> ContainerMetadata? {
        let metadataPath = containerPath + "/.com.apple.mobile_container_manager.metadata.plist"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: metadataPath)),
              let plist = try? PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
              ) as? [String: Any],
              let identifier = plist["MCMMetadataIdentifier"] as? String,
              !identifier.isEmpty else {
            return nil
        }
        return ContainerMetadata(bundleIDCaseInsensitive: identifier.lowercased())
    }

    // MARK: - Helpers

    private static func store(_ url: URL, for bundleID: String) {
        lock.lock()
        cache[bundleID] = url
        lock.unlock()
    }

    /// Acepta la ruta de MCM aunque el sandbox todavía no permita stat: el
    /// grant de bad_query/worse_query se aplica después en PatchEngine.
    private static func canonicalContainerURL(_ raw: String) -> URL? {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("/var/") {
            path = "/private" + path
        }
        guard path.contains("/Containers/Data/Application/") else { return nil }
        let last = (path as NSString).lastPathComponent
        guard UUID(uuidString: last) != nil else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    private static func badQueryDirectoryList(_ path: String) -> [String] {
        var pathC = path.utf8CString
        let pointer: UnsafeMutablePointer<CChar>? = pathC.withUnsafeMutableBufferPointer { buffer -> UnsafeMutablePointer<CChar>? in
            guard let base = buffer.baseAddress else { return nil }
            return bad_query_list(base, 2_000_000)
        }
        guard let pointer else { return [] }
        defer { free(UnsafeMutableRawPointer(pointer)) }
        return String(cString: pointer)
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
    }
}
