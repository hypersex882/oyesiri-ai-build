import SceneKit
import SwiftUI
import UIKit

/// Preview 3D del personaje usando el mismo modelo OBJ/MTL que ya trae JARVIS.
struct SkinCharacterPreview: UIViewRepresentable {
    var autoRotate: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(autoRotate: autoRotate)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 30
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.rendersContinuously = true
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    final class Coordinator {
        let scene = SCNScene()

        init(autoRotate: Bool) {
            build(autoRotate: autoRotate)
        }

        private func build(autoRotate: Bool) {
            scene.background.contents = UIColor.clear

            let camera = SCNCamera()
            camera.fieldOfView = 30
            camera.zNear = 0.05
            camera.zFar = 50
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(0, 1.25, 4.05)
            cameraNode.look(at: SCNVector3(0, 1.04, 0))
            scene.rootNode.addChildNode(cameraNode)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(white: 0.60, alpha: 1)
            ambient.light?.intensity = 430
            scene.rootNode.addChildNode(ambient)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.color = UIColor(white: 1.0, alpha: 1)
            key.light?.intensity = 920
            key.eulerAngles = SCNVector3(-0.48, 0.45, 0)
            scene.rootNode.addChildNode(key)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(red: 1.0, green: 0.18, blue: 0.28, alpha: 1)
            rim.light?.intensity = 780
            rim.position = SCNVector3(-1.7, 1.8, -1.25)
            scene.rootNode.addChildNode(rim)

            let fill = SCNNode()
            fill.light = SCNLight()
            fill.light?.type = .omni
            fill.light?.color = UIColor(red: 0.55, green: 0.22, blue: 1.0, alpha: 0.65)
            fill.light?.intensity = 390
            fill.position = SCNVector3(1.6, 1.0, 1.1)
            scene.rootNode.addChildNode(fill)

            scene.rootNode.addChildNode(makeStage())

            let pivot = SCNNode()
            let character = loadCharacter() ?? makeFallbackCharacter()
            pivot.addChildNode(character)
            if autoRotate {
                let turn = SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 18)
                pivot.runAction(.repeatForever(turn))
            }
            scene.rootNode.addChildNode(pivot)
        }

        private func loadCharacter() -> SCNNode? {
            guard let holder = CharacterModelLoader.load() else { return nil }
            let (minBox, maxBox) = holder.boundingBox
            let height = CGFloat(maxBox.y - minBox.y)
            guard height > 0.001 else { return nil }
            let scale = 2.05 / height
            holder.scale = SCNVector3(Float(scale), Float(scale), Float(scale))
            holder.position = SCNVector3(
                -(minBox.x + maxBox.x) / 2 * Float(scale),
                -minBox.y * Float(scale),
                -(minBox.z + maxBox.z) / 2 * Float(scale)
            )
            holder.eulerAngles = SCNVector3(0, 0, 0)
            return holder
        }

        private func makeFallbackCharacter() -> SCNNode {
            let node = SCNNode()
            let body = SCNMaterial()
            body.diffuse.contents = UIColor(red: 0.70, green: 0.10, blue: 0.16, alpha: 1)
            body.emission.contents = UIColor(red: 0.40, green: 0.02, blue: 0.06, alpha: 1)
            body.emission.intensity = 0.45
            let torso = SCNCapsule(capRadius: 0.2, height: 0.74)
            torso.firstMaterial = body
            let torsoNode = SCNNode(geometry: torso)
            torsoNode.position = SCNVector3(0, 1.22, 0)
            node.addChildNode(torsoNode)
            let head = SCNSphere(radius: 0.16)
            head.firstMaterial = body
            let headNode = SCNNode(geometry: head)
            headNode.position = SCNVector3(0, 1.86, 0)
            node.addChildNode(headNode)
            return node
        }

        private func makeStage() -> SCNNode {
            let node = SCNNode()
            let disc = SCNCylinder(radius: 0.82, height: 0.018)
            let discMat = SCNMaterial()
            discMat.diffuse.contents = UIColor(red: 0.08, green: 0.025, blue: 0.04, alpha: 1)
            discMat.emission.contents = UIColor(red: 0.20, green: 0.015, blue: 0.035, alpha: 1)
            discMat.emission.intensity = 0.5
            disc.firstMaterial = discMat
            node.addChildNode(SCNNode(geometry: disc))

            let ring = SCNTorus(ringRadius: 0.74, pipeRadius: 0.005)
            let ringMat = SCNMaterial()
            ringMat.diffuse.contents = UIColor(red: 1.0, green: 0.22, blue: 0.30, alpha: 1)
            ringMat.emission.contents = UIColor(red: 1.0, green: 0.12, blue: 0.20, alpha: 1)
            ringMat.emission.intensity = 1.0
            ring.firstMaterial = ringMat
            let ringNode = SCNNode(geometry: ring)
            ringNode.position.y = 0.02
            node.addChildNode(ringNode)

            let halo = SCNTorus(ringRadius: 0.36, pipeRadius: 0.003)
            let haloMat = SCNMaterial()
            haloMat.diffuse.contents = UIColor(red: 1.0, green: 0.38, blue: 0.46, alpha: 0.75)
            haloMat.emission.contents = UIColor(red: 1.0, green: 0.18, blue: 0.26, alpha: 1)
            haloMat.emission.intensity = 0.8
            halo.firstMaterial = haloMat
            let haloNode = SCNNode(geometry: halo)
            haloNode.position.y = 0.03
            node.addChildNode(haloNode)
            return node
        }
    }
}
