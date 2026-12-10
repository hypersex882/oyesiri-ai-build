import Combine
import CryptoKit
import Foundation

/// Estado observable del modo «Copia completa de Free Fire».
final class FFBackupStatus: ObservableObject {
    static let shared = FFBackupStatus()

    @Published var running = false
    @Published var message = "Listo"
    @Published var files = 0
    @Published var bytes: Int64 = 0
    @Published var copied = 0
    @Published var errors = 0
    @Published var finished = false
    @Published var copyFiles = false

    private init() {}
}

/// Copia/manifiesta TODO el contenedor de Free Fire usando el mismo motor de
/// acceso (ContainerResolver + GrantRetry/ExploitSupport) que los parches.
///
/// Genera `Documents/JARVIS/FFBackup/manifest.jsonl` con una línea por fichero:
/// `{"path":"Documents/...","size":N,"sha1":"...","sha256":"...","name_ok":true}`
/// y opcionalmente copia los bytes a `Documents/JARVIS/FFBackup/files/...`.
///
/// Con el manifiesto se puede comparar OB56 contra OB55 y reparar JARVIS sin
/// depender de exportar archivos uno a uno.
enum FFContainerBackup {
    static let defaultBundleID = "com.dts.freefireth"

    private static let documentsURL: URL = {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }()

    static var backupRoot: URL {
        documentsURL.appendingPathComponent("JARVIS/FFBackup", isDirectory: true)
    }

    static var filesRoot: URL {
        backupRoot.appendingPathComponent("files", isDirectory: true)
    }

    static var manifestURL: URL {
        backupRoot.appendingPathComponent("manifest.jsonl", isDirectory: false)
    }

    static var summaryURL: URL {
        backupRoot.appendingPathComponent("summary.json", isDirectory: false)
    }

    /// Arranca en segundo plano. Idempotente mientras corre.
    static func start(bundleID: String = defaultBundleID, copyFiles: Bool) {
        let status = FFBackupStatus.shared
        DispatchQueue.main.async {
            guard !status.running else { return }
            status.running = true
            status.finished = false
            status.files = 0
            status.bytes = 0
            status.copied = 0
            status.errors = 0
            status.copyFiles = copyFiles
            status.message = "Resolviendo contenedor de Free Fire…"
        }
        DispatchQueue.global(qos: .utility).async {
            do {
                try run(bundleID: bundleID, copyFiles: copyFiles)
            } catch {
                DispatchQueue.main.async {
                    status.message = "ERROR: \(error.localizedDescription)"
                    status.running = false
                    status.finished = true
                }
            }
        }
    }

    private static func run(bundleID: String, copyFiles: Bool) throws {
        let status = FFBackupStatus.shared
        let fm = FileManager.default

        ContainerResolver.invalidate(bundleID: bundleID)
        let container = try ContainerResolver.resolve(bundleID: bundleID)
        // Export scope: solo Compulsory (0,14 GB) para analizar el prefab IceWall.
        let root = container.path + "/Documents/contentcache/Compulsory"

        try fm.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: filesRoot, withIntermediateDirectories: true)
        var alreadyScanned: Set<String> = []
        var existingBytes: Int64 = 0
        if fm.fileExists(atPath: manifestURL.path),
           let existing = try? String(contentsOf: manifestURL, encoding: .utf8) {
            for line in existing.split(separator: "\n") {
                guard let data = line.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let path = obj["path"] as? String else { continue }
                alreadyScanned.insert(path)
                existingBytes += (obj["size"] as? NSNumber)?.int64Value ?? 0
            }
        } else {
            _ = fm.createFile(atPath: manifestURL.path, contents: nil)
        }
        guard let manifest = FileHandle(forWritingAtPath: manifestURL.path) else {
            throw NSError(domain: "FFBackup", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "No se pudo crear el manifiesto"])
        }
        defer { try? manifest.close() }
        manifest.seekToEndOfFile()

        let started = Date()
        var scanned = alreadyScanned.count
        var totalBytes: Int64 = existingBytes
        var copied = 0
        var errors = 0

        try GrantRetry.withGrant(path: root, writable: false) {
            walk(src: URL(fileURLWithPath: root, isDirectory: true),
                 relPrefix: "",
                 copyFiles: copyFiles,
                 manifest: manifest,
                 already: alreadyScanned,
                 scanned: &scanned,
                 totalBytes: &totalBytes,
                 copied: &copied,
                 errors: &errors,
                 status: status)
        }

        let summary: [String: Any] = [
            "generated_at": ISO8601DateFormatter().string(from: Date()),
            "bundle_id": bundleID,
            "container": root,
            "elapsed_s": Date().timeIntervalSince(started),
            "files": scanned,
            "bytes": totalBytes,
            "copied": copied,
            "errors": errors,
            "copy_files": copyFiles,
            "backend": ExploitSupport.backendDescription,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: summaryURL)
        }
        DispatchQueue.main.async {
            status.message = "Completado: \(scanned) ficheros · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"
            status.running = false
            status.finished = true
        }
        NSLog("FFBackup: fin files=%@ bytes=%@ copied=%@ errors=%@", String(scanned), String(totalBytes), String(copied), String(errors))
    }

    private static func walk(src: URL,
                             relPrefix: String,
                             copyFiles: Bool,
                             manifest: FileHandle,
                             already: Set<String>,
                             scanned: inout Int,
                             totalBytes: inout Int64,
                             copied: inout Int,
                             errors: inout Int,
                             status: FFBackupStatus) {
        let fm = FileManager.default
        let names: [String]
        do {
            names = try fm.contentsOfDirectory(atPath: src.path).sorted()
        } catch {
            errors += 1
            return
        }
        for name in names {
            if name == ".com.apple.mobile_container_manager.metadata.plist" { continue }
            let url = src.appendingPathComponent(name)
            let rel = relPrefix.isEmpty ? name : relPrefix + "/" + name
            let attrs = (try? fm.attributesOfItem(atPath: url.path)) ?? [:]
            let type = attrs[.type] as? FileAttributeType
            if type == .typeSymbolicLink { continue }
            if type == .typeDirectory {
                if copyFiles {
                    let dest = filesRoot.appendingPathComponent(rel, isDirectory: true)
                    try? fm.createDirectory(at: dest, withIntermediateDirectories: true)
                }
                walk(src: url, relPrefix: rel, copyFiles: copyFiles,
                     manifest: manifest, already: already, scanned: &scanned, totalBytes: &totalBytes,
                     copied: &copied, errors: &errors, status: status)
                continue
            }
            guard type == .typeRegular else { continue }
            if already.contains(rel) { continue }
            scanned += 1
            let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
            totalBytes += size
            var sha256 = SHA256()
            var sha1 = Insecure.SHA1()
            var writeHandle: FileHandle?
            if copyFiles {
                let dest = filesRoot.appendingPathComponent(rel, isDirectory: false)
                try? fm.createDirectory(at: dest.deletingLastPathComponent(),
                                        withIntermediateDirectories: true)
                writeHandle = try? FileHandle(forWritingTo: dest)
                if writeHandle == nil {
                    _ = fm.createFile(atPath: dest.path, contents: nil)
                    writeHandle = try? FileHandle(forWritingTo: dest)
                }
            }
            var failed = false
            do {
                let readHandle = try FileHandle(forReadingFrom: url)
                defer { try? readHandle.close() }
                while true {
                    let data = try readHandle.read(upToCount: 4 * 1024 * 1024) ?? Data()
                    if data.isEmpty { break }
                    sha256.update(data: data)
                    sha1.update(data: data)
                    if let writeHandle {
                        try writeHandle.write(contentsOf: data)
                    }
                }
                try writeHandle?.close()
                if copyFiles { copied += 1 }
            } catch {
                failed = true
                errors += 1
                try? writeHandle?.close()
            }
            let sha256Hex = sha256.finalize().map { String(format: "%02x", $0) }.joined()
            let sha1Hex = sha1.finalize().map { String(format: "%02x", $0) }.joined()
            let line: [String: Any] = [
                "path": rel,
                "size": size,
                "sha1": sha1Hex,
                "sha256": sha256Hex,
                "error": failed ? "read/write" : "none",
            ]
            if let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) {
                try? manifest.write(contentsOf: data)
                try? manifest.write(contentsOf: Data([0x0A]))
            }
            if scanned % 25 == 0 {
                let snapshotFiles = scanned
                let snapshotBytes = totalBytes
                let snapshotCopied = copied
                let snapshotErrors = errors
                DispatchQueue.main.async {
                    status.files = snapshotFiles
                    status.bytes = snapshotBytes
                    status.copied = snapshotCopied
                    status.errors = snapshotErrors
                    status.message = "Escaneando… \(snapshotFiles) ficheros"
                }
            }
        }
    }
}
