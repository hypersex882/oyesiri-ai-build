import Foundation

/// Un ítem real del motor de Skins (capa de catálogo).
///
/// `globalIndex` es el índice **global** dentro de
/// `alokWardrobe.assets.itemCatalog[campo]`; es el valor que se envía al motor
/// en la selección. No coincide con la posición que ocupa en el picker cuando
/// se filtra por versión o se ocultan opciones.
struct SkinEngineItem: Identifiable {
    let field: String
    let id: String
    /// Nombre del motor (inglés/vietnamita romanizado).
    let engineName: String
    /// Nombre en español del catálogo local (si existe), si no el del motor.
    let displayName: String
    let isDefault: Bool
    let globalIndex: Int
    let availableNormal: Bool
    let availableMax: Bool

    func isAvailable(for version: SkinGameVersion) -> Bool {
        switch version {
        case .normal: return availableNormal
        case .max: return availableMax
        }
    }
}

/// Una categoría del catálogo real, con sus ítems en el orden del motor.
struct SkinCatalogCategory: Identifiable {
    let field: String
    let title: String
    /// Todos los ítems del campo (incluidos los no disponibles en la versión).
    let items: [SkinEngineItem]

    var id: String { field }

    func item(globalIndex: Int) -> SkinEngineItem? {
        items.first { $0.globalIndex == globalIndex }
    }

    func availableItems(for version: SkinGameVersion) -> [SkinEngineItem] {
        items.filter { $0.isAvailable(for: version) }
    }

    func firstAvailable(for version: SkinGameVersion) -> SkinEngineItem? {
        availableItems(for: version).first
    }

    func defaultItem(for version: SkinGameVersion) -> SkinEngineItem? {
        let available = availableItems(for: version)
        if let marked = available.first(where: { $0.isDefault }) {
            return marked
        }
        if let suffix = available.first(where: { $0.id.hasSuffix("-default") }) {
            return suffix
        }
        return available.first
    }
}

/// Foto del catálogo del motor para una sesión.
struct SkinCatalogSnapshot {
    let characterID: String
    let characterName: String
    let categories: [SkinCatalogCategory]

    static let fieldOrder: [String] = [
        "hair", "top", "bottom", "shoes", "mask", "face", "action"
    ]

    static let fieldTitles: [String: String] = [
        "hair": "Cabello",
        "top": "Camiseta",
        "bottom": "Pantalón",
        "shoes": "Zapatos",
        "mask": "Máscara",
        "face": "Cara",
        "action": "Acción"
    ]

    static let fieldIcons: [String: String] = [
        "hair": "scissors",
        "top": "tshirt.fill",
        "bottom": "figure.walk",
        "shoes": "shoeprints.fill",
        "mask": "theatermasks.fill",
        "face": "face.smiling.fill",
        "action": "sparkles"
    ]

    func category(field: String) -> SkinCatalogCategory? {
        categories.first { $0.field == field }
    }

    /// Selección por defecto (índices globales) filtrada a la versión.
    func defaultSelection(for version: SkinGameVersion) -> [String: Int] {
        var selection: [String: Int] = [:]
        for category in categories {
            if let item = category.defaultItem(for: version) {
                selection[category.field] = item.globalIndex
            }
        }
        return selection
    }

    /// Deja una selección válida para la versión: rellena huecos, corrige
    /// índices fuera de rango y cambia opciones que no existen en esa versión.
    func adjustedSelection(
        _ selection: [String: Int],
        for version: SkinGameVersion
    ) -> [String: Int] {
        var adjusted = selection
        for category in categories {
            let current = selection[category.field]
            if let current,
               let item = category.item(globalIndex: current),
               item.isAvailable(for: version) {
                continue
            }
            if let fallback = category.defaultItem(for: version) {
                adjusted[category.field] = fallback.globalIndex
            } else {
                adjusted.removeValue(forKey: category.field)
            }
        }
        // Quita campos que ya no existan en el catálogo.
        let validFields = Set(categories.map { $0.field })
        let obsoleteKeys = adjusted.keys.filter { !validFields.contains($0) }
        for key in obsoleteKeys {
            adjusted.removeValue(forKey: key)
        }
        return adjusted
    }
}

/// Parser del JSON que entrega el motor (`loadCatalogJSON()`).
///
/// Formato esperado:
/// `{ "characterId": "alok", "characterName": "Alok",
///    "versionInventory": { "ios-normal": { "hair": [ids] } },
///    "itemCatalog": { "hair": [ { "id", "name", "isDefault", "globalIndex" } ] } }`
enum SkinCatalogRuntime {

    private struct EngineCatalogPayload: Decodable {
        let characterId: String?
        let characterName: String?
        let versionInventory: [String: [String: [String]]]?
        let itemCatalog: [String: [EngineItemPayload]]?
    }

    private struct EngineItemPayload: Decodable {
        let id: String
        let name: String?
        let isDefault: Bool?
        let globalIndex: Int?

        enum CodingKeys: String, CodingKey {
            case id
            case name
            case isDefault
            case globalIndex
        }
    }

    /// Nombres en español del catálogo local (`SkinCatalog.swift`, 214 ítems)
    /// indexados por el `id` real del motor.
    static let spanishLabels: [String: String] = {
        var labels: [String: String] = [:]
        for category in SkinCatalog.categories {
            for option in category.options {
                let name = option.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty {
                    labels[option.id] = name
                }
            }
        }
        return labels
    }()

    static func makeSnapshot(json: Data) throws -> SkinCatalogSnapshot {
        let payload: EngineCatalogPayload
        do {
            payload = try JSONDecoder().decode(EngineCatalogPayload.self, from: json)
        } catch {
            throw SkinCatalogParseError.invalidJSON
        }
        guard let rawCatalog = payload.itemCatalog, !rawCatalog.isEmpty else {
            throw SkinCatalogParseError.emptyCatalog
        }
        let inventory = payload.versionInventory ?? [:]
        let normalInventory = inventory["ios-normal"] ?? [:]
        let maxInventory = inventory["ios-max"] ?? [:]

        var categories: [SkinCatalogCategory] = []
        for field in SkinCatalogSnapshot.fieldOrder {
            guard let rawItems = rawCatalog[field], !rawItems.isEmpty else { continue }
            let normalIDs = Set(normalInventory[field] ?? [])
            let maxIDs = Set(maxInventory[field] ?? [])

            var indexed: [(index: Int, item: EngineItemPayload)] = []
            indexed.reserveCapacity(rawItems.count)
            for (offset, rawItem) in rawItems.enumerated() {
                let index = rawItem.globalIndex ?? offset
                indexed.append((index: index, item: rawItem))
            }
            indexed.sort { $0.index < $1.index }

            var items: [SkinEngineItem] = []
            for entry in indexed {
                let rawItem = entry.item
                let identifier = rawItem.id
                if identifier.isEmpty { continue }
                if identifier.hasSuffix("-xoa") { continue }
                let engineName = (rawItem.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let label = spanishLabels[identifier]
                let displayName: String
                if let label, !label.isEmpty {
                    displayName = label
                } else if !engineName.isEmpty {
                    displayName = engineName
                } else {
                    displayName = identifier
                }
                let availableNormal = normalIDs.isEmpty ? true : normalIDs.contains(identifier)
                let availableMax = maxIDs.isEmpty ? true : maxIDs.contains(identifier)
                items.append(
                    SkinEngineItem(
                        field: field,
                        id: identifier,
                        engineName: engineName,
                        displayName: displayName,
                        isDefault: rawItem.isDefault ?? false,
                        globalIndex: entry.index,
                        availableNormal: availableNormal,
                        availableMax: availableMax
                    )
                )
            }
            if items.isEmpty { continue }
            categories.append(
                SkinCatalogCategory(
                    field: field,
                    title: SkinCatalogSnapshot.fieldTitles[field] ?? field,
                    items: items
                )
            )
        }
        guard !categories.isEmpty else {
            throw SkinCatalogParseError.emptyCatalog
        }
        return SkinCatalogSnapshot(
            characterID: payload.characterId ?? "alok",
            characterName: payload.characterName ?? "Alok",
            categories: categories
        )
    }
}

/// Errores de parseo del catálogo (se muestran en español por la UI).
enum SkinCatalogParseError: LocalizedError {
    case invalidJSON
    case emptyCatalog

    var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "El catálogo del motor de Skins llegó dañado (JSON no válido)."
        case .emptyCatalog:
            return "El catálogo del motor de Skins llegó vacío."
        }
    }
}
