import Darwin
import Foundation

/// Validador de destinos del motor de parches.
///
/// 3106 3.2.8 rechaza explícitamente los enlaces simbólicos en **cualquier**
/// componente de la ruta (ancestros incluidos) y los destinos que no son
/// archivos regulares (`validateFileTarget` / `validateDirectoryTarget`). El
/// motor antiguo de JARVIS solo hacía una comprobación léxica, así que un
/// contenedor manipulado podía redirigir la escritura fuera del contenedor del
/// juego; aquí se comprueba el sistema de archivos real con `lstat`, sin seguir
/// enlaces.
///
/// GPLv3: comportamiento derivado de 3106 (ThreeOneOSSix), ver
/// THIRD-PARTY-NOTICES.md.
enum EngineTargetValidator {
    /// Tipo real de un nodo (nunca sigue symlinks).
    enum NodeKind {
        case missing
        case symbolicLink
        case directory
        case regularFile
        /// Nodo de otro tipo (socket, FIFO, dispositivo…) o `lstat` denegado:
        /// se trata como error cerrado por el llamador.
        case other
    }

    // MARK: - Consulta

    static func kind(of url: URL) -> NodeKind {
        var info = stat()
        guard lstat(url.path, &info) == 0 else {
            // ENOENT (o padre inexistente) es "no existe"; un fallo de permisos
            // no puede interpretarse como "libre para escribir".
            return errno == ENOENT ? .missing : .other
        }
        let type = info.st_mode & S_IFMT
        if type == S_IFLNK { return .symbolicLink }
        if type == S_IFDIR { return .directory }
        if type == S_IFREG { return .regularFile }
        return .other
    }

    static func isSymbolicLink(_ url: URL) -> Bool { kind(of: url) == .symbolicLink }
    static func isDirectory(_ url: URL) -> Bool { kind(of: url) == .directory }
    static func isRegularFile(_ url: URL) -> Bool { kind(of: url) == .regularFile }
    static func exists(_ url: URL) -> Bool { kind(of: url) != .missing }

    // MARK: - Validación de destinos

    /// Valida un destino de archivo: ancestros existentes deben ser
    /// directorios reales (sin symlink) y el destino, si existe, no puede ser
    /// enlace ni directorio.
    ///
    /// - Parameter allowMissingParents: en `prepare`/`activate` se permite que
    ///   aún no existan ancestros (se crean al activar). Nunca se sigue un
    ///   enlace: si el primer ancestro que falta aparece después, la escritura
    ///   volverá a validarse.
    static func validateFileTarget(
        _ target: URL,
        relativePath: String,
        containerRoot: URL,
        allowMissingParents: Bool
    ) throws {
        let components = try Self.components(of: relativePath)
        var cursor = PatchPathValidator.canonicalFileURL(containerRoot)
        for component in components.dropLast() {
            cursor.appendPathComponent(component, isDirectory: true)
            switch kind(of: cursor) {
            case .missing:
                if allowMissingParents { return }
                throw PatchEngineError.unsafePath
            case .symbolicLink:
                throw PatchEngineError.symbolicLinkUnsupported(Self.display(relativePath))
            case .directory:
                continue
            case .regularFile, .other:
                throw PatchEngineError.unsafePath
            }
        }
        switch kind(of: target) {
        case .symbolicLink:
            throw PatchEngineError.symbolicLinkUnsupported(Self.display(relativePath))
        case .directory:
            throw PatchEngineError.unsafePath
        case .other:
            throw PatchEngineError.targetNotRegularFile(Self.display(relativePath))
        case .missing, .regularFile:
            return
        }
    }

    /// Valida un destino de directorio: todos los componentes existentes deben
    /// ser directorios reales (sin symlink). Si el destino final existe, debe
    /// ser un directorio.
    static func validateDirectoryTarget(
        _ target: URL,
        relativePath: String,
        containerRoot: URL
    ) throws {
        let components = try Self.components(of: relativePath)
        var cursor = PatchPathValidator.canonicalFileURL(containerRoot)
        for component in components {
            cursor.appendPathComponent(component, isDirectory: true)
            switch kind(of: cursor) {
            case .missing:
                return
            case .symbolicLink:
                throw PatchEngineError.symbolicLinkUnsupported(Self.display(relativePath))
            case .directory:
                continue
            case .regularFile, .other:
                throw PatchEngineError.unsafePath
            }
        }
        // Todos los componentes existen: el último ya se comprobó como
        // directorio en el bucle; se reafirma el tipo real del destino final.
        switch kind(of: target) {
        case .missing, .directory:
            return
        case .symbolicLink:
            throw PatchEngineError.symbolicLinkUnsupported(Self.display(relativePath))
        case .regularFile, .other:
            throw PatchEngineError.unsafePath
        }
    }

    // MARK: - Helpers

    private static func components(of relativePath: String) throws -> [String] {
        do {
            return try PatchPathValidator.canonicalRelativePath(relativePath)
                .split(separator: "/")
                .map(String.init)
        } catch {
            throw PatchEngineError.unsafePath
        }
    }

    /// Texto para errores: la ruta relativa (nunca una ruta absoluta larga).
    static func display(_ relativePath: String) -> String {
        relativePath.isEmpty ? "destino" : relativePath
    }
}
