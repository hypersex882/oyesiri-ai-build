import Foundation

// MARK: - HOLO 3D · modelos del catálogo de armas reales
//
// Los sirve el Estudio en `GET /api/ff/weapons` (sesión válida):
// modelos GLB extraídos del cliente del juego (malla + textura embebida)
// con su SHA-256 para verificación en la app.

/// Respuesta completa de `GET /api/ff/weapons`.
struct HoloWeaponCatalog: Decodable {
    let ok: Bool
    let count: Int
    let weapons: [HoloWeapon]
    let catalogSha256: String?

    enum CodingKeys: String, CodingKey {
        case ok
        case count
        case weapons
        case catalogSha256 = "catalog_sha256"
    }
}

/// Un arma real del juego disponible para el preview 3D.
struct HoloWeapon: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let archetype: String
    let bytes: Int
    let vertices: Int
    let triangles: Int
    let sha256: String
    /// Ruta autenticada, p. ej. `/api/ff/weapons/ak47.glb`.
    let glb: String
    let texture: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case archetype
        case bytes
        case vertices
        case triangles
        case sha256
        case glb
        case texture
    }

    /// Resumen corto para la ficha («AK47 · 1.871 v · 1.348 tri»).
    var badge: String {
        let v = vertices > 0 ? "\(vertices) v" : ""
        let t = triangles > 0 ? "\(triangles) tri" : ""
        let parts = [v, t].filter { !$0.isEmpty }
        return parts.isEmpty ? archetype : parts.joined(separator: " · ")
    }
}
