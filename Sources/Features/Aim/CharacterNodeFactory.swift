import SceneKit
import UIKit

/// Normalización común del personaje del preview AIM.
///
/// Regla (idéntica a la que ya usaba el OBJ): altura objetivo **2,05**, pies en
/// `y = 0`, centrado en X/Z, sin rotación extra. El GLB además conserva la
/// matriz raíz que trae del glTF (Z-up → Y-up), por eso la normalización se
/// aplica **sobre un contenedor** y nunca mutando el nodo raíz parseado.
///
/// **Rendimiento (A-FF2):** para el GLB se usa la sobrecarga que recibe el
/// `GLBSceneLoader.LoadedModel`: sus `minBounds/maxBounds` ya vienen calculados
/// del parseo en background, así que aquí solo se aplica escala/posición al
/// contenedor (O(1)). No se clona el nodo ni se recorren vértices en el hilo
/// principal. La ruta `boundingBox(of:)` queda solo para la malla OBJ del
/// bundle, que es pequeña y ya venía funcionando así.
enum CharacterNodeFactory {

    /// Altura de referencia del personaje en la escena.
    static let targetHeight: CGFloat = 2.05

    /// Origen del nodo que se va a instalar (el GLB tiene su propia sobrecarga).
    enum Kind {
        /// Malla OBJ/MTL del bundle (misma fórmula que el código original).
        case mesh
        /// Personaje procedural de emergencia: ya está construido a escala de
        /// escena (pies en 0,86 y cabeza en 2,02), así que **no** se normaliza.
        /// Normalizarlo lo agrandaría ×1,7 y cambiaría el aspecto actual.
        case procedural
    }

    /// Contenedor listo para colgar de `characterPivot` a partir de un GLB ya
    /// parseado. La escala/posición salen de `LoadedModel.minBounds/maxBounds`
    /// y se aplican en O(1) (sin clonar ni recorrer vértices).
    static func normalizedContainer(
        for model: GLBSceneLoader.LoadedModel,
        normalization: GLBSceneLoader.PreviewNormalization? = nil,
        frontYaw: Float = 0
    ) -> SCNNode {
        // Si el parseo en background ya calculó la normalización, en main solo
        // se asigna al contenedor; si no, se calcula desde los bounds (O(1)).
        let wrapper = GLBSceneLoader.normalizeForPreview(
            model,
            normalization: normalization
        )
        if frontYaw != 0 {
            wrapper.eulerAngles = SCNVector3(0, frontYaw, 0)
        }
        return wrapper
    }

    /// Devuelve un contenedor listo para colgar de `characterPivot`.
    static func normalizedContainer(
        for node: SCNNode,
        kind: Kind,
        frontYaw: Float = 0
    ) -> SCNNode {
        switch kind {
        case .procedural:
            let container = SCNNode()
            container.addChildNode(node)
            if frontYaw != 0 {
                container.eulerAngles = SCNVector3(0, frontYaw, 0)
            }
            return container
        case .mesh:
            return normalizedContainer(
                for: node,
                targetHeight: targetHeight,
                frontYaw: frontYaw
            )
        }
    }

    /// Contenedor con escala/traslación calculadas sobre la jerarquía completa.
    /// Misma fórmula que usaba el OBJ original:
    /// `scale = 2.05 / altura`, `y = -minY * scale`, X/Z centrados.
    static func normalizedContainer(
        for node: SCNNode,
        targetHeight: CGFloat = 2.05,
        frontYaw: Float = 0
    ) -> SCNNode {
        let container = SCNNode()
        container.addChildNode(node)
        guard let box = boundingBox(of: container) else { return container }

        let height = CGFloat(box.max.y - box.min.y)
        guard height > 0.0001 else { return container }

        let scale = Float(targetHeight) / Float(height)
        guard scale.isFinite, scale > 0 else { return container }

        container.scale = SCNVector3(scale, scale, scale)
        container.position = SCNVector3(
            -(box.min.x + box.max.x) / 2 * scale,
            -box.min.y * scale,
            -(box.min.z + box.max.z) / 2 * scale
        )
        container.eulerAngles = SCNVector3(0, frontYaw, 0)
        return container
    }

    /// Bounding box de toda la jerarquía (no solo la geometría del nodo raíz):
    /// recorre los hijos y transforma las 8 esquinas de cada geometría.
    ///
    /// Solo se usa para la malla OBJ del bundle. No llamar con un GLB grande en
    /// main: para eso está `GLBSceneLoader.normalizeForPreview(_ model:)`.
    static func boundingBox(of node: SCNNode) -> (min: SCNVector3, max: SCNVector3)? {
        var minVector = SCNVector3(
            Float.greatestFiniteMagnitude,
            Float.greatestFiniteMagnitude,
            Float.greatestFiniteMagnitude
        )
        var maxVector = SCNVector3(
            -Float.greatestFiniteMagnitude,
            -Float.greatestFiniteMagnitude,
            -Float.greatestFiniteMagnitude
        )
        var found = false

        func walk(_ current: SCNNode, depth: Int) {
            guard depth < 256 else { return }
            if let geometry = current.geometry {
                let (localMin, localMax) = geometry.boundingBox
                for x in [localMin.x, localMax.x] {
                    for y in [localMin.y, localMax.y] {
                        for z in [localMin.z, localMax.z] {
                            let point = current.convertPosition(
                                SCNVector3(x, y, z),
                                to: node
                            )
                            guard point.x.isFinite, point.y.isFinite, point.z.isFinite else { continue }
                            minVector = SCNVector3(
                                Swift.min(minVector.x, point.x),
                                Swift.min(minVector.y, point.y),
                                Swift.min(minVector.z, point.z)
                            )
                            maxVector = SCNVector3(
                                Swift.max(maxVector.x, point.x),
                                Swift.max(maxVector.y, point.y),
                                Swift.max(maxVector.z, point.z)
                            )
                            found = true
                        }
                    }
                }
            }
            for child in current.childNodes {
                walk(child, depth: depth + 1)
            }
        }

        walk(node, depth: 0)
        return found ? (minVector, maxVector) : nil
    }
}
