import Foundation

// MARK: - Inyección del skin en el contenedor de Free Fire
//
// El ZIP que genera el motor contiene una o varias entradas con rutas relativas
// al contenedor (p. ej. `Documents/contentcache/Optional/ios/optionalavatarres/
// gameassetbundles/optionalab_avatar_66.…`) más un .TXT de copyright que se
// ignora. Cada entrada se escribe con `FileReplaceService`, que valida
// contención/symlinks, guarda copia del original si existe y verifica el SHA-256
// escrito. La ruta destino real es `contenedor + "/" + ruta_relativa`.

enum SkinInjector {

    /// Prefijo del contenedor que sí se inyecta (el resto de entradas se ignora).
    static let writablePrefix = "Documents/"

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
        let candidates = files.filter { $0.path.hasPrefix(writablePrefix) }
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
        for (index, file) in candidates.enumerated() {
            guard isSafeRelativePath(file.path) else {
                throw SkinError.unsafePath(file.path)
            }
            let absolutePath = containerPath + "/" + file.path
            do {
                _ = try FileReplaceService.replace(
                    targetPath: absolutePath,
                    payload: file.data,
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

    /// Valida la ruta relativa del ZIP: bajo `Documents/`, sin `..`, sin `\`,
    /// sin componentes vacíos ni de control.
    static func isSafeRelativePath(_ relative: String) -> Bool {
        guard relative.hasPrefix(writablePrefix) else { return false }
        guard !relative.hasPrefix("/"), !relative.contains("\\"), !relative.contains("..") else { return false }
        for scalar in relative.unicodeScalars {
            if scalar.value < 0x20 || scalar.value == 0x7F { return false }
        }
        let components = relative.split(separator: "/", omittingEmptySubsequences: false)
        guard !components.isEmpty else { return false }
        return components.allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." }
    }
}
