import SceneKit
import SwiftUI
import UIKit

/// Preview 3D del avatar con un maniquí construido por código (sin assets de
/// terceros) y una mira que apunta a la zona AIM seleccionada.
struct AimPreview3DView: UIViewRepresentable {
    var aim: AimType

    func makeCoordinator() -> Coordinator {
        Coordinator()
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
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.setAim(aim)
    }

    // MARK: - Escena

    final class Coordinator {
        let scene = SCNScene()
        private let crosshair = SCNNode()
        private let dragActionKey = "drag"

        init() {
            buildScene()
        }

        private func buildScene() {
            scene.background.contents = UIColor.clear

            let camera = SCNCamera()
            camera.fieldOfView = 34
            camera.zNear = 0.05
            camera.zFar = 40
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(0, 1.28, 3.35)
            cameraNode.look(at: SCNVector3(0, 1.15, 0))
            scene.rootNode.addChildNode(cameraNode)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(white: 0.55, alpha: 1)
            ambient.light?.intensity = 320
            scene.rootNode.addChildNode(ambient)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .omni
            key.light?.color = UIColor(red: 1.0, green: 0.35, blue: 0.40, alpha: 1)
            key.light?.intensity = 900
            key.position = SCNVector3(1.6, 2.6, 2.4)
            scene.rootNode.addChildNode(key)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(red: 0.9, green: 0.15, blue: 0.25, alpha: 1)
            rim.light?.intensity = 620
            rim.position = SCNVector3(-2.0, 1.4, -1.6)
            scene.rootNode.addChildNode(rim)

            let stage = SCNNode()
            stage.addChildNode(makePlatform())
            stage.addChildNode(makeMannequin())
            stage.addChildNode(makeRings())
            stage.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 26)))
            scene.rootNode.addChildNode(stage)

            scene.rootNode.addChildNode(makeCrosshair())
            setAim(.cabeza)
        }

        // MARK: Piezas

        private func bodyMaterial() -> SCNMaterial {
            let material = SCNMaterial()
            material.lightingModel = .blinn
            material.diffuse.contents = UIColor(red: 0.24, green: 0.06, blue: 0.09, alpha: 1)
            material.emission.contents = UIColor(red: 0.70, green: 0.05, blue: 0.10, alpha: 1)
            material.emission.intensity = 0.28
            material.specular.contents = UIColor(red: 0.9, green: 0.4, blue: 0.45, alpha: 1)
            material.shininess = 0.4
            return material
        }

        private func accentMaterial(_ color: UIColor, intensity: CGFloat) -> SCNMaterial {
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = color
            material.emission.contents = color
            material.emission.intensity = intensity
            return material
        }

        private func add(
            _ geometry: SCNGeometry,
            to parent: SCNNode,
            position: SCNVector3,
            euler: SCNVector3 = SCNVector3Zero,
            material: SCNMaterial? = nil
        ) {
            let node = SCNNode(geometry: geometry)
            node.position = position
            node.eulerAngles = euler
            if let material = material {
                geometry.materials = [material]
            }
            parent.addChildNode(node)
        }

        private func makePlatform() -> SCNNode {
            let node = SCNNode()
            let disc = SCNCylinder(radius: 0.72, height: 0.02)
            disc.firstMaterial = accentMaterial(UIColor(red: 0.28, green: 0.03, blue: 0.06, alpha: 1), intensity: 0.6)
            add(disc, to: node, position: SCNVector3(0, 0, 0))

            let ring = SCNTorus(ringRadius: 0.62, pipeRadius: 0.006)
            ring.firstMaterial = accentMaterial(UIColor(red: 1.0, green: 0.25, blue: 0.32, alpha: 1), intensity: 0.9)
            add(ring, to: node, position: SCNVector3(0, 0.015, 0))

            let inner = SCNTorus(ringRadius: 0.34, pipeRadius: 0.004)
            inner.firstMaterial = accentMaterial(UIColor(red: 1.0, green: 0.35, blue: 0.42, alpha: 0.7), intensity: 0.6)
            add(inner, to: node, position: SCNVector3(0, 0.018, 0))
            return node
        }

        private func makeMannequin() -> SCNNode {
            let node = SCNNode()
            let body = bodyMaterial()

            let head = SCNSphere(radius: 0.145)
            add(head, to: node, position: SCNVector3(0, 1.73, 0), material: body)

            let neck = SCNCylinder(radius: 0.052, height: 0.14)
            add(neck, to: node, position: SCNVector3(0, 1.56, 0), material: body)

            let torso = SCNCapsule(capRadius: 0.205, height: 0.64)
            add(torso, to: node, position: SCNVector3(0, 1.22, 0), material: body)

            let hips = SCNCapsule(capRadius: 0.16, height: 0.30)
            add(hips, to: node, position: SCNVector3(0, 0.87, 0), material: body)

            let leftArm = SCNCapsule(capRadius: 0.06, height: 0.54)
            add(
                leftArm,
                to: node,
                position: SCNVector3(-0.29, 1.20, 0),
                euler: SCNVector3(0, 0, 0.16),
                material: body
            )

            let rightArm = SCNCapsule(capRadius: 0.06, height: 0.54)
            add(
                rightArm,
                to: node,
                position: SCNVector3(0.29, 1.20, 0),
                euler: SCNVector3(0, 0, -0.16),
                material: body
            )

            let leftLeg = SCNCapsule(capRadius: 0.075, height: 0.60)
            add(leftLeg, to: node, position: SCNVector3(-0.105, 0.40, 0), material: body)

            let rightLeg = SCNCapsule(capRadius: 0.075, height: 0.60)
            add(rightLeg, to: node, position: SCNVector3(0.105, 0.40, 0), material: body)

            let leftBoot = SCNBox(width: 0.15, height: 0.10, length: 0.24, chamferRadius: 0.03)
            add(leftBoot, to: node, position: SCNVector3(-0.105, 0.05, 0.03), material: body)

            let rightBoot = SCNBox(width: 0.15, height: 0.10, length: 0.24, chamferRadius: 0.03)
            add(rightBoot, to: node, position: SCNVector3(0.105, 0.05, 0.03), material: body)

            // Cabeza real (referencia del Estudio): aro punteado vertical.
            let realHead = SCNTorus(ringRadius: 0.155, pipeRadius: 0.003)
            realHead.firstMaterial = accentMaterial(UIColor(red: 0.45, green: 0.75, blue: 1.0, alpha: 0.55), intensity: 0.7)
            add(
                realHead,
                to: node,
                position: SCNVector3(0, 1.73, 0),
                euler: SCNVector3(Float.pi / 2, 0, 0),
                material: nil
            )

            return node
        }

        private func makeRings() -> SCNNode {
            let node = SCNNode()
            for (index, y) in [1.02, 1.34].enumerated() {
                let ring = SCNTorus(ringRadius: index == 0 ? 0.40 : 0.32, pipeRadius: 0.004)
                ring.firstMaterial = accentMaterial(
                    UIColor(red: 1.0, green: 0.30, blue: 0.38, alpha: index == 0 ? 0.32 : 0.22),
                    intensity: 0.6
                )
                add(ring, to: node, position: SCNVector3(0, y, 0))
            }
            return node
        }

        private func makeCrosshair() -> SCNNode {
            let container = crosshair
            let accent = UIColor(red: 1.0, green: 0.28, blue: 0.34, alpha: 1)

            let ring = SCNTorus(ringRadius: 0.10, pipeRadius: 0.007)
            ring.firstMaterial = accentMaterial(accent, intensity: 1.2)
            let ringNode = SCNNode(geometry: ring)
            ringNode.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
            container.addChildNode(ringNode)

            let dot = SCNSphere(radius: 0.016)
            dot.firstMaterial = accentMaterial(UIColor.white, intensity: 1.6)
            container.addChildNode(SCNNode(geometry: dot))

            let tickSize = CGSize(width: 0.055, height: 0.008)
            for (dx, dy, rotation) in [
                (0.145, 0.0, 0.0),
                (-0.145, 0.0, 0.0),
                (0.0, 0.145, Double.pi / 2),
                (0.0, -0.145, Double.pi / 2)
            ] {
                let tick = SCNBox(
                    width: tickSize.width,
                    height: tickSize.height,
                    length: 0.008,
                    chamferRadius: 0.003
                )
                tick.firstMaterial = accentMaterial(accent, intensity: 1.0)
                let tickNode = SCNNode(geometry: tick)
                tickNode.position = SCNVector3(Float(dx), Float(dy), 0)
                tickNode.eulerAngles = SCNVector3(0, 0, Float(rotation))
                container.addChildNode(tickNode)
            }

            let billboard = SCNBillboardConstraint()
            billboard.freeAxes = .all
            container.constraints = [billboard]

            let pulse = SCNAction.sequence([
                .scale(to: 1.18, duration: 0.75),
                .scale(to: 1.0, duration: 0.75)
            ])
            container.runAction(.repeatForever(pulse))

            return container
        }

        // MARK: API

        func setAim(_ aim: AimType) {
            crosshair.removeAction(forKey: dragActionKey)
            crosshair.position = position(for: aim)
            if aim == .drag {
                let left = SCNAction.move(to: SCNVector3(-0.30, 1.97, 0), duration: 0.95)
                let right = SCNAction.move(to: SCNVector3(0.30, 1.97, 0), duration: 0.95)
                crosshair.runAction(
                    .repeatForever(.sequence([left, right])),
                    forKey: dragActionKey
                )
            }
        }

        private func position(for aim: AimType) -> SCNVector3 {
            switch aim {
            case .cabeza:
                return SCNVector3(0, 1.97, 0)
            case .cuello:
                return SCNVector3(0, 1.56, 0)
            case .pecho:
                return SCNVector3(0, 1.36, 0)
            case .drag:
                return SCNVector3(0, 1.97, 0)
            case .balasMagicas:
                return SCNVector3(0.44, 1.42, 0.34)
            }
        }
    }
}
