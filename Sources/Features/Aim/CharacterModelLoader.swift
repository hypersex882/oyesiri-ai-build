import SceneKit
import UIKit

/// Cargador OBJ/MTL mínimo: no depende de ModelIO ni de conversiones externas.
/// Lee el personaje que viene en la app (Resources/Character) y devuelve un
/// SCNNode con sus texturas, listo para el preview 3D.
private struct CharacterGroup {
    var vertices: [SCNVector3] = []
    var normals: [SCNVector3] = []
    var uvs: [CGPoint] = []
    var indices: [Int32] = []
}

enum CharacterModelLoader {

    static func load(
        resourceName: String = "character",
        subdirectory: String = "Character"
    ) -> SCNNode? {
        guard let objURL = bundleURL(resourceName, "obj", subdirectory: subdirectory) else { return nil }
        guard let objText = try? String(contentsOf: objURL, encoding: .utf8) else { return nil }
        let textureDirectory = objURL.deletingLastPathComponent()

        let materialTextures = loadMaterialTextures(
            resourceName: resourceName,
            subdirectory: subdirectory
        )

        var positions: [SCNVector3] = []
        var texcoords: [CGPoint] = []
        var normals: [SCNVector3] = []

        var groups: [String: CharacterGroup] = [:]
        var order: [String] = []
        var currentMaterial = "mat0"

        func ensureGroup(_ name: String) -> CharacterGroup {
            if let existing = groups[name] { return existing }
            groups[name] = CharacterGroup()
            order.append(name)
            return groups[name]!
        }

        for rawLine in objText.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard let head = parts.first else { continue }

            switch head {
            case "v":
                if parts.count >= 4,
                   let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) {
                    positions.append(SCNVector3(x, y, z))
                }
            case "vt":
                if parts.count >= 3,
                   let u = Float(parts[1]), let v = Float(parts[2]) {
                    texcoords.append(CGPoint(x: CGFloat(u), y: CGFloat(1.0 - v)))
                }
            case "vn":
                if parts.count >= 4,
                   let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) {
                    normals.append(SCNVector3(x, y, z))
                }
            case "usemtl":
                if parts.count >= 2 { currentMaterial = parts[1] }
            case "f":
                if parts.count >= 4 {
                    var group = ensureGroup(currentMaterial)
                    var corners: [(v: Int, t: Int, n: Int)] = []
                    for token in parts.dropFirst() {
                        let comps = token.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
                        let vIndex = (Int(comps[0]) ?? 1) - 1
                        var tIndex = -1
                        var nIndex = -1
                        if comps.count > 1, let t = Int(comps[1]) { tIndex = t - 1 }
                        if comps.count > 2, let n = Int(comps[2]) { nIndex = n - 1 }
                        corners.append((vIndex, tIndex, nIndex))
                    }
                    if corners.count >= 3 {
                        for index in 1..<(corners.count - 1) {
                            append(corners[0], to: &group, positions: positions, texcoords: texcoords, normals: normals)
                            append(corners[index], to: &group, positions: positions, texcoords: texcoords, normals: normals)
                            append(corners[index + 1], to: &group, positions: positions, texcoords: texcoords, normals: normals)
                            groups[currentMaterial] = group
                        }
                    }
                }
            default:
                continue
            }
        }

        let holder = SCNNode()
        for name in order {
            guard let group = groups[name], !group.vertices.isEmpty else { continue }
            let vertexSource = SCNGeometrySource(vertices: group.vertices)
            let normalSource = SCNGeometrySource(normals: group.normals)
            let uvSource = SCNGeometrySource(textureCoordinates: group.uvs)
            let element = SCNGeometryElement(indices: group.indices, primitiveType: .triangles)
            let geometry = SCNGeometry(sources: [vertexSource, normalSource, uvSource], elements: [element])

            let material = SCNMaterial()
            material.lightingModel = .blinn
            material.isDoubleSided = true
            material.specular.contents = UIColor(white: 0.22, alpha: 1)
            material.shininess = 0.12
            if let textureName = materialTextures[name],
               let image = loadImage(
                    textureName,
                    in: textureDirectory,
                    subdirectory: subdirectory
               ) {
                material.diffuse.contents = image
                material.diffuse.wrapS = .repeat
                material.diffuse.wrapT = .repeat
            } else {
                material.diffuse.contents = UIColor(red: 0.55, green: 0.5, blue: 0.55, alpha: 1)
            }
            material.emission.contents = UIColor(red: 0.22, green: 0.02, blue: 0.05, alpha: 1)
            material.emission.intensity = 0.18
            geometry.materials = [material]

            holder.addChildNode(SCNNode(geometry: geometry))
        }

        return holder.childNodes.isEmpty ? nil : holder
    }

    // MARK: - Utilidades

    private static func append(
        _ corner: (v: Int, t: Int, n: Int),
        to group: inout CharacterGroup,
        positions: [SCNVector3],
        texcoords: [CGPoint],
        normals: [SCNVector3]
    ) {
        guard corner.v >= 0, corner.v < positions.count else { return }
        group.indices.append(Int32(group.vertices.count))
        group.vertices.append(positions[corner.v])
        if corner.n >= 0, corner.n < normals.count {
            group.normals.append(normals[corner.n])
        } else {
            group.normals.append(SCNVector3(0, 1, 0))
        }
        if corner.t >= 0, corner.t < texcoords.count {
            group.uvs.append(texcoords[corner.t])
        } else {
            group.uvs.append(CGPoint.zero)
        }
    }

    private static func bundleURL(
        _ name: String,
        _ ext: String,
        subdirectory: String = "Character"
    ) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory)
            ?? Bundle.main.url(forResource: name, withExtension: ext)
    }

    private static func loadMaterialTextures(
        resourceName: String,
        subdirectory: String
    ) -> [String: String] {
        guard let mtlURL = bundleURL(resourceName, "mtl", subdirectory: subdirectory),
              let text = try? String(contentsOf: mtlURL, encoding: .utf8) else {
            return [:]
        }
        var map: [String: String] = [:]
        var current = ""
        for rawLine in text.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("newmtl ") {
                current = String(line.dropFirst("newmtl ".count)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("map_Kd "), !current.isEmpty {
                map[current] = String(line.dropFirst("map_Kd ".count)).trimmingCharacters(in: .whitespaces)
            }
        }
        return map
    }

    private static func loadImage(
        _ fileName: String,
        in directory: URL,
        subdirectory: String = "Character"
    ) -> UIImage? {
        let direct = directory.appendingPathComponent(fileName)
        if let image = UIImage(contentsOfFile: direct.path) {
            return image
        }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: subdirectory)
            ?? Bundle.main.url(forResource: base, withExtension: ext) {
            return UIImage(contentsOfFile: url.path)
        }
        return nil
    }
}
