import SceneKit
import SwiftUI
import UIKit

/// Preview 3D del menú: carga el personaje real de la app (OBJ+MTL+texturas),
/// de frente, levitando, con partículas y una mira que apunta a la zona AIM.
struct AimPreview3DView: UIViewRepresentable {
    var aim: AimType
    var tracker: AimZoneTracker?

    func makeCoordinator() -> Coordinator {
        Coordinator(tracker: tracker)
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
        view.delegate = context.coordinator
        context.coordinator.view = view
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.setAim(aim)
    }

    // MARK: - Escena

    final class Coordinator: NSObject {
        let scene = SCNScene()
        private let characterPivot = SCNNode()
        private let crosshair = SCNNode()
        private let crosshairContent = SCNNode()
        private let shotFlash = SCNNode()
        private let shotRingA = SCNNode()
        private let shotRingB = SCNNode()
        private let dragKey = "drag"
        private var loadedRealModel = false
        private var hasFired = false
        private var currentAim: AimType?
        private var zoneAnchors: [AimType: SCNNode] = [:]
        private var lastProjection: TimeInterval = 0
        weak var view: SCNView?
        private let tracker: AimZoneTracker?

        init(tracker: AimZoneTracker?) {
            self.tracker = tracker
            super.init()
            build()
        }

        private func build() {
            scene.background.contents = UIColor.clear

            let camera = SCNCamera()
            camera.fieldOfView = 32
            camera.zNear = 0.05
            camera.zFar = 60
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(0, 1.22, 4.1)
            cameraNode.look(at: SCNVector3(0, 1.02, 0))
            scene.rootNode.addChildNode(cameraNode)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(white: 0.62, alpha: 1)
            ambient.light?.intensity = 420
            scene.rootNode.addChildNode(ambient)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.color = UIColor(white: 1.0, alpha: 1)
            key.light?.intensity = 780
            key.eulerAngles = SCNVector3(-0.55, 0.5, 0)
            scene.rootNode.addChildNode(key)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(red: 1.0, green: 0.28, blue: 0.34, alpha: 1)
            rim.light?.intensity = 720
            rim.position = SCNVector3(-1.8, 1.6, -1.4)
            scene.rootNode.addChildNode(rim)

            scene.rootNode.addChildNode(makeStage())

            let character = loadCharacter() ?? makeFallbackCharacter()
            characterPivot.addChildNode(character)
            characterPivot.addChildNode(makeCrosshair())
            characterPivot.runAction(levitateAction())
            scene.rootNode.addChildNode(characterPivot)

            // Anclas invisibles de cada zona: se proyectan a la pantalla para que
            // las lineas de los checks sigan al personaje mientras levita.
            for zone in AimType.allCases {
                let anchor = SCNNode()
                anchor.position = position(for: zone)
                characterPivot.addChildNode(anchor)
                zoneAnchors[zone] = anchor
            }

            scene.rootNode.addChildNode(makeParticles())
            setAim(.cabeza)
        }

        // MARK: Personaje real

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
            loadedRealModel = true
            return holder
        }

        private func makeFallbackCharacter() -> SCNNode {
            let node = SCNNode()
            let body = SCNMaterial()
            body.diffuse.contents = UIColor(red: 0.65, green: 0.12, blue: 0.16, alpha: 1)
            body.emission.contents = UIColor(red: 0.45, green: 0.04, blue: 0.07, alpha: 1)
            body.emission.intensity = 0.4

            let torso = SCNCapsule(capRadius: 0.20, height: 0.72)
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

        // MARK: Escenario y efectos

        private func makeStage() -> SCNNode {
            let node = SCNNode()
            let disc = SCNCylinder(radius: 0.85, height: 0.02)
            disc.firstMaterial = accentMaterial(UIColor(red: 0.26, green: 0.03, blue: 0.06, alpha: 1), intensity: 0.5)
            let discNode = SCNNode(geometry: disc)
            node.addChildNode(discNode)

            let ring = SCNTorus(ringRadius: 0.74, pipeRadius: 0.005)
            ring.firstMaterial = accentMaterial(UIColor(red: 1.0, green: 0.26, blue: 0.33, alpha: 1), intensity: 1.0)
            let ringNode = SCNNode(geometry: ring)
            ringNode.position = SCNVector3(0, 0.015, 0)
            node.addChildNode(ringNode)

            let halo = SCNTorus(ringRadius: 0.38, pipeRadius: 0.003)
            halo.firstMaterial = accentMaterial(UIColor(red: 1.0, green: 0.35, blue: 0.42, alpha: 0.7), intensity: 0.8)
            let haloNode = SCNNode(geometry: halo)
            haloNode.position = SCNVector3(0, 0.02, 0)
            node.addChildNode(haloNode)
            return node
        }

        private func makeParticles() -> SCNNode {
            let node = SCNNode()

            let sparks = SCNParticleSystem()
            sparks.birthRate = 45
            sparks.particleLifeSpan = 1.8
            sparks.particleLifeSpanVariation = 1.0
            sparks.particleSize = 0.014
            sparks.particleSizeVariation = 0.010
            sparks.particleColor = UIColor(red: 1.0, green: 0.45, blue: 0.50, alpha: 0.85)
            sparks.particleColorVariation = SCNVector4(0.12, 0.05, 0.08, 0.35)
            sparks.particleVelocity = 0.28
            sparks.particleVelocityVariation = 0.18
            sparks.spreadingAngle = 38
            sparks.emittingDirection = SCNVector3(0, 1, 0)
            sparks.emitterShape = SCNBox(width: 1.0, height: 1.7, length: 0.7, chamferRadius: 0)
            sparks.birthLocation = .volume
            sparks.blendMode = .additive
            sparks.isAffectedByGravity = false
            sparks.particleImage = softParticleImage()
            node.addParticleSystem(sparks)

            let glow = SCNParticleSystem()
            glow.birthRate = 14
            glow.particleLifeSpan = 2.8
            glow.particleLifeSpanVariation = 1.2
            glow.particleSize = 0.032
            glow.particleSizeVariation = 0.020
            glow.particleColor = UIColor(red: 1.0, green: 0.10, blue: 0.18, alpha: 0.30)
            glow.particleColorVariation = SCNVector4(0.08, 0.03, 0.05, 0.18)
            glow.particleVelocity = 0.10
            glow.particleVelocityVariation = 0.06
            glow.spreadingAngle = 90
            glow.emittingDirection = SCNVector3(0, 1, 0)
            glow.emitterShape = SCNCylinder(radius: 0.8, height: 0.1)
            glow.birthLocation = .surface
            glow.blendMode = .additive
            glow.isAffectedByGravity = false
            glow.particleImage = softParticleImage()
            let glowNode = SCNNode()
            glowNode.position = SCNVector3(0, 0.05, 0)
            glowNode.addParticleSystem(glow)
            scene.rootNode.addChildNode(glowNode)

            node.position = SCNVector3(0, 1.0, 0)
            return node
        }

        private func softParticleImage() -> UIImage {
            let size = CGSize(width: 64, height: 64)
            let renderer = UIGraphicsImageRenderer(size: size)
            return renderer.image { context in
                let colors = [
                    UIColor.white.withAlphaComponent(0).cgColor,
                    UIColor.white.withAlphaComponent(0.9).cgColor,
                    UIColor.white.withAlphaComponent(0).cgColor
                ]
                guard let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: colors as CFArray,
                    locations: [0.0, 0.4, 1.0]
                ) else { return }
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                context.cgContext.drawRadialGradient(
                    gradient,
                    startCenter: center,
                    startRadius: 0,
                    endCenter: center,
                    endRadius: size.width / 2,
                    options: []
                )
            }
        }

        private func levitateAction() -> SCNAction {
            let up = SCNAction.moveBy(x: 0, y: 0.075, z: 0, duration: 2.0)
            up.timingMode = .easeInEaseOut
            let down = SCNAction.moveBy(x: 0, y: -0.075, z: 0, duration: 2.0)
            down.timingMode = .easeInEaseOut
            return .repeatForever(.sequence([up, down]))
        }

        private func accentMaterial(_ color: UIColor, intensity: CGFloat) -> SCNMaterial {
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = color
            material.emission.contents = color
            material.emission.intensity = intensity
            return material
        }

        // MARK: Mira

        private func makeCrosshair() -> SCNNode {
            let container = crosshair
            let content = crosshairContent
            let accent = UIColor(red: 1.0, green: 0.28, blue: 0.34, alpha: 1)

            let ring = SCNTorus(ringRadius: 0.060, pipeRadius: 0.0042)
            ring.firstMaterial = accentMaterial(accent, intensity: 1.4)
            let ringNode = SCNNode(geometry: ring)
            ringNode.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
            content.addChildNode(ringNode)

            let dot = SCNSphere(radius: 0.009)
            dot.firstMaterial = accentMaterial(UIColor.white, intensity: 1.8)
            content.addChildNode(SCNNode(geometry: dot))

            for (dx, dy, rotation) in [
                (0.088, 0.0, 0.0),
                (-0.088, 0.0, 0.0),
                (0.0, 0.088, Double.pi / 2),
                (0.0, -0.088, Double.pi / 2)
            ] {
                let tick = SCNBox(width: 0.036, height: 0.0055, length: 0.0055, chamferRadius: 0.002)
                tick.firstMaterial = accentMaterial(accent, intensity: 1.1)
                let tickNode = SCNNode(geometry: tick)
                tickNode.position = SCNVector3(Float(dx), Float(dy), 0)
                tickNode.eulerAngles = SCNVector3(0, 0, Float(rotation))
                content.addChildNode(tickNode)
            }

            let billboard = SCNBillboardConstraint()
            billboard.freeAxes = .all
            container.constraints = [billboard]

            let pulse = SCNAction.sequence([
                .scale(to: 1.08, duration: 1.2),
                .scale(to: 1.0, duration: 1.2)
            ])
            content.runAction(.repeatForever(pulse))
            container.addChildNode(content)

            let flashGeometry = SCNSphere(radius: 0.020)
            flashGeometry.firstMaterial = accentMaterial(UIColor.white, intensity: 5.0)
            shotFlash.geometry = flashGeometry
            shotFlash.opacity = 0
            container.addChildNode(shotFlash)

            for ringShot in [shotRingA, shotRingB] {
                let shotRingGeometry = SCNTorus(ringRadius: 0.062, pipeRadius: 0.0034)
                shotRingGeometry.firstMaterial = accentMaterial(UIColor.white, intensity: 3.0)
                ringShot.geometry = shotRingGeometry
                ringShot.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
                ringShot.opacity = 0
                container.addChildNode(ringShot)
            }

            return container
        }

        // MARK: API

        func setAim(_ aim: AimType) {
            // Solo reaccionar cuando cambia la zona: el tracker actualiza la vista
            // muchas veces por segundo y no debe reiniciar la animacion de disparo.
            guard currentAim != aim else { return }
            currentAim = aim

            if aim == .none {
                crosshair.isHidden = true
                crosshair.removeAllActions()
                return
            }
            crosshair.isHidden = false
            crosshair.removeAction(forKey: dragKey)
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.16
            crosshair.position = position(for: aim)
            SCNTransaction.commit()

            if aim == .drag {
                let left = SCNAction.move(to: SCNVector3(-0.26, 1.86, 0.26), duration: 0.9)
                let right = SCNAction.move(to: SCNVector3(0.26, 1.86, 0.26), duration: 0.9)
                crosshair.runAction(.repeatForever(.sequence([left, right])), forKey: dragKey)
            }

            if hasFired {
                fire()
            } else {
                hasFired = true
            }
        }

        /// Animacion de disparos: retroceso de la mira, fogonazo y anillos de impacto.
        private func fire() {
            crosshairContent.removeAction(forKey: "recoil")
            let recoil = SCNAction.sequence([
                .scale(to: 1.45, duration: 0.045),
                .scale(to: 0.82, duration: 0.055),
                .scale(to: 1.12, duration: 0.045),
                .scale(to: 1.0, duration: 0.10)
            ])
            crosshairContent.runAction(
                .sequence([recoil, .wait(duration: 0.08), recoil]),
                forKey: "recoil"
            )

            shotFlash.removeAllActions()
            shotFlash.opacity = 0
            shotFlash.scale = SCNVector3(0.4, 0.4, 0.4)
            shotFlash.runAction(.sequence([
                .group([.fadeIn(duration: 0.02), .scale(to: 1.5, duration: 0.05)]),
                .group([.fadeOut(duration: 0.18), .scale(to: 2.3, duration: 0.18)])
            ]))

            for (index, ringShot) in [shotRingA, shotRingB].enumerated() {
                ringShot.removeAllActions()
                ringShot.opacity = 0
                ringShot.scale = SCNVector3(1, 1, 1)
                let start = SCNAction.group([
                    .fadeOpacity(to: 0.95, duration: 0.03),
                    .scale(to: 0.75, duration: 0.03)
                ])
                let end = SCNAction.group([
                    .fadeOut(duration: 0.28),
                    .scale(to: 2.7, duration: 0.28)
                ])
                ringShot.runAction(.sequence([
                    start,
                    .wait(duration: Double(index) * 0.05),
                    end
                ]))
            }
        }

        private func position(for aim: AimType) -> SCNVector3 {
            switch aim {
            case .none:
                return SCNVector3(0, 1.2, 0.2)
            case .cabeza:
                return SCNVector3(0, 1.86, 0.24)
            case .cuello:
                return SCNVector3(0, 1.66, 0.28)
            case .pecho:
                return SCNVector3(0, 1.46, 0.30)
            case .drag:
                return SCNVector3(0, 1.86, 0.26)
            case .balasMagicas:
                return SCNVector3(0.48, 1.46, 0.60)
            }
        }
    }
}

extension AimPreview3DView.Coordinator: SCNSceneRendererDelegate {
    func renderer(_ renderer: any SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard let tracker = tracker, let view = view else { return }
        guard time - lastProjection > 0.05 else { return }
        lastProjection = time

        var points: [AimType: CGPoint] = [:]
        for (zone, anchor) in zoneAnchors {
            let world: SCNVector3
            if zone == .drag {
                world = crosshair.presentation.worldPosition
            } else {
                world = anchor.presentation.worldPosition
            }
            let projected = view.projectPoint(world)
            guard projected.z >= 0, projected.z <= 1 else { continue }
            points[zone] = CGPoint(x: CGFloat(projected.x), y: CGFloat(projected.y))
        }

        let snapshot = points
        DispatchQueue.main.async {
            tracker.positions = snapshot
        }
    }
}
