import CryptoKit
import Darwin
import Foundation

/// Escritor de archivos verificado (equivalente a `VerifiedFileWriter` /
/// `writeDataInPlace` de 3106 3.2.8).
///
/// Contrato:
/// - **Destino existente, mismo tamaño**: escritura *in situ* con `lstat`
///   previo, rechazo de enlaces simbólicos y de destinos que no sean archivos
///   regulares, `open(O_WRONLY | O_NOFOLLOW | O_CLOEXEC)`, comprobación de
///   identidad `st_dev`/`st_ino` (anti-TOCTOU), `write` en bucle con `EINTR`
///   y `fsync`. El `ftruncate` es al mismo peso (no-op): el inodo, permisos
///   y atributos se conservan por completo.
/// - **Destino existente, tamaño distinto**: se escribe en un staging del
///   mismo directorio (`O_CREAT | O_EXCL | O_NOFOLLOW`), se copian los
///   permisos originales (`fchmod`), `write` + `fsync` + `rename` POSIX por
///   encima + `fsync` del directorio. Nunca se hace `ftruncate` sobre el
///   archivo vivo: si el juego lo tiene mapeado (mmap), recortar/extender el
///   tamaño provocaría SIGBUS; con `rename` los mapeadores viejos siguen
///   leyendo su inodo hasta cerrarlo.
/// - **Destino nuevo**: se crea el padre si falta y se escribe en un staging
///   del mismo directorio (modo 0o644) con `rename` POSIX. Si algo falla se
///   limpia el staging y se lanza `PatchEngineError.writeFailed`: nunca queda
///   un archivo a medias.
/// - El éxito exige `write` + `fsync` (+ `rename` si hubo staging).
///
/// GPLv3: comportamiento derivado de 3106 (ThreeOneOSSix), ver
/// THIRD-PARTY-NOTICES.md.
enum SafeFileWriter {
    // MARK: - API

    /// Escribe `data` en `target` de forma segura y duradera.
    static func write(_ data: Data, to target: URL) throws {
        let path = target.standardizedFileURL.path
        var info = stat()
        let exists = lstat(path, &info) == 0
        if exists {
            let type = info.st_mode & S_IFMT
            if type == S_IFLNK {
                throw PatchEngineError.symbolicLinkUnsupported(Self.displayName(path))
            }
            guard type == S_IFREG else {
                throw PatchEngineError.targetNotRegularFile(Self.displayName(path))
            }
            if Int64(data.count) == info.st_size {
                try Self.writeInPlace(data, path: path, expected: info)
            } else {
                try Self.writeByRename(data, path: path, expected: info)
            }
        } else {
            try Self.writeNew(data, path: path)
        }
    }

    /// SHA-256 en hexadecimal minúsculas.
    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// SHA-256 de un archivo, leído por bloques de 1 MiB.
    static func sha256File(at url: URL) throws -> String {
        let handle: FileHandle
        do {
            handle = try FileHandle(forReadingFrom: url)
        } catch {
            throw PatchEngineError.writeFailed(
                "no se pudo leer \(Self.displayName(url.path)) para verificar"
            )
        }
        defer { try? handle.close() }
        var hasher = SHA256()
        do {
            while let chunk = try handle.read(upToCount: 1_024 * 1_024), !chunk.isEmpty {
                hasher.update(data: chunk)
            }
        } catch {
            throw PatchEngineError.writeFailed(
                "no se pudo leer \(Self.displayName(url.path)) para verificar"
            )
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Destino existente (in situ)

    private static func writeInPlace(_ data: Data, path: String, expected: stat) throws {
        let descriptor = open(path, O_WRONLY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else {
            throw PatchEngineError.writeFailed(Self.failureDetail("open", path: path, code: errno))
        }
        defer { close(descriptor) }

        var opened = stat()
        guard fstat(descriptor, &opened) == 0,
              opened.st_dev == expected.st_dev,
              opened.st_ino == expected.st_ino else {
            // El archivo se sustituyó entre el lstat y el open: no se escribe.
            throw PatchEngineError.writeFailed(
                "el destino cambió mientras se abría \(Self.displayName(path))"
            )
        }

        do {
            try writeAll(data, to: descriptor, path: path)
            guard ftruncate(descriptor, off_t(data.count)) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("ftruncate", path: path, code: errno)
                )
            }
            guard fsync(descriptor) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("fsync", path: path, code: errno)
                )
            }
        } catch let error as PatchEngineError {
            throw error
        } catch {
            throw PatchEngineError.writeFailed("escritura fallida en \(Self.displayName(path))")
        }
    }

    /// Destino existente con un tamaño distinto al que se va a escribir:
    /// staging + `rename` por encima del archivo vivo. El `rename` es atómico
    /// y **nunca** recorta el inodo actual: si el juego lo tiene mapeado,
    /// `ftruncate` provocaría SIGBUS al leer más allá del nuevo tamaño. Los
    /// permisos originales se copian al staging con `fchmod`; como el inodo
    /// es nuevo, atributos extendidos (xattr) no se heredan: en el contenedor
    /// del juego no se usan y el resto de la protección (hash, validación de
    /// destino) no depende de ellos.
    private static func writeByRename(_ data: Data, path: String, expected: stat) throws {
        let manager = FileManager.default
        let target = URL(fileURLWithPath: path)
        let parent = target.deletingLastPathComponent()

        let staging = parent.appendingPathComponent(".jarvis-write-\(UUID().uuidString)")
        var descriptor: Int32 = -1
        do {
            descriptor = open(
                staging.path,
                O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC,
                mode_t(0o644)
            )
            guard descriptor >= 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("open", path: staging.path, code: errno)
                )
            }
            guard fchmod(descriptor, mode_t(expected.st_mode & 0o7777)) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("fchmod", path: path, code: errno)
                )
            }
            try writeAll(data, to: descriptor, path: staging.path)
            guard fsync(descriptor) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("fsync", path: staging.path, code: errno)
                )
            }
            close(descriptor)
            descriptor = -1
            guard rename(staging.path, path) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("rename", path: path, code: errno)
                )
            }
            // Mejor esfuerzo: fsync del directorio para que el rename durable.
            Self.syncDirectory(parent)
        } catch {
            if descriptor >= 0 { close(descriptor) }
            try? manager.removeItem(at: staging)
            if let engineError = error as? PatchEngineError { throw engineError }
            throw PatchEngineError.writeFailed("no se pudo escribir \(Self.displayName(path))")
        }
    }

    // MARK: - Destino nuevo (staging + rename)

    private static func writeNew(_ data: Data, path: String) throws {
        let manager = FileManager.default
        let target = URL(fileURLWithPath: path)
        let parent = target.deletingLastPathComponent()
        if !manager.fileExists(atPath: parent.path) {
            do {
                try manager.createDirectory(at: parent, withIntermediateDirectories: true)
            } catch {
                throw PatchEngineError.writeFailed(
                    "no se pudo crear la carpeta de destino de \(Self.displayName(path))"
                )
            }
        }

        let staging = parent.appendingPathComponent(".jarvis-write-\(UUID().uuidString)")
        var descriptor: Int32 = -1
        do {
            descriptor = open(
                staging.path,
                O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC,
                mode_t(0o644)
            )
            guard descriptor >= 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("open", path: staging.path, code: errno)
                )
            }
            try writeAll(data, to: descriptor, path: staging.path)
            guard fsync(descriptor) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("fsync", path: staging.path, code: errno)
                )
            }
            close(descriptor)
            descriptor = -1
            guard rename(staging.path, path) == 0 else {
                throw PatchEngineError.writeFailed(
                    Self.failureDetail("rename", path: path, code: errno)
                )
            }
            // Mejor esfuerzo: fsync del directorio para que el rename durable.
            Self.syncDirectory(parent)
        } catch {
            if descriptor >= 0 { close(descriptor) }
            try? manager.removeItem(at: staging)
            if let engineError = error as? PatchEngineError { throw engineError }
            throw PatchEngineError.writeFailed("no se pudo crear \(Self.displayName(path))")
        }
    }

    // MARK: - Helpers de bajo nivel

    /// `write(2)` completo: reintenta ante `EINTR` y falla si write devuelve 0.
    private static func writeAll(_ data: Data, to descriptor: Int32, path: String) throws {
        var offset = 0
        try data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            while offset < raw.count {
                let written = Darwin.write(descriptor, base.advanced(by: offset), raw.count - offset)
                if written < 0 {
                    if errno == EINTR { continue }
                    throw PatchEngineError.writeFailed(
                        Self.failureDetail("write", path: path, code: errno)
                    )
                }
                if written == 0 {
                    throw PatchEngineError.writeFailed(
                        "write devolvió 0 en \(Self.displayName(path))"
                    )
                }
                offset += written
            }
        }
    }

    private static func syncDirectory(_ url: URL) {
        let descriptor = open(url.path, O_RDONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return }
        _ = fsync(descriptor)
        close(descriptor)
    }

    /// Detalle de error con `errno` legible (para diagnóstico, sin rutas largas).
    private static func failureDetail(_ operation: String, path: String, code: Int32) -> String {
        "\(operation) \(Self.displayName(path)): errno \(code) (\(Self.errnoText(code)))"
    }

    private static func errnoText(_ code: Int32) -> String {
        if let text = strerror(code) {
            return String(cString: text)
        }
        return "error del sistema"
    }

    /// Solo el último componente: los mensajes de la UI no exponen rutas.
    static func displayName(_ path: String) -> String {
        let name = (path as NSString).lastPathComponent
        return name.isEmpty ? "destino" : name
    }
}
