import Foundation

/// Exporta la selección del estudio. La inyección real de assets de Free Fire
/// requiere el motor/túnel de Skins; aquí dejamos el punto de extensión y un
/// manifiesto verificable de la configuración elegida.
struct SkinSelectionManifest: Codable {
    let version: Int
    let generatedAt: TimeInterval
    let selections: [String: String]
    let ids: [String: String]
}

enum SkinSelectionExporter {
    static func export(selection: [String: Int]) throws -> URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let directory = base.appendingPathComponent("JARVIS/Skins", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var names: [String: String] = [:]
        var ids: [String: String] = [:]
        for category in SkinCatalog.categories {
            let option = SkinCatalog.selectedOption(in: category, selection: selection)
            names[category.id] = option.name
            ids[category.id] = option.id
        }
        let manifest = SkinSelectionManifest(
            version: 1,
            generatedAt: Date().timeIntervalSince1970,
            selections: names,
            ids: ids
        )
        let data = try JSONEncoder().encode(manifest)
        let url = directory.appendingPathComponent("selection-\(Int(manifest.generatedAt)).json")
        try data.write(to: url, options: .atomic)
        return url
    }
}
