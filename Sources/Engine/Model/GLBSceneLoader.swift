import Foundation
import SceneKit
import UIKit
import simd

/// Cargador mínimo de glTF 2.0 binario (GLB) para SceneKit.
///
/// Objetivo: cargar personajes/outfits estáticos (mallas + materiales + texturas
/// embebidas) sin depender de ModelIO ni de conversiones externas. El GLB de
/// referencia es de Sketchfab: 6 mallas, 6 materiales, 6 PNG embebidos, sin
/// skins ni animaciones, con un nodo raíz cuya `matrix` convierte Z-up a Y-up.
///
/// Decisiones importantes:
///  * Todo el parseo es defensivo: ningún acceso a buffer/accessor se hace sin
///    validar offsets y longitudes; no se usan `try!` ni force-unwraps.
///  * Los materiales usan `.blinn` (no `.physicallyBased`) porque el rig actual
///    ilumina con luces direccionales/omni y PBR quedaría prácticamente negro.
///  * Las coordenadas UV de glTF tienen origen arriba-izquierda; SceneKit las
///    espera abajo-izquierda, así que se invierte V (igual que el loader OBJ).
///  * El loader solo procesa datos: no toca la escena ni la main thread. El
///    SCNNode resultante debe asignarse desde main.
enum GLBSceneLoader {

    /// Resultado de una carga correcta.
    struct LoadedModel {
        /// Raíz contenedora; conserva la jerarquía y transformaciones del GLB.
        let node: SCNNode
        /// Bounds mundiales reales antes de normalizar (Y-up, espacio del GLB).
        let minBounds: SCNVector3
        let maxBounds: SCNVector3
        /// Primitivas convertidas a SCNGeometry (no confundir con `meshes` glTF).
        let meshCount: Int
        /// Materiales glTF instanciados realmente por alguna primitiva.
        let materialCount: Int
        /// Imágenes distintas decodificadas con UIImage.
        let textureCount: Int
        /// Incidencias no fatales (extensiones ignoradas, texturas caídas, etc.).
        let warnings: [String]
    }

    /// Escala/posición de encuadre calculadas **solo con los bounds ya
    /// parseados** (`LoadedModel.minBounds/maxBounds`). No recorre vértices.
    struct PreviewNormalization {
        let scale: Float
        let position: SCNVector3
    }

    enum GLBError: LocalizedError {
        case invalidHeader
        case unsupportedVersion
        case truncated
        case badJSON
        case tooLarge(Int)
        case unsupportedPrimitive
        case missingAttribute(String)
        case indexOutOfBounds
        case noMeshes
        case decodeFailed(String)

        var errorDescription: String? {
            switch self {
            case .invalidHeader:
                return "El archivo no es un GLB válido (cabecera incorrecta)."
            case .unsupportedVersion:
                return "Versión de glTF no soportada; se requiere GLB 2.0."
            case .truncated:
                return "El GLB está truncado o declara longitudes incoherentes."
            case .badJSON:
                return "El chunk JSON del GLB no es un objeto JSON válido."
            case .tooLarge(let bytes):
                return "El GLB o sus buffers superan el límite permitido (\(bytes) bytes)."
            case .unsupportedPrimitive:
                return "Primitiva no soportada: solo triángulos (modo 4) o triangle strip (modo 5)."
            case .missingAttribute(let name):
                return "Falta el atributo obligatorio \(name) en una primitiva."
            case .indexOutOfBounds:
                return "Índice fuera de rango en buffers, accessors, materiales o nodos."
            case .noMeshes:
                return "El GLB no contiene mallas renderizables."
            case .decodeFailed(let detail):
                return "No se pudo decodificar el GLB: \(detail)"
            }
        }
    }

    // MARK: - API

    /// Carga un GLB desde memoria. No modifica `data`.
    static func load(data: Data) throws -> LoadedModel {
        guard data.count >= 12 else { throw GLBError.truncated }
        guard data.count <= glbMaxContainerBytes else { throw GLBError.tooLarge(data.count) }

        let container = try parseContainer(data)
        let context = GLBParseContext(json: container.json, bin: container.bin)
        for warning in container.warnings {
            context.warn(warning)
        }
        try context.prepare()

        let root = try context.buildScene()
        guard context.meshCount > 0, context.hasBounds else {
            throw GLBError.noMeshes
        }

        let minBounds = context.minBounds
        let maxBounds = context.maxBounds
        guard minBounds.x.isFinite, minBounds.y.isFinite, minBounds.z.isFinite,
              maxBounds.x.isFinite, maxBounds.y.isFinite, maxBounds.z.isFinite else {
            throw GLBError.decodeFailed("los bounds calculados no son finitos")
        }

        return LoadedModel(
            node: root,
            minBounds: SCNVector3(minBounds.x, minBounds.y, minBounds.z),
            maxBounds: SCNVector3(maxBounds.x, maxBounds.y, maxBounds.z),
            meshCount: context.meshCount,
            materialCount: context.materialCount,
            textureCount: context.imageCache.count,
            warnings: context.warnings
        )
    }

    /// Carga un GLB desde disco (los buffers deben estar embebidos en el GLB).
    static func load(url: URL) throws -> LoadedModel {
        // Comprobar el tamaño antes de leer para no reservar un archivo enorme.
        if let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
           let fileSize = values.fileSize,
           fileSize > glbMaxContainerBytes {
            throw GLBError.tooLarge(fileSize)
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw GLBError.decodeFailed(
                "no se pudo leer \(url.lastPathComponent): \(error.localizedDescription)"
            )
        }
        return try load(data: data)
    }

    /// Normaliza un modelo **ya parseado** usando sus bounds (A-FF2).
    ///
    /// `LoadedModel.minBounds/maxBounds` se calcularon en `buildScene()` con
    /// cada primitiva transformada al espacio raíz, exactamente el mismo espacio
    /// que recorría `computeVertexBounds(of:)`. Por eso la escala/posición son
    /// idénticas a `normalizeForPreview(_ node:)` pero en O(1): **no clona el
    /// nodo ni recorre vértices**. El parseo pesado ya ocurrió en background; en
    /// main solo se aplican escala/posición al contenedor.
    static func normalizeForPreview(_ model: LoadedModel, targetHeight: Float = 2.05) -> SCNNode {
        normalizeForPreview(
            model,
            normalization: previewNormalization(
                minBounds: model.minBounds,
                maxBounds: model.maxBounds,
                targetHeight: targetHeight
            )
        )
    }

    /// Variante que recibe la normalización ya calculada (por ejemplo en el
    /// `Task.detached` del parseo): en main solo se asigna escala/posición.
    static func normalizeForPreview(
        _ model: LoadedModel,
        normalization: PreviewNormalization?
    ) -> SCNNode {
        let wrapper = SCNNode()
        wrapper.name = "GLB_Preview"
        wrapper.eulerAngles = SCNVector3Zero
        wrapper.addChildNode(model.node)

        // Si el background no pudo calcularla, se resuelve aquí con los bounds
        // (sigue siendo O(1), sin recorrer vértices).
        guard let normalization = normalization ?? previewNormalization(
            minBounds: model.minBounds,
            maxBounds: model.maxBounds
        ) else {
            return wrapper
        }
        wrapper.scale = SCNVector3(
            normalization.scale,
            normalization.scale,
            normalization.scale
        )
        wrapper.position = normalization.position
        return wrapper
    }

    /// Cálculo puro del encuadre (altura objetivo 2.05, pies en y=0, centrado
    /// X/Z). `nil` si los bounds no permiten normalizar.
    static func previewNormalization(
        minBounds: SCNVector3,
        maxBounds: SCNVector3,
        targetHeight: Float = 2.05
    ) -> PreviewNormalization? {
        let height = maxBounds.y - minBounds.y
        guard height.isFinite, height > 0.001, targetHeight > 0.001 else {
            return nil
        }
        let scale = targetHeight / height
        guard scale.isFinite, scale > 0 else { return nil }

        let centerX = (minBounds.x + maxBounds.x) * 0.5
        let centerZ = (minBounds.z + maxBounds.z) * 0.5
        return PreviewNormalization(
            scale: scale,
            position: SCNVector3(
                -centerX * scale,
                -minBounds.y * scale,
                -centerZ * scale
            )
        )
    }

    /// Escala/centra el nodo como el OBJ actual: altura objetivo 2.05, pies en
    /// y = 0, centrado en x/z y `eulerAngles` en cero.
    ///
    /// **Coste:** clona el nodo y recorre todos los vértices. Se conserva para
    /// compatibilidad/tests, pero el preview **no** debe usarlo en main con un
    /// GLB: `normalizeForPreview(_ model:)` hace lo mismo con los bounds ya
    /// calculados.
    static func normalizeForPreview(_ node: SCNNode, targetHeight: Float = 2.05) -> SCNNode {
        let wrapper = SCNNode()
        wrapper.name = "GLB_Preview"
        wrapper.eulerAngles = SCNVector3Zero

        let clone = node.clone()
        wrapper.addChildNode(clone)

        guard let bounds = computeVertexBounds(of: clone) else {
            return wrapper
        }

        let height = bounds.max.y - bounds.min.y
        guard height.isFinite, height > 0.001, targetHeight > 0.001 else {
            return wrapper
        }

        let scale = targetHeight / height
        guard scale.isFinite, scale > 0 else {
            return wrapper
        }

        let centerX = (bounds.min.x + bounds.max.x) * 0.5
        let centerZ = (bounds.min.z + bounds.max.z) * 0.5

        wrapper.scale = SCNVector3(scale, scale, scale)
        wrapper.position = SCNVector3(
            -centerX * scale,
            -bounds.min.y * scale,
            -centerZ * scale
        )
        wrapper.eulerAngles = SCNVector3Zero
        return wrapper
    }

    // MARK: - Contenedor GLB

    /// Parsea cabecera y chunks. Devuelve JSON, BIN y avisos no fatales.
    private static func parseContainer(_ data: Data) throws -> GLBContainer {
        guard let magic = GLBByte.readUInt32(data, at: 0), magic == 0x46546C67 else {
            throw GLBError.invalidHeader
        }
        guard let version = GLBByte.readUInt32(data, at: 4), version == 2 else {
            throw GLBError.unsupportedVersion
        }
        guard let declaredRaw = GLBByte.readUInt32(data, at: 8) else {
            throw GLBError.truncated
        }

        let declaredLength = Int(declaredRaw)
        guard declaredLength >= 12, declaredLength <= data.count else {
            throw GLBError.truncated
        }

        var warnings: [String] = []
        if declaredLength < data.count {
            warnings.append("El GLB declara \(declaredLength) B pero hay \(data.count) B; se ignoran los bytes extra.")
        }

        var offset = 12
        var chunkIndex = 0
        var jsonChunk: Data?
        var binChunk = Data()

        while offset + 8 <= declaredLength {
            guard let chunkLengthRaw = GLBByte.readUInt32(data, at: offset),
                  let chunkType = GLBByte.readUInt32(data, at: offset + 4) else {
                throw GLBError.truncated
            }
            let chunkLength = Int(chunkLengthRaw)
            offset += 8

            guard chunkLength >= 0, chunkLength <= declaredLength - offset else {
                throw GLBError.truncated
            }

            let start = data.startIndex + offset
            let end = start + chunkLength
            let payload = data[start..<end]

            // El primer chunk de un GLB debe ser siempre el JSON.
            if chunkIndex == 0 && chunkType != 0x4E4F534A {
                throw GLBError.badJSON
            }

            switch chunkType {
            case 0x4E4F534A: // JSON
                if jsonChunk != nil {
                    warnings.append("Chunk JSON duplicado; se conserva el primero.")
                } else {
                    // Copia explícita: el chunk JSON es pequeño y así el parser
                    // JSON recibe un Data con índices desde cero.
                    jsonChunk = Data(payload)
                }
            case 0x004E4942: // BIN
                if !binChunk.isEmpty {
                    warnings.append("Chunk BIN duplicado; se conserva el primero.")
                } else {
                    binChunk = Data(payload)
                }
            default:
                warnings.append(
                    "Chunk GLB desconocido 0x\(String(chunkType, radix: 16)) ignorado."
                )
            }

            if chunkLength % 4 != 0 {
                warnings.append("Chunk GLB de \(chunkLength) B no alineado a 4 bytes.")
            }

            offset += chunkLength
            chunkIndex += 1
        }

        guard offset == declaredLength else { throw GLBError.truncated }
        guard var jsonBytes = jsonChunk, !jsonBytes.isEmpty else { throw GLBError.badJSON }

        // El padding JSON debe ser 0x20, pero algunos exportadores usan NUL.
        while let last = jsonBytes.last,
              last == 0x00 || last == 0x20 || last == 0x09 || last == 0x0A || last == 0x0D {
            jsonBytes.removeLast()
        }
        guard !jsonBytes.isEmpty else { throw GLBError.badJSON }

        guard let object = try? JSONSerialization.jsonObject(with: jsonBytes, options: []),
              let json = object as? [String: Any] else {
            throw GLBError.badJSON
        }
        return GLBContainer(json: json, bin: binChunk, warnings: warnings)
    }
}

// MARK: - Límites del loader

/// Tamaño máximo del contenedor GLB de entrada (64 MB).
private let glbMaxContainerBytes = 64 * 1024 * 1024
/// Suma máxima de buffers declarados/expandidos (128 MB), incluidos data URIs.
private let glbMaxExpandedBytes = 128 * 1024 * 1024
/// Máximo de componentes Float que un accessor puede materializar (24 MB).
private let glbMaxDecodedValues = 6_000_000
/// Profundidad máxima de la jerarquía de nodos (protege contra ciclos/abuso).
private let glbMaxNodeDepth = 256

// MARK: - Tipos internos

private typealias GLBLoadError = GLBSceneLoader.GLBError

private struct GLBContainer {
    let json: [String: Any]
    let bin: Data
    let warnings: [String]
}

private struct GLBBufferView {
    let bufferIndex: Int
    let offset: Int
    let length: Int
    let stride: Int?
}

/// Contexto de una carga. Es una clase para no arrastrar `inout` por todo el
/// parseo; no se comparte entre hilos y muere al terminar `load`.
private final class GLBParseContext {

    let json: [String: Any]
    let bin: Data

    private(set) var buffers: [Data] = []
    private(set) var bufferViews: [GLBBufferView] = []
    private(set) var accessors: [[String: Any]] = []
    private(set) var meshes: [[String: Any]] = []
    private(set) var materials: [[String: Any]] = []
    private(set) var textures: [[String: Any]] = []
    private(set) var images: [[String: Any]] = []
    private(set) var samplers: [[String: Any]] = []

    var warnings: [String] = []
    var imageCache: [Int: UIImage] = [:]
    var materialCache: [Int: SCNMaterial] = [:]

    var meshCount = 0
    var materialCount = 0
    var hasBounds = false
    var minBounds = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
    var maxBounds = SIMD3<Float>(repeating: -Float.greatestFiniteMagnitude)

    private lazy var fallbackMaterial: SCNMaterial = {
        let material = SCNMaterial()
        material.name = "GLB_Default"
        material.lightingModel = .blinn
        material.diffuse.contents = UIColor(white: 0.62, alpha: 1)
        material.specular.contents = UIColor(white: 0.22, alpha: 1)
        material.shininess = 0.12
        material.isDoubleSided = true
        return material
    }()

    init(json: [String: Any], bin: Data) {
        self.json = json
        self.bin = bin
    }

    func warn(_ message: String) {
        guard warnings.count < 200 else { return }
        if !warnings.contains(message) {
            warnings.append(message)
        }
    }

    // MARK: Preparación

    func prepare() throws {
        guard let bufferDefs = GLBJSON.objectArray(json["buffers"]) else {
            throw GLBLoadError.badJSON
        }
        guard let viewDefs = GLBJSON.objectArray(json["bufferViews"]) else {
            throw GLBLoadError.badJSON
        }
        guard let accessorDefs = GLBJSON.objectArray(json["accessors"]) else {
            throw GLBLoadError.badJSON
        }
        guard let meshDefs = GLBJSON.objectArray(json["meshes"]) else {
            throw GLBLoadError.badJSON
        }
        guard let materialDefs = GLBJSON.objectArray(json["materials"]) else {
            throw GLBLoadError.badJSON
        }
        guard let textureDefs = GLBJSON.objectArray(json["textures"]) else {
            throw GLBLoadError.badJSON
        }
        guard let imageDefs = GLBJSON.objectArray(json["images"]) else {
            throw GLBLoadError.badJSON
        }
        guard let samplerDefs = GLBJSON.objectArray(json["samplers"]) else {
            throw GLBLoadError.badJSON
        }

        accessors = accessorDefs
        meshes = meshDefs
        materials = materialDefs
        textures = textureDefs
        images = imageDefs
        samplers = samplerDefs

        try prepareBuffers(bufferDefs)
        try prepareBufferViews(viewDefs)
        checkExtensions()
        checkIgnoredSceneFeatures()
    }

    private func prepareBuffers(_ defs: [[String: Any]]) throws {
        var total = 0
        for (index, definition) in defs.enumerated() {
            guard let declared = GLBJSON.int(definition["byteLength"]), declared >= 0 else {
                throw GLBLoadError.badJSON
            }

            let (newTotal, overflow) = total.addingReportingOverflow(declared)
            guard !overflow, newTotal <= glbMaxExpandedBytes else {
                throw GLBLoadError.tooLarge(glbMaxExpandedBytes)
            }
            total = newTotal

            let data: Data
            if let uriValue = definition["uri"] {
                guard let uri = uriValue as? String else {
                    throw GLBLoadError.decodeFailed("buffer \(index) con uri inválido")
                }
                data = try GLBJSON.decodeDataURI(uri, maxBytes: glbMaxExpandedBytes)
            } else if index == 0 {
                guard bin.count >= declared else { throw GLBLoadError.truncated }
                data = bin
            } else {
                throw GLBLoadError.decodeFailed("buffer \(index) sin uri y sin chunk BIN")
            }

            guard data.count >= declared else { throw GLBLoadError.truncated }
            if declared == data.count {
                buffers.append(data)
            } else {
                // El BIN chunk puede llevar hasta 3 bytes de padding.
                buffers.append(Data(data.prefix(declared)))
            }
        }
    }

    private func prepareBufferViews(_ defs: [[String: Any]]) throws {
        for definition in defs {
            guard let bufferIndex = GLBJSON.int(definition["buffer"]),
                  let length = GLBJSON.int(definition["byteLength"]),
                  length >= 0 else {
                throw GLBLoadError.badJSON
            }
            let offset = GLBJSON.int(definition["byteOffset"]) ?? 0
            guard offset >= 0, bufferIndex >= 0, bufferIndex < buffers.count else {
                throw GLBLoadError.indexOutOfBounds
            }

            let buffer = buffers[bufferIndex]
            guard offset <= buffer.count, length <= buffer.count - offset else {
                throw GLBLoadError.indexOutOfBounds
            }

            let stride = GLBJSON.int(definition["byteStride"])
            if let stride, stride <= 0 {
                throw GLBLoadError.indexOutOfBounds
            }

            bufferViews.append(
                GLBBufferView(
                    bufferIndex: bufferIndex,
                    offset: offset,
                    length: length,
                    stride: stride
                )
            )
        }
    }

    private func checkExtensions() {
        if json["extensionsUsed"] != nil {
            if let used = GLBJSON.stringArray(json["extensionsUsed"]) {
                for name in used {
                    if name == "KHR_materials_specular" {
                        warn("Extensión KHR_materials_specular ignorada; materiales aproximados con Blinn.")
                    } else if name == "KHR_materials_unlit" {
                        // Se soporta de forma básica: lightingModel = .constant.
                    } else {
                        warn("Extensión \(name) no implementada; se ignora.")
                    }
                }
            } else {
                warn("extensionsUsed no es una lista de strings válida.")
            }
        }

        if json["extensionsRequired"] != nil {
            if let required = GLBJSON.stringArray(json["extensionsRequired"]) {
                let allowed: Set<String> = ["KHR_materials_specular", "KHR_materials_unlit"]
                for name in required where !allowed.contains(name) {
                    // Se avisa y se intenta cargar igualmente: muchas extensiones
                    // de material son ignorables sin romper la geometría.
                    warn("Extensión requerida no soportada: \(name).")
                    break
                }
            } else {
                warn("extensionsRequired no es una lista de strings válida.")
            }
        }
    }

    private func checkIgnoredSceneFeatures() {
        if let skins = json["skins"] as? [Any], !skins.isEmpty {
            warn("El GLB contiene skins; se ignoran (modelo estático).")
        }
        if let animations = json["animations"] as? [Any], !animations.isEmpty {
            warn("El GLB contiene animaciones; se ignoran.")
        }
        if let cameras = json["cameras"] as? [Any], !cameras.isEmpty {
            warn("El GLB contiene cámaras; se ignoran.")
        }
        if let extensions = json["extensions"] as? [String: Any],
           extensions["KHR_lights_punctual"] != nil {
            warn("El GLB contiene luces KHR_lights_punctual; se ignoran.")
        }
    }

    // MARK: Escena y nodos

    func buildScene() throws -> SCNNode {
        guard let nodeDefs = GLBJSON.objectArray(json["nodes"]) else {
            throw GLBLoadError.badJSON
        }
        guard let sceneDefs = GLBJSON.objectArray(json["scenes"]) else {
            throw GLBLoadError.badJSON
        }

        let root = SCNNode()
        root.name = "GLB_Root"

        var rootIndices: [Int] = []
        if !sceneDefs.isEmpty {
            var sceneIndex = GLBJSON.int(json["scene"]) ?? 0
            if sceneIndex < 0 || sceneIndex >= sceneDefs.count {
                warn("Índice de scene fuera de rango; se usa 0.")
                sceneIndex = 0
            }
            guard let indices = GLBJSON.intArray(sceneDefs[sceneIndex]["nodes"]) else {
                throw GLBLoadError.badJSON
            }
            rootIndices = indices
        } else {
            warn("El GLB no define scenes; se usan los nodos sin padre.")
            var childIndices = Set<Int>()
            for node in nodeDefs {
                guard let children = GLBJSON.intArray(node["children"]) else {
                    throw GLBLoadError.badJSON
                }
                childIndices.formUnion(children)
            }
            rootIndices = (0..<nodeDefs.count).filter { !childIndices.contains($0) }
        }

        if rootIndices.isEmpty {
            warn("La escena activa no tiene nodos raíz.")
        }

        var visiting = Set<Int>()
        for index in rootIndices {
            if let node = try instantiateNode(
                index,
                parentWorld: matrix_identity_float4x4,
                depth: 0,
                visiting: &visiting,
                nodes: nodeDefs
            ) {
                root.addChildNode(node)
            }
        }
        return root
    }

    private func instantiateNode(
        _ index: Int,
        parentWorld: simd_float4x4,
        depth: Int,
        visiting: inout Set<Int>,
        nodes: [[String: Any]]
    ) throws -> SCNNode? {
        guard depth < glbMaxNodeDepth else {
            warn("Jerarquía de nodos demasiado profunda; se corta en \(index).")
            return nil
        }
        guard index >= 0, index < nodes.count else {
            throw GLBLoadError.indexOutOfBounds
        }
        if visiting.contains(index) {
            warn("Ciclo detectado en el nodo \(index); se ignora esa rama.")
            return nil
        }
        visiting.insert(index)
        defer { _ = visiting.remove(index) }

        let definition = nodes[index]
        let node = SCNNode()
        node.name = GLBJSON.string(definition["name"]) ?? "Node_\(index)"

        if let matrixValue = definition["matrix"] {
            guard let matrix = GLBJSON.floatArray(matrixValue, count: 16) else {
                throw GLBLoadError.decodeFailed("matrix inválida en el nodo \(index)")
            }
            if definition["translation"] != nil || definition["rotation"] != nil || definition["scale"] != nil {
                warn("Nodo \(index) con matrix y TRS a la vez; se usa matrix.")
            }
            node.simdTransform = GLBMath.matrix(fromColumnMajor: matrix)
        } else {
            if let translationValue = definition["translation"] {
                guard let translation = GLBJSON.floatArray(translationValue, count: 3) else {
                    throw GLBLoadError.decodeFailed("translation inválida en el nodo \(index)")
                }
                node.simdPosition = SIMD3<Float>(translation[0], translation[1], translation[2])
            }

            if let rotationValue = definition["rotation"] {
                guard let rotation = GLBJSON.floatArray(rotationValue, count: 4) else {
                    throw GLBLoadError.decodeFailed("rotation inválida en el nodo \(index)")
                }
                let qx = rotation[0]
                let qy = rotation[1]
                let qz = rotation[2]
                let qw = rotation[3]
                let length = (qx * qx + qy * qy + qz * qz + qw * qw).squareRoot()
                if length > 0.000001 {
                    node.simdOrientation = simd_quatf(
                        ix: qx / length,
                        iy: qy / length,
                        iz: qz / length,
                        r: qw / length
                    )
                } else {
                    warn("Quaternion cero en el nodo \(index); se usa identidad.")
                }
            }

            if let scaleValue = definition["scale"] {
                guard let scale = GLBJSON.floatArray(scaleValue, count: 3) else {
                    throw GLBLoadError.decodeFailed("scale inválida en el nodo \(index)")
                }
                node.simdScale = SIMD3<Float>(scale[0], scale[1], scale[2])
            }
        }

        let world = simd_mul(parentWorld, node.simdTransform)

        if let meshValue = definition["mesh"] {
            guard let meshIndex = GLBJSON.int(meshValue) else {
                throw GLBLoadError.decodeFailed("mesh inválida en el nodo \(index)")
            }
            try attachMesh(meshIndex, to: node, world: world)
        }

        if definition["camera"] != nil {
            warn("Se ignora una cámara declarada en el nodo \(index).")
        }
        if definition["skin"] != nil {
            warn("Se ignora un skin declarado en el nodo \(index).")
        }
        if let extensions = definition["extensions"] as? [String: Any],
           extensions["KHR_lights_punctual"] != nil {
            warn("Se ignoran luces declaradas en el nodo \(index).")
        }

        guard let children = GLBJSON.intArray(definition["children"]) else {
            throw GLBLoadError.badJSON
        }
        for childIndex in children {
            if let child = try instantiateNode(
                childIndex,
                parentWorld: world,
                depth: depth + 1,
                visiting: &visiting,
                nodes: nodes
            ) {
                node.addChildNode(child)
            }
        }

        return node
    }

    private func attachMesh(_ meshIndex: Int, to node: SCNNode, world: simd_float4x4) throws {
        guard meshIndex >= 0, meshIndex < meshes.count else {
            throw GLBLoadError.indexOutOfBounds
        }

        let mesh = meshes[meshIndex]
        let meshName = GLBJSON.string(mesh["name"]) ?? "Mesh_\(meshIndex)"
        guard let primitives = GLBJSON.objectArray(mesh["primitives"]) else {
            throw GLBLoadError.badJSON
        }
        guard !primitives.isEmpty else {
            warn("La malla \(meshName) no tiene primitivas.")
            return
        }

        var built = 0
        if primitives.count == 1 {
            let geometry = try makeGeometry(
                primitive: primitives[0],
                label: meshName,
                world: world
            )
            node.geometry = geometry
            built += 1
        } else {
            let holder = SCNNode()
            holder.name = meshName
            for (primitiveIndex, primitive) in primitives.enumerated() {
                let geometry = try makeGeometry(
                    primitive: primitive,
                    label: "\(meshName)[\(primitiveIndex)]",
                    world: world
                )
                let child = SCNNode(geometry: geometry)
                child.name = "\(meshName)_Primitive_\(primitiveIndex)"
                holder.addChildNode(child)
                built += 1
            }
            if built > 0 {
                node.addChildNode(holder)
            }
        }

        meshCount += built
    }

    // MARK: Geometría

    private func makeGeometry(
        primitive: [String: Any],
        label: String,
        world: simd_float4x4
    ) throws -> SCNGeometry {
        let mode = GLBJSON.int(primitive["mode"]) ?? 4
        guard mode == 4 || mode == 5 else {
            throw GLBLoadError.unsupportedPrimitive
        }
        if primitive["targets"] != nil {
            warn("\(label): morph targets ignorados (modelo estático).")
        }

        guard let attributes = GLBJSON.dictionary(primitive["attributes"]) else {
            throw GLBLoadError.missingAttribute("POSITION")
        }
        guard let positionIndex = GLBJSON.int(attributes["POSITION"]) else {
            throw GLBLoadError.missingAttribute("POSITION")
        }

        let positions = try readPositions(positionIndex)
        guard !positions.isEmpty else {
            throw GLBLoadError.decodeFailed("POSITION vacío en \(label)")
        }

        var normals: [SCNVector3]?
        if let normalIndex = GLBJSON.int(attributes["NORMAL"]) {
            do {
                let candidate = try readNormals(normalIndex)
                if candidate.count == positions.count {
                    normals = candidate
                } else {
                    warn("\(label): NORMAL con \(candidate.count) vértices; se regeneran normales.")
                }
            } catch {
                warn("\(label): NORMAL inválido (\(error.localizedDescription)); se regeneran normales.")
            }
        }

        var uvs: [CGPoint] = []
        if let uvIndex = GLBJSON.int(attributes["TEXCOORD_0"]) {
            do {
                let candidate = try readTexcoords(uvIndex)
                if candidate.count == positions.count {
                    uvs = candidate
                } else {
                    warn("\(label): TEXCOORD_0 con \(candidate.count) UVs; se usan ceros.")
                }
            } catch {
                warn("\(label): TEXCOORD_0 inválido (\(error.localizedDescription)); se usan ceros.")
            }
        }
        if uvs.isEmpty {
            uvs = Array(repeating: CGPoint.zero, count: positions.count)
            warn("\(label): sin TEXCOORD_0; UVs a cero.")
        }

        var indices: [Int32]
        if let indexAccessor = GLBJSON.int(primitive["indices"]) {
            let rawIndices = try readIndices(indexAccessor)
            guard !rawIndices.isEmpty else {
                throw GLBLoadError.decodeFailed("índices vacíos en \(label)")
            }
            indices = try convertToInt32(rawIndices, label: label)
        } else {
            guard positions.count <= Int(Int32.max) else {
                throw GLBLoadError.decodeFailed("\(label): demasiados vértices sin índices")
            }
            indices = (0..<positions.count).map { Int32($0) }
        }

        if mode == 5 {
            indices = try triangulateStrip(indices, label: label)
        }

        guard indices.count >= 3, indices.count % 3 == 0 else {
            throw GLBLoadError.decodeFailed(
                "\(label): \(indices.count) índices no forman triángulos completos"
            )
        }

        let vertexCount = positions.count
        for index in indices where index < 0 || Int(index) >= vertexCount {
            throw GLBLoadError.indexOutOfBounds
        }

        if normals == nil {
            normals = GLBMath.normals(for: positions, indices: indices)
            warn("\(label): sin NORMAL; normales generadas por caras.")
        }

        let vertexSource = SCNGeometrySource(vertices: positions)
        let normalSource = SCNGeometrySource(normals: normals ?? [])
        let uvSource = SCNGeometrySource(textureCoordinates: uvs)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: [vertexSource, normalSource, uvSource], elements: [element])
        geometry.materials = [material(for: primitive["material"])]

        expandBounds(positions, world: world)
        return geometry
    }

    private func convertToInt32(_ values: [UInt32], label: String) throws -> [Int32] {
        var result: [Int32] = []
        result.reserveCapacity(values.count)
        for value in values {
            guard value <= UInt32(Int32.max) else {
                throw GLBLoadError.decodeFailed("\(label): índice \(value) excede Int32")
            }
            result.append(Int32(value))
        }
        return result
    }

    private func triangulateStrip(_ indices: [Int32], label: String) throws -> [Int32] {
        guard indices.count >= 3 else {
            throw GLBLoadError.decodeFailed("\(label): triangle strip con menos de 3 índices")
        }
        guard indices.count <= 4_000_000 else {
            throw GLBLoadError.decodeFailed("\(label): triangle strip demasiado grande")
        }
        var result: [Int32] = []
        result.reserveCapacity((indices.count - 2) * 3)
        for i in 0..<(indices.count - 2) {
            if i % 2 == 0 {
                result.append(indices[i])
                result.append(indices[i + 1])
                result.append(indices[i + 2])
            } else {
                result.append(indices[i + 1])
                result.append(indices[i])
                result.append(indices[i + 2])
            }
        }
        return result
    }

    private func expandBounds(_ positions: [SCNVector3], world: simd_float4x4) {
        var added = false
        for position in positions {
            let point = GLBMath.transform(
                world,
                SIMD3<Float>(position.x, position.y, position.z)
            )
            guard point.x.isFinite, point.y.isFinite, point.z.isFinite else { continue }
            minBounds.x = min(minBounds.x, point.x)
            minBounds.y = min(minBounds.y, point.y)
            minBounds.z = min(minBounds.z, point.z)
            maxBounds.x = max(maxBounds.x, point.x)
            maxBounds.y = max(maxBounds.y, point.y)
            maxBounds.z = max(maxBounds.z, point.z)
            added = true
        }
        if added {
            hasBounds = true
        }
    }

    // MARK: Accessors

    private struct AccessorLayout {
        let count: Int
        let componentType: Int
        let componentSize: Int
        let components: Int
        let normalized: Bool
        let byteOffset: Int
        let view: GLBBufferView?
        let stride: Int
    }

    private func layout(for accessorIndex: Int, expectedType: String) throws -> AccessorLayout {
        guard accessorIndex >= 0, accessorIndex < accessors.count else {
            throw GLBLoadError.indexOutOfBounds
        }
        let accessor = accessors[accessorIndex]

        guard let type = GLBJSON.string(accessor["type"]), type == expectedType else {
            throw GLBLoadError.decodeFailed(
                "accessor \(accessorIndex): se esperaba \(expectedType)"
            )
        }
        guard let components = GLBJSON.componentCount(type), components > 0 else {
            throw GLBLoadError.unsupportedPrimitive
        }
        guard let componentType = GLBJSON.int(accessor["componentType"]),
              let componentSize = GLBJSON.componentSize(componentType) else {
            throw GLBLoadError.unsupportedPrimitive
        }
        guard componentType == 5126 || componentType == 5125 ||
              componentType == 5123 || componentType == 5121 else {
            throw GLBLoadError.unsupportedPrimitive
        }

        guard let count = GLBJSON.int(accessor["count"]), count > 0 else {
            throw GLBLoadError.decodeFailed("accessor \(accessorIndex) sin elementos")
        }
        guard count <= glbMaxDecodedValues,
              components <= glbMaxDecodedValues / count else {
            throw GLBLoadError.decodeFailed("accessor \(accessorIndex) demasiado grande")
        }

        let byteOffset = GLBJSON.int(accessor["byteOffset"]) ?? 0
        guard byteOffset >= 0 else {
            throw GLBLoadError.indexOutOfBounds
        }
        let normalized = GLBJSON.bool(accessor["normalized"]) ?? false

        if accessor["sparse"] != nil {
            warn("Accessor \(accessorIndex) con sparse no soportado; se lee la base.")
        }

        guard let viewValue = accessor["bufferView"] else {
            let elementSize = componentSize * components
            return AccessorLayout(
                count: count,
                componentType: componentType,
                componentSize: componentSize,
                components: components,
                normalized: normalized,
                byteOffset: byteOffset,
                view: nil,
                stride: elementSize
            )
        }

        guard let viewIndex = GLBJSON.int(viewValue),
              viewIndex >= 0, viewIndex < bufferViews.count else {
            throw GLBLoadError.indexOutOfBounds
        }
        let view = bufferViews[viewIndex]
        let elementSize = componentSize * components
        guard elementSize > 0, elementSize <= view.length,
              byteOffset <= view.length - elementSize else {
            throw GLBLoadError.indexOutOfBounds
        }

        let stride = view.stride ?? elementSize
        guard stride >= elementSize else {
            throw GLBLoadError.indexOutOfBounds
        }

        let available = view.length - elementSize - byteOffset
        let maxCount = available / stride + 1
        guard count <= maxCount else {
            throw GLBLoadError.indexOutOfBounds
        }

        return AccessorLayout(
            count: count,
            componentType: componentType,
            componentSize: componentSize,
            components: components,
            normalized: normalized,
            byteOffset: byteOffset,
            view: view,
            stride: stride
        )
    }

    private func readFloatValues(
        accessorIndex: Int,
        expectedType: String
    ) throws -> (count: Int, values: [Float]) {
        let info = try layout(for: accessorIndex, expectedType: expectedType)
        let total = info.count * info.components
        var values: [Float] = []
        values.reserveCapacity(total)

        guard let view = info.view else {
            warn("Accessor \(accessorIndex) sin bufferView; se usan ceros.")
            return (info.count, Array(repeating: 0, count: total))
        }

        let buffer = buffers[view.bufferIndex]
        try buffer.withUnsafeBytes { raw in
            guard raw.count >= info.componentSize else {
                throw GLBLoadError.truncated
            }
            for element in 0..<info.count {
                let elementBase = view.offset + info.byteOffset + element * info.stride
                for component in 0..<info.components {
                    let offset = elementBase + component * info.componentSize
                    guard offset >= 0, offset <= raw.count - info.componentSize else {
                        throw GLBLoadError.indexOutOfBounds
                    }

                    let value: Float
                    switch info.componentType {
                    case 5126: // FLOAT
                        value = Float(bitPattern: GLBByte.readUInt32(raw, at: offset))
                    case 5125: // UNSIGNED_INT
                        let rawValue = GLBByte.readUInt32(raw, at: offset)
                        value = info.normalized
                            ? Float(rawValue) / Float(UInt32.max)
                            : Float(rawValue)
                    case 5123: // UNSIGNED_SHORT
                        let rawValue = GLBByte.readUInt16(raw, at: offset)
                        value = info.normalized
                            ? Float(rawValue) / Float(UInt16.max)
                            : Float(rawValue)
                    case 5121: // UNSIGNED_BYTE
                        let rawValue = GLBByte.readUInt8(raw, at: offset)
                        value = info.normalized
                            ? Float(rawValue) / Float(UInt8.max)
                            : Float(rawValue)
                    default:
                        throw GLBLoadError.unsupportedPrimitive
                    }

                    guard value.isFinite else {
                        throw GLBLoadError.decodeFailed(
                            "accessor \(accessorIndex) contiene NaN/Inf"
                        )
                    }
                    values.append(value)
                }
            }
        }

        return (info.count, values)
    }

    private func readIndices(_ accessorIndex: Int) throws -> [UInt32] {
        let info = try layout(for: accessorIndex, expectedType: "SCALAR")
        guard info.components == 1 else {
            throw GLBLoadError.unsupportedPrimitive
        }
        guard info.componentType == 5121 ||
              info.componentType == 5123 ||
              info.componentType == 5125 else {
            throw GLBLoadError.unsupportedPrimitive
        }
        guard let view = info.view else {
            throw GLBLoadError.decodeFailed("accessor de índices \(accessorIndex) sin bufferView")
        }

        let buffer = buffers[view.bufferIndex]
        var result: [UInt32] = []
        result.reserveCapacity(info.count)

        try buffer.withUnsafeBytes { raw in
            guard raw.count >= info.componentSize else {
                throw GLBLoadError.truncated
            }
            for element in 0..<info.count {
                let offset = view.offset + info.byteOffset + element * info.stride
                guard offset >= 0, offset <= raw.count - info.componentSize else {
                    throw GLBLoadError.indexOutOfBounds
                }
                switch info.componentType {
                case 5125:
                    result.append(GLBByte.readUInt32(raw, at: offset))
                case 5123:
                    result.append(UInt32(GLBByte.readUInt16(raw, at: offset)))
                case 5121:
                    result.append(UInt32(GLBByte.readUInt8(raw, at: offset)))
                default:
                    throw GLBLoadError.unsupportedPrimitive
                }
            }
        }

        return result
    }

    private func readPositions(_ accessorIndex: Int) throws -> [SCNVector3] {
        let (count, values) = try readFloatValues(
            accessorIndex: accessorIndex,
            expectedType: "VEC3"
        )
        var result: [SCNVector3] = []
        result.reserveCapacity(count)
        var index = 0
        while index + 2 < values.count {
            result.append(SCNVector3(values[index], values[index + 1], values[index + 2]))
            index += 3
        }
        return result
    }

    private func readNormals(_ accessorIndex: Int) throws -> [SCNVector3] {
        let (count, values) = try readFloatValues(
            accessorIndex: accessorIndex,
            expectedType: "VEC3"
        )
        var result: [SCNVector3] = []
        result.reserveCapacity(count)
        var index = 0
        while index + 2 < values.count {
            result.append(SCNVector3(values[index], values[index + 1], values[index + 2]))
            index += 3
        }
        return result
    }

    private func readTexcoords(_ accessorIndex: Int) throws -> [CGPoint] {
        let (count, values) = try readFloatValues(
            accessorIndex: accessorIndex,
            expectedType: "VEC2"
        )
        var result: [CGPoint] = []
        result.reserveCapacity(count)
        var index = 0
        while index + 1 < values.count {
            // glTF usa origen arriba-izquierda; SceneKit, abajo-izquierda.
            result.append(CGPoint(x: CGFloat(values[index]), y: CGFloat(1.0 - values[index + 1])))
            index += 2
        }
        return result
    }

    // MARK: Materiales y texturas

    private func material(for rawIndex: Any?) -> SCNMaterial {
        guard let materialIndex = GLBJSON.int(rawIndex) else {
            return fallbackMaterial
        }
        guard materialIndex >= 0, materialIndex < materials.count else {
            warn("Material \(materialIndex) fuera de rango; se usa material por defecto.")
            return fallbackMaterial
        }
        if let cached = materialCache[materialIndex] {
            return cached
        }

        let definition = materials[materialIndex]
        let material = SCNMaterial()
        material.name = GLBJSON.string(definition["name"]) ?? "Material_\(materialIndex)"
        material.lightingModel = .blinn
        material.isDoubleSided = GLBJSON.bool(definition["doubleSided"]) ?? false

        let pbr = GLBJSON.dictionary(definition["pbrMetallicRoughness"]) ?? [:]
        let baseColor = GLBJSON.color(pbr["baseColorFactor"]) ?? SIMD4<Float>(1, 1, 1, 1)
        let metallic = GLBMath.clamp(GLBJSON.float(pbr["metallicFactor"]) ?? 1.0, 0, 1)
        let roughness = GLBMath.clamp(GLBJSON.float(pbr["roughnessFactor"]) ?? 1.0, 0, 1)
        let alphaMode = (GLBJSON.string(definition["alphaMode"]) ?? "OPAQUE").uppercased()

        // Blinn aproximado: el rig actual no usa PBR. Los valores PBR quedan
        // reflejados en el color especular y en el brillo (shininess).
        // 0.8.5: más brillo especular y reflejo de entorno para volumen real.
        material.specular.contents = UIColor(
            white: CGFloat(0.34 + 0.26 * metallic),
            alpha: 1
        )
        material.shininess = CGFloat(max(0.22, (1.0 - min(roughness, 0.72)) * 0.62))
        material.fresnelExponent = 0.9
        material.diffuse.intensity = 1.06

        var hasTexture = false
        if let textureInfo = GLBJSON.dictionary(pbr["baseColorTexture"]),
           let textureIndex = GLBJSON.int(textureInfo["index"]) {
            if let texCoord = GLBJSON.int(textureInfo["texCoord"]), texCoord != 0 {
                warn("\(material.name ?? "material"): baseColorTexture usa TEXCOORD_\(texCoord); solo se soporta TEXCOORD_0.")
            }
            if let textureExtensions = textureInfo["extensions"] as? [String: Any],
               textureExtensions["KHR_texture_transform"] != nil {
                warn("\(material.name ?? "material"): KHR_texture_transform ignorada.")
            }
            if let texture = texture(for: textureIndex, label: material.name ?? "material") {
                material.diffuse.contents = texture
                applySampler(textureIndex: textureIndex, to: material.diffuse)
                hasTexture = true
            }
        }

        if !hasTexture {
            material.diffuse.contents = UIColor(
                red: CGFloat(baseColor.x),
                green: CGFloat(baseColor.y),
                blue: CGFloat(baseColor.z),
                // En OPAQUE el alfa de baseColorFactor se ignora (spec glTF).
                alpha: CGFloat(alphaMode == "OPAQUE" ? 1 : baseColor.w)
            )
        }

        // 0.8.9: mapa de normales (detalle de tela/piel como en el juego).
        if let normalInfo = GLBJSON.dictionary(definition["normalTexture"]),
           let normalIndex = GLBJSON.int(normalInfo["index"]),
           let normalImage = texture(for: normalIndex, label: (material.name ?? "material") + "·normal") {
            material.normal.contents = normalImage
            material.normal.intensity = 1.0
            if let scale = GLBJSON.float(normalInfo["scale"]), scale > 0 {
                material.normal.intensity = CGFloat(max(0.1, min(3.0, scale)))
            }
        }

        if let emissive = GLBJSON.color(definition["emissiveFactor"]),
           emissive.x + emissive.y + emissive.z > 0.0001 {
            material.emission.contents = UIColor(
                red: CGFloat(emissive.x),
                green: CGFloat(emissive.y),
                blue: CGFloat(emissive.z),
                alpha: 1
            )
            material.emission.intensity = 1.0
        }

        if let extensions = definition["extensions"] as? [String: Any],
           extensions["KHR_materials_unlit"] != nil {
            material.lightingModel = .constant
        }

        switch alphaMode {
        case "BLEND":
            material.transparencyMode = .aOne
            material.blendMode = .alpha
            material.writesToDepthBuffer = false
            material.readsFromDepthBuffer = true
            if hasTexture, baseColor.w < 0.999 {
                material.transparency = CGFloat(max(0, min(1, baseColor.w)))
            }
        case "MASK":
            material.transparencyMode = .aOne
            material.writesToDepthBuffer = true
            material.readsFromDepthBuffer = true
            let cutoff = GLBMath.clamp(GLBJSON.float(definition["alphaCutoff"]) ?? 0.5, 0, 1)
            applyAlphaCutoff(cutoff, to: material)
        default:
            material.transparencyMode = .aOne
            material.writesToDepthBuffer = true
            material.readsFromDepthBuffer = true
        }

        materialCache[materialIndex] = material
        materialCount += 1
        return material
    }

    private func texture(for textureIndex: Int, label: String) -> UIImage? {
        guard textureIndex >= 0, textureIndex < textures.count else {
            warn("\(label): texture \(textureIndex) fuera de rango.")
            return nil
        }
        let texture = textures[textureIndex]
        guard let imageIndex = GLBJSON.int(texture["source"]) else {
            warn("\(label): textura sin image source (¿extensión no soportada?).")
            return nil
        }
        guard imageIndex >= 0, imageIndex < images.count else {
            warn("\(label): image \(imageIndex) fuera de rango.")
            return nil
        }
        if let cached = imageCache[imageIndex] {
            return cached
        }
        guard let data = imageData(at: imageIndex) else {
            warn("\(label): no se pudieron leer los bytes de la imagen \(imageIndex).")
            return nil
        }
        guard let image = UIImage(data: data) else {
            warn("\(label): UIImage no pudo decodificar la imagen \(imageIndex).")
            return nil
        }
        imageCache[imageIndex] = image
        return image
    }

    private func imageData(at imageIndex: Int) -> Data? {
        guard imageIndex >= 0, imageIndex < images.count else { return nil }
        let image = images[imageIndex]

        if let uriValue = image["uri"] {
            guard let uri = uriValue as? String else {
                warn("Imagen \(imageIndex) con uri inválido.")
                return nil
            }
            do {
                return try GLBJSON.decodeDataURI(uri, maxBytes: glbMaxExpandedBytes)
            } catch {
                warn("Imagen \(imageIndex): \(error.localizedDescription)")
                return nil
            }
        }

        guard let viewIndex = GLBJSON.int(image["bufferView"]),
              viewIndex >= 0, viewIndex < bufferViews.count else {
            warn("Imagen \(imageIndex) sin bufferView válido.")
            return nil
        }
        let view = bufferViews[viewIndex]
        guard view.bufferIndex >= 0, view.bufferIndex < buffers.count else {
            return nil
        }
        let buffer = buffers[view.bufferIndex]
        guard view.offset <= buffer.count, view.length <= buffer.count - view.offset else {
            warn("Imagen \(imageIndex) excede su buffer.")
            return nil
        }
        return GLBJSON.subdata(buffer, offset: view.offset, length: view.length)
    }

    private func applySampler(textureIndex: Int, to property: SCNMaterialProperty) {
        // Defaults glTF: REPEAT / LINEAR.
        property.wrapS = .repeat
        property.wrapT = .repeat
        guard textureIndex >= 0, textureIndex < textures.count else { return }
        let texture = textures[textureIndex]
        guard let samplerIndex = GLBJSON.int(texture["sampler"]),
              samplerIndex >= 0, samplerIndex < samplers.count else {
            return
        }
        let sampler = samplers[samplerIndex]

        if let wrapS = GLBJSON.int(sampler["wrapS"]) {
            property.wrapS = GLBMath.wrapMode(wrapS)
        }
        if let wrapT = GLBJSON.int(sampler["wrapT"]) {
            property.wrapT = GLBMath.wrapMode(wrapT)
        }
        if let magFilter = GLBJSON.int(sampler["magFilter"]) {
            switch magFilter {
            case 9728: property.magnificationFilter = .nearest
            case 9729: property.magnificationFilter = .linear
            default: break
            }
        }
        if let minFilter = GLBJSON.int(sampler["minFilter"]) {
            switch minFilter {
            case 9728, 9984, 9986: property.minificationFilter = .nearest
            case 9729, 9985, 9987: property.minificationFilter = .linear
            default: break
            }
            switch minFilter {
            case 9984, 9985: property.mipFilter = .nearest
            case 9986, 9987: property.mipFilter = .linear
            default: break
            }
        }
        property.maxAnisotropy = 4
    }

    private func applyAlphaCutoff(_ cutoff: Float, to material: SCNMaterial) {
        // SceneKit no tiene alphaCutoff nativo para .blinn; se aproxima con un
        // fragment shader modifier que descarta píxeles por debajo del umbral.
        // Se usa sintaxis GLSL (`discard;`): SceneKit la traduce a Metal.
        // Se interpola el Float (siempre con punto decimal, sin locale).
        let literal = "\(cutoff)"
        material.shaderModifiers = [
            SCNShaderModifierEntryPoint.fragment: """
            #pragma body
            if (_output.color.a < \(literal)) {
                discard;
            }
            """
        ]
    }
}

// MARK: - Helpers JSON

private enum GLBJSON {

    static func dictionary(_ value: Any?) -> [String: Any]? {
        value as? [String: Any]
    }

    static func objectArray(_ value: Any?) -> [[String: Any]]? {
        guard let raw = value else { return [] }
        guard let array = raw as? [Any] else { return nil }
        var result: [[String: Any]] = []
        result.reserveCapacity(array.count)
        for item in array {
            guard let dictionary = item as? [String: Any] else { return nil }
            result.append(dictionary)
        }
        return result
    }

    static func string(_ value: Any?) -> String? {
        value as? String
    }

    static func stringArray(_ value: Any?) -> [String]? {
        guard let raw = value else { return [] }
        guard let array = raw as? [Any] else { return nil }
        var result: [String] = []
        result.reserveCapacity(array.count)
        for item in array {
            guard let string = item as? String else { return nil }
            result.append(string)
        }
        return result
    }

    static func int(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber else { return nil }
        let double = number.doubleValue
        guard double.isFinite,
              double.rounded(.towardZero) == double,
              double >= -9.0e15, double <= 9.0e15 else {
            return nil
        }
        return Int(double)
    }

    static func intArray(_ value: Any?) -> [Int]? {
        guard let raw = value else { return [] }
        guard let array = raw as? [Any] else { return nil }
        var result: [Int] = []
        result.reserveCapacity(array.count)
        for item in array {
            guard let integer = int(item) else { return nil }
            result.append(integer)
        }
        return result
    }

    static func float(_ value: Any?) -> Float? {
        guard let number = value as? NSNumber else { return nil }
        let double = number.doubleValue
        guard double.isFinite,
              abs(double) <= Double(Float.greatestFiniteMagnitude) else {
            return nil
        }
        return Float(double)
    }

    static func floatArray(_ value: Any?, count: Int) -> [Float]? {
        guard let raw = value else { return nil }
        guard let array = raw as? [Any], array.count == count else { return nil }
        var result: [Float] = []
        result.reserveCapacity(count)
        for item in array {
            guard let number = item as? NSNumber else { return nil }
            let double = number.doubleValue
            guard double.isFinite,
                  abs(double) <= Double(Float.greatestFiniteMagnitude) else {
                return nil
            }
            result.append(Float(double))
        }
        return result
    }

    static func color(_ value: Any?) -> SIMD4<Float>? {
        guard let values = floatArray(value, count: 4) else { return nil }
        return SIMD4<Float>(values[0], values[1], values[2], values[3])
    }

    static func bool(_ value: Any?) -> Bool? {
        (value as? NSNumber)?.boolValue
    }

    static func componentSize(_ componentType: Int) -> Int? {
        switch componentType {
        case 5121: return 1
        case 5123: return 2
        case 5125: return 4
        case 5126: return 4
        default: return nil
        }
    }

    static func componentCount(_ type: String) -> Int? {
        switch type {
        case "SCALAR": return 1
        case "VEC2": return 2
        case "VEC3": return 3
        case "VEC4": return 4
        default: return nil
        }
    }

    static func decodeDataURI(_ uri: String, maxBytes: Int) throws -> Data {
        guard uri.hasPrefix("data:") else {
            throw GLBLoadError.decodeFailed("buffer externo no soportado: \(uri.prefix(48))")
        }
        guard let comma = uri.firstIndex(of: ",") else {
            throw GLBLoadError.decodeFailed("data URI sin coma")
        }
        let header = uri[..<comma].lowercased()
        guard header.contains(";base64") else {
            throw GLBLoadError.decodeFailed("data URI no base64 no soportado")
        }

        let payload = String(uri[uri.index(after: comma)...])
        let maxBase64Length = ((maxBytes / 3) + 1) * 4
        guard payload.count <= maxBase64Length else {
            throw GLBLoadError.tooLarge(payload.count)
        }
        guard let data = Data(base64Encoded: payload, options: [.ignoreUnknownCharacters]) else {
            throw GLBLoadError.decodeFailed("base64 inválido")
        }
        guard data.count <= maxBytes else {
            throw GLBLoadError.tooLarge(data.count)
        }
        return data
    }

    static func subdata(_ data: Data, offset: Int, length: Int) -> Data? {
        guard offset >= 0, length >= 0,
              offset <= data.count, length <= data.count - offset else {
            return nil
        }
        let start = data.startIndex + offset
        return Data(data[start..<(start + length)])
    }
}

// MARK: - Helpers matemáticos

private enum GLBMath {

    static func matrix(fromColumnMajor values: [Float]) -> simd_float4x4 {
        guard values.count == 16 else { return matrix_identity_float4x4 }
        // glTF es column-major: cada grupo de 4 valores es una columna.
        return simd_float4x4(
            columns: (
                SIMD4<Float>(values[0], values[1], values[2], values[3]),
                SIMD4<Float>(values[4], values[5], values[6], values[7]),
                SIMD4<Float>(values[8], values[9], values[10], values[11]),
                SIMD4<Float>(values[12], values[13], values[14], values[15])
            )
        )
    }

    static func transform(_ matrix: simd_float4x4, _ point: SIMD3<Float>) -> SIMD3<Float> {
        let result = simd_mul(matrix, SIMD4<Float>(point.x, point.y, point.z, 1))
        return SIMD3<Float>(result.x, result.y, result.z)
    }

    static func clamp(_ value: Float, _ lower: Float, _ upper: Float) -> Float {
        min(max(value, lower), upper)
    }

    static func wrapMode(_ value: Int) -> SCNWrapMode {
        switch value {
        case 33071: return .clamp
        case 33648: return .mirror
        default: return .repeat
        }
    }

    /// Genera normales suaves por vértice a partir de las caras.
    static func normals(for positions: [SCNVector3], indices: [Int32]) -> [SCNVector3] {
        var accumulator = [SIMD3<Float>](repeating: .zero, count: positions.count)
        var index = 0
        while index + 2 < indices.count {
            let ia = Int(indices[index])
            let ib = Int(indices[index + 1])
            let ic = Int(indices[index + 2])
            if ia >= 0, ia < positions.count,
               ib >= 0, ib < positions.count,
               ic >= 0, ic < positions.count {
                let a = SIMD3<Float>(positions[ia].x, positions[ia].y, positions[ia].z)
                let b = SIMD3<Float>(positions[ib].x, positions[ib].y, positions[ib].z)
                let c = SIMD3<Float>(positions[ic].x, positions[ic].y, positions[ic].z)
                let normal = simd_cross(b - a, c - a)
                accumulator[ia] += normal
                accumulator[ib] += normal
                accumulator[ic] += normal
            }
            index += 3
        }

        return accumulator.map { vector in
            let length = simd_length(vector)
            guard length > 0.000001 else {
                return SCNVector3(0, 1, 0)
            }
            return SCNVector3(
                vector.x / length,
                vector.y / length,
                vector.z / length
            )
        }
    }
}

// MARK: - Lectura de bytes little-endian

private enum GLBByte {

    static func readUInt8(_ raw: UnsafeRawBufferPointer, at offset: Int) -> UInt8 {
        guard offset >= 0, offset < raw.count else { return 0 }
        return raw[offset]
    }

    static func readUInt16(_ raw: UnsafeRawBufferPointer, at offset: Int) -> UInt16 {
        guard raw.count >= 2, offset >= 0, offset <= raw.count - 2 else { return 0 }
        return UInt16(raw[offset]) | (UInt16(raw[offset + 1]) << 8)
    }

    static func readUInt32(_ raw: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
        guard raw.count >= 4, offset >= 0, offset <= raw.count - 4 else { return 0 }
        return UInt32(raw[offset])
            | (UInt32(raw[offset + 1]) << 8)
            | (UInt32(raw[offset + 2]) << 16)
            | (UInt32(raw[offset + 3]) << 24)
    }

    static func readUInt64(_ raw: UnsafeRawBufferPointer, at offset: Int) -> UInt64 {
        guard raw.count >= 8, offset >= 0, offset <= raw.count - 8 else { return 0 }
        var value: UInt64 = 0
        for index in 0..<8 {
            value |= UInt64(raw[offset + index]) << (8 * index)
        }
        return value
    }

    static func readUInt32(_ data: Data, at offset: Int) -> UInt32? {
        guard offset >= 0, data.count >= 4, offset <= data.count - 4 else { return nil }
        let start = data.startIndex + offset
        return UInt32(data[start])
            | (UInt32(data[start + 1]) << 8)
            | (UInt32(data[start + 2]) << 16)
            | (UInt32(data[start + 3]) << 24)
    }
}

// MARK: - Bounds de un SCNNode ya construido (para normalizeForPreview)

fileprivate extension GLBSceneLoader {

    /// Calcula bounds reales recorriendo los SCNGeometrySource de vértices y
    /// aplicando la jerarquía de transforms. No usa SCNBoundingVolume.
    static func computeVertexBounds(of node: SCNNode) -> (min: SIMD3<Float>, max: SIMD3<Float>)? {
        var minBound = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maxBound = SIMD3<Float>(repeating: -Float.greatestFiniteMagnitude)
        var found = false

        func visit(_ current: SCNNode, parent: simd_float4x4, depth: Int) {
            guard depth < 512 else { return }
            let world = simd_mul(parent, current.simdTransform)

            if let geometry = current.geometry {
                for source in geometry.sources where source.semantic == .vertex {
                    let count = source.vectorCount
                    guard count > 0, source.usesFloatComponents else { continue }
                    let bytesPerComponent = source.bytesPerComponent
                    guard bytesPerComponent == 4 || bytesPerComponent == 8 else { continue }
                    let components = source.componentsPerVector
                    guard components >= 3 else { continue }
                    let declaredStride = source.dataStride
                    let stride = declaredStride > 0 ? declaredStride : bytesPerComponent * components
                    let dataOffset = source.dataOffset
                    guard dataOffset >= 0 else { continue }

                    let data = source.data
                    guard count <= data.count / stride + 1 else { continue }

                    data.withUnsafeBytes { raw in
                        guard raw.count >= bytesPerComponent * 3 else { return }
                        for element in 0..<count {
                            let base = dataOffset + element * stride
                            guard base >= 0,
                                  base <= raw.count - bytesPerComponent * 3 else {
                                continue
                            }

                            var point = SIMD3<Float>(repeating: 0)
                            for component in 0..<3 {
                                let offset = base + component * bytesPerComponent
                                guard offset >= 0,
                                      offset <= raw.count - bytesPerComponent else {
                                    continue
                                }
                                if bytesPerComponent == 4 {
                                    point[component] = Float(
                                        bitPattern: GLBByte.readUInt32(raw, at: offset)
                                    )
                                } else {
                                    point[component] = Float(
                                        Double(bitPattern: GLBByte.readUInt64(raw, at: offset))
                                    )
                                }
                            }

                            guard point.x.isFinite, point.y.isFinite, point.z.isFinite else {
                                continue
                            }

                            let transformed = GLBMath.transform(world, point)
                            minBound.x = min(minBound.x, transformed.x)
                            minBound.y = min(minBound.y, transformed.y)
                            minBound.z = min(minBound.z, transformed.z)
                            maxBound.x = max(maxBound.x, transformed.x)
                            maxBound.y = max(maxBound.y, transformed.y)
                            maxBound.z = max(maxBound.z, transformed.z)
                            found = true
                        }
                    }
                }
            }

            for child in current.childNodes {
                visit(child, parent: world, depth: depth + 1)
            }
        }

        visit(node, parent: matrix_identity_float4x4, depth: 0)
        guard found else { return nil }
        return (minBound, maxBound)
    }
}
