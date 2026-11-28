import SceneKit
import SwiftUI
import UIKit

enum SkinModelKind: String, CaseIterable, Identifiable {
    case rouk
    case sakura

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rouk: return "ROUK"
        case .sakura: return "SAKURA"
        }
    }

    var subtitle: String {
        switch self {
        case .rouk: return "NO ATN"
        case .sakura: return "ATN"
        }
    }

    var resourceName: String {
        switch self {
        case .rouk: return "character"
        case .sakura: return "FREE FIRE GOLDEN SAKURA BUNDEL BY FFCN"
        }
    }

    var subdirectory: String {
        switch self {
        case .rouk: return "Character"
        case .sakura: return "Character/ATN"
        }
    }
}

/// Preview 3D frontal del personaje. No gira solo: el usuario lo gira con el dedo.
struct SkinCharacterPreview: UIViewRepresentable {
    var model: SkinModelKind = .rouk
    var resetToken: Int = 0
    var onModelLoaded: ((Bool) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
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

        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = true
        view.addGestureRecognizer(pan)

        context.coordinator.view = view
        let loaded = context.coordinator.didLoadModel
        DispatchQueue.main.async { onModelLoaded?(loaded) }
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.applyResetIfNeeded(resetToken)
    }

    final class Coordinator: NSObject {
        let scene = SCNScene()
        private(set) var didLoadModel = false
        private let pivot = SCNNode()
        private var yaw: Float = 0
        private var pitch: Float = 0
        private var lastResetToken = 0
        weak var view: SCNView?

        init(model: SkinModelKind) {
            super.init()
            build(model: model)
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view else { return }
            let translation = gesture.translation(in: view)
            yaw += Float(translation.x) * 0.0075
            pitch = min(max(pitch + Float(translation.y) * 0.0055, -0.55), 0.55)
            pivot.eulerAngles = SCNVector3(pitch, yaw, 0)
            gesture.setTranslation(.zero, in: view)
        }

        func applyResetIfNeeded(_ token: Int) {
            guard token != lastResetToken else { return }
            lastResetToken = token
            yaw = 0
            pitch = 0
            pivot.eulerAngles = SCNVector3(0, 0, 0)
        }

        private func build(model: SkinModelKind) {
            scene.background.contents = UIColor.clear

            let camera = SCNCamera()
            camera.fieldOfView = 30
            camera.zNear = 0.05
            camera.zFar = 50
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(0, 1.24, 4.00)
            cameraNode.look(at: SCNVector3(0, 1.04, 0))
            scene.rootNode.addChildNode(cameraNode)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(white: 0.72, alpha: 1)
            ambient.light?.intensity = 540
            scene.rootNode.addChildNode(ambient)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.color = UIColor(white: 1.0, alpha: 1)
            key.light?.intensity = 860
            key.eulerAngles = SCNVector3(-0.42, 0.42, 0)
            scene.rootNode.addChildNode(key)

            let fill = SCNNode()
            fill.light = SCNLight()
            fill.light?.type = .omni
            fill.light?.color = UIColor(red: 0.58, green: 0.34, blue: 1.0, alpha: 0.55)
            fill.light?.intensity = 430
            fill.position = SCNVector3(1.7, 1.1, 1.3)
            scene.rootNode.addChildNode(fill)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(red: 1.0, green: 0.24, blue: 0.34, alpha: 0.75)
            rim.light?.intensity = 580
            rim.position = SCNVector3(-1.7, 1.7, -1.25)
            scene.rootNode.addChildNode(rim)

            scene.rootNode.addChildNode(makeStage())

            if let character = CharacterModelLoader.load(
                resourceName: model.resourceName,
                subdirectory: model.subdirectory
            ) {
                didLoadModel = true
                let (minBox, maxBox) = character.boundingBox
                let height = CGFloat(maxBox.y - minBox.y)
                if height > 0.001 {
                    let scale = 2.03 / height
                    character.scale = SCNVector3(Float(scale), Float(scale), Float(scale))
                    character.position = SCNVector3(
                        -(minBox.x + maxBox.x) / 2 * Float(scale),
                        -minBox.y * Float(scale),
                        -(minBox.z + maxBox.z) / 2 * Float(scale)
                    )
                }
                character.eulerAngles = SCNVector3(0, 0, 0)
                pivot.addChildNode(character)
            } else {
                pivot.addChildNode(makeFallbackCharacter())
            }

            scene.rootNode.addChildNode(pivot)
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
            let disc = SCNCylinder(radius: 0.82, height: 0.012)
            let discMat = SCNMaterial()
            discMat.diffuse.contents = UIColor(red: 0.055, green: 0.035, blue: 0.065, alpha: 1)
            discMat.emission.contents = UIColor(red: 0.11, green: 0.035, blue: 0.06, alpha: 1)
            discMat.emission.intensity = 0.45
            disc.firstMaterial = discMat
            node.addChildNode(SCNNode(geometry: disc))

            let ring = SCNTorus(ringRadius: 0.74, pipeRadius: 0.004)
            let ringMat = SCNMaterial()
            ringMat.diffuse.contents = UIColor(red: 1.0, green: 0.22, blue: 0.30, alpha: 0.9)
            ringMat.emission.contents = UIColor(red: 1.0, green: 0.12, blue: 0.20, alpha: 1)
            ringMat.emission.intensity = 0.8
            ring.firstMaterial = ringMat
            let ringNode = SCNNode(geometry: ring)
            ringNode.position.y = 0.02
            node.addChildNode(ringNode)
            return node
        }
    }
}
