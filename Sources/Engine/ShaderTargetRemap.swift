import Foundation

/// Corrige el destino del bundle de shaders cuando Free Fire cambió el nombre
/// del archivo (`shaders.XXXX`) tras una actualización. El generador Holo usa
/// un nombre fijo; si no existe, antes se escribía un archivo nuevo que el
/// juego no carga. Aquí se busca el `shaders.*` real en el contenedor y se
/// reescribe la regla del paquete para apuntar a ese archivo.
///
/// Solo actúa sobre rutas `.../gameassetbundles/shaders.*` de Free Fire normal
/// o MAX. Si no puede listar el directorio o el nombre original existe, no
/// toca nada.
enum ShaderTargetRemap {
    private static let ffthExpectedSize = 1_486_274
    private static let ffmaxExpectedSize = 1_459_330

    static func apply(to project: inout EnginePatchProject) -> [String] {
        var changed: [String] = []
        for index in project.rules.indices {
            let rule = project.rules[index]
            let bundle = rule.bundleID.lowercased()
            guard bundle == "com.dts.freefireth" || bundle == "com.dts.freefiremax" else { continue }
            guard rule.relativePath.contains("/gameassetbundles/shaders.") else { continue }

            let originalName = (rule.relativePath as NSString).lastPathComponent
            let parentRelative = (rule.relativePath as NSString).deletingLastPathComponent
            guard !originalName.isEmpty, !parentRelative.isEmpty else { continue }
            guard let root = try? ContainerResolver.resolve(bundleID: rule.bundleID) else { continue }
            let parentURL = root.appendingPathComponent(parentRelative, isDirectory: true)

            var names: [String] = []
            do {
                try GrantRetry.withGrant(path: parentURL.path, writable: false) {
                    names = try FileManager.default.contentsOfDirectory(atPath: parentURL.path)
                }
            } catch {
                continue
            }
            let candidates = names.filter { name in
                guard name.hasPrefix("shaders.") else { return false }
                var isDirectory: ObjCBool = false
                let path = parentURL.appendingPathComponent(name).path
                guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
                      !isDirectory.boolValue else { return false }
                return true
            }
            guard !candidates.isEmpty else { continue }

            let expected = bundle == "com.dts.freefiremax" ? ffmaxExpectedSize : ffthExpectedSize
            let scored = candidates.map { name -> (String, Int, TimeInterval) in
                let url = parentURL.appendingPathComponent(name)
                return (name, size(of: url) ?? 0, mtime(of: url) ?? 0)
            }
            let chosen = scored.sorted { lhs, rhs in
                let ld = abs(lhs.1 - expected)
                let rd = abs(rhs.1 - expected)
                if ld != rd { return ld < rd }
                if lhs.2 != rhs.2 { return lhs.2 > rhs.2 }
                return lhs.0 < rhs.0
            }.first!.0
            guard chosen != originalName else { continue }
            let newRelative = parentRelative + "/" + chosen
            project.rules[index].relativePath = newRelative
            changed.append("\(originalName) → \(chosen)")
        }
        return changed
    }

    private static func size(of url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int
    }

    private static func mtime(of url: URL) -> TimeInterval? {
        ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date)?
            .timeIntervalSince1970
    }
}
