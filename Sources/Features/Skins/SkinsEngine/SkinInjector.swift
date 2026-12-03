import Foundation

// MARK: - Inyección del skin en el contenedor de Free Fire
//
// El ZIP que genera el motor contiene una o varias entradas que la app original
// escribe en el contenedor del juego (más un .TXT de copyright que se ignora).
// Reglas replicadas del binario de referencia:
//   - se saltan los archivos .txt y .png;
//   - si la ruta ya empieza por "Documents/" se usa tal cual;
//   - si contiene "/" se le antepone "Documents/";
//   - si es un nombre suelto se le antepone la carpeta de bundles de avatar.
// Cada entrada se escribe con `FileReplaceService`, que valida
// contención/symlinks, guarda copia del original si existe y verifica el
// SHA-256 escrito.

enum SkinInjector {

    /// Prefijo de las rutas que ya vienen completas desde el ZIP.
    static let absolutePrefix = "Documents/"
    /// Carpeta por defecto para nombres sueltos (igual que la app original).
    static let bundleFolder = "Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/"

    /// Motivo por el que no se puede inyectar ahora mismo, o `nil` si se puede.
    static func blockers(version: SkinGameVersion) -> String? {
        if let reason = SupportPolicy.rejectionReason {
            return reason
        }
        do {
            _ = try ContainerResolver.resolve(bundleID: version.bundleID)
            return nil
        } catch {
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                return description
            }
            return error.localizedDescription
        }
    }

    /// Escribe los archivos del motor en el contenedor del juego. Devuelve cuántos
    /// archivos se escribieron. `progress` recibe 0…1.
    @discardableResult
    static func inject(
        files: [SkinExportFile],
        version: SkinGameVersion,
        progress: @escaping (Double) -> Void
    ) throws -> Int {
        var candidates: [(path: String, data: Data)] = []
        candidates.reserveCapacity(files.count)
        for file in files {
            guard let path = destinationPath(for: file.path), isSafeRelativePath(path) else {
                continue
            }
            candidates.append((path: path, data: file.data))
        }
        guard !candidates.isEmpty else {
            throw SkinError.exportFailed("el motor no devolvió archivos para inyectar")
        }

        let container: URL
        do {
            container = try ContainerResolver.resolve(bundleID: version.bundleID)
        } catch {
            let detail = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            throw SkinError.containerUnavailable(detail)
        }
        let containerPath = container.path
        let gameName = version == .normal ? "Free Fire" : "Free Fire MAX"

        var written = 0
        for candidate in candidates {
            let absolutePath = containerPath + "/" + candidate.path
            do {
                _ = try FileReplaceService.replace(
                    targetPath: absolutePath,
                    payload: candidate.data,
                    bundleID: version.bundleID,
                    appName: gameName,
                    backupRequested: true
                )
            } catch {
                let detail = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                throw SkinError.writeFailed(detail)
            }
            written += 1
            progress(Double(written) / Double(candidates.count))
        }
        return written
    }

    /// Ruta relativa final dentro del contenedor según las reglas del original,
    /// o `nil` si la entrada no se debe inyectar (p. ej. el .TXT de copyright).
    static func destinationPath(for entry: String) -> String? {
        let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lowered = trimmed.lowercased()
        if lowered.hasSuffix(".txt") || lowered.hasSuffix(".png") {
            return nil
        }
        if trimmed.hasPrefix(absolutePrefix) {
            return trimmed
        }
        if trimmed.contains("/") {
            return absolutePrefix + trimmed
        }
        return bundleFolder + trimmed
    }

    /// Valida la ruta relativa final: bajo `Documents/`, sin `..`, sin `\`,
    /// sin componentes vacíos ni caracteres de control.
    static func isSafeRelativePath(_ relative: String) -> Bool {
        guard relative.hasPrefix(absolutePrefix) else { return false }
        guard !relative.hasPrefix("/"), !relative.contains("\\"), !relative.contains("..") else { return false }
        for scalar in relative.unicodeScalars {
            if scalar.value < 0x20 || scalar.value == 0x7F { return false }
        }
        let components = relative.split(separator: "/", omittingEmptySubsequences: false)
        guard !components.isEmpty else { return false }
        return components.allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." }
    }
}
