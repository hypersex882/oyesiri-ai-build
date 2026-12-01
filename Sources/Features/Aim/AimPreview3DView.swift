import SceneKit
import SwiftUI
import UIKit

/// Paleta enterprise del preview AIM.
enum AimEnterprisePalette {
    static let emerald = UIColor(red: 0.20, green: 0.86, blue: 0.64, alpha: 1)
    static let emeraldHi = UIColor(red: 0.48, green: 1.0, blue: 0.80, alpha: 1)
    static let teal = UIColor(red: 0.16, green: 0.64, blue: 0.73, alpha: 1)
    static let mint = UIColor(red: 0.70, green: 1.0, blue: 0.88, alpha: 1)
    static let deep = UIColor(red: 0.025, green: 0.075, blue: 0.065, alpha: 1)
}

/// Preview 3D del menú: carga el personaje real de la app (OBJ+MTL+texturas),
/// de frente, con escaneo/datos discretos y una mira industrial que apunta a la
/// zona AIM. Lenguaje visual enterprise: verde esmeralda, teal y sin chispas.
struct AimPreview3DView: UIViewRepresentable {
    var aim: AimType
    var tracker: AimZoneTracker?
    /// GLB del outfit ya verificado y cacheado. `nil` = personaje actual
    /// (OBJ del bundle o procedural de emergencia).
    var characterURL: URL?
    /// Cambia cuando `characterURL` cambia de verdad (lo emite `OutfitViewModel`).
    var characterRevision: Int = 0
    /// Aviso opcional cuando el GLB no se puede cargar (telemetría + aviso UI).
    var onLoadFailure: ((Error) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator(tracker: tracker)
        coordinator.onCharacterLoadFailure = onLoadFailure
        return coordinator
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.rendersContinuously = true
        view.delegate = context.coordinator
        context.coordinator.view = view
        // 0.8.4: girar el personaje deslizando el dedo en horizontal.
        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleCharacterPan(_:))
        )
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        // Doble toque: volver a la posición frontal.
        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.resetCharacterRotation)
        )
        doubleTap.numberOfTapsRequired = 2
        view.addGestureRecognizer(doubleTap)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.setAim(aim)
        context.coordinator.setCharacter(url: characterURL, revision: characterRevision)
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
        private var hasFired = false
        private var currentAim: AimType?
        private var zoneAnchors: [AimType: SCNNode] = [:]
        private var lastProjection: TimeInterval = 0
        weak var view: SCNView?
        private let tracker: AimZoneTracker?

        // MARK: Personaje intercambiable (outfit FF)

        /// Contenedor del personaje instalado ahora mismo (hijo 0 del pivote).
        private var characterNode: SCNNode?
        /// Última revisión aplicada; 0 = personaje por defecto del `build()`.
        private var characterRevision: Int = 0
        private var characterLoadTask: Task<Void, Never>?
        /// Descarta resultados de cargas obsoletas (GLB lento que llega tarde).
        private var characterGeneration: Int = 0
        /// Hook opcional para avisar de un GLB corrupto sin romper el preview.
        var onCharacterLoadFailure: ((Error) -> Void)?

        // MARK: Giro manual del personaje (0.8.4)
        private var rotationStartY: Float = 0
        private var rotationVelocity: Float = 0
        private var lastPanTranslation: CGFloat = 0

        /// Arrastre horizontal: gira el personaje (eje Y) con inercia suave.
        @objc func handleCharacterPan(_ gesture: UIPanGestureRecognizer) {
            guard let view else { return }
            let translation = gesture.translation(in: view)
            switch gesture.state {
            case .began:
                rotationStartY = characterPivot.eulerAngles.y
                rotationVelocity = 0
                lastPanTranslation = 0
            case .changed:
                let deltaX = translation.x - lastPanTranslation
                lastPanTranslation = translation.x
                let factor: Float = 0.0115
                characterPivot.eulerAngles.y = rotationStartY + Float(translation.x) * factor
                rotationVelocity = Float(deltaX) * factor * 10.0
            case .ended, .cancelled, .failed:
                let predicted = characterPivot.eulerAngles.y + rotationVelocity * 0.32
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.6
                SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
                characterPivot.eulerAngles.y = predicted
                SCNTransaction.commit()
                rotationVelocity = 0
            default:
                break
            }
        }

        /// Doble toque: vuelve suavemente a mirar de frente.
        @objc func resetCharacterRotation() {
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.5
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            characterPivot.eulerAngles.y = 0
            SCNTransaction.commit()
        }

        /// Personaje y cómo debe normalizarse. El GLB viaja como `LoadedModel`
        /// para aprovechar sus bounds ya calculados en background (A-FF2).
        private enum CharacterAsset {
            case glb(GLBSceneLoader.LoadedModel, GLBSceneLoader.PreviewNormalization?)
            case mesh(SCNNode)
            case procedural(SCNNode)
        }

        /// La carga del GLB ocurre fuera del main actor: `LoadedModel` contiene
        /// un `SCNNode` que aún no está en ninguna escena, así que se transporta
        /// en una caja `@unchecked Sendable` y se instala después en main.
        private struct GLBLoadBox: @unchecked Sendable {
            let model: GLBSceneLoader.LoadedModel
            /// Calculada en el `Task.detached` junto al parseo; en main solo se
            /// aplica al contenedor (A-FF2).
            let normalization: GLBSceneLoader.PreviewNormalization?
        }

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
            // 0.8.5: look profesional (HDR, contraste suave, viñeta y bloom sutil).
            camera.wantsHDR = true
            camera.wantsExposureAdaptation = false
            // 0.8.7: color realista (sin tinte azul/verde de las luces) y más luz.
            camera.exposureOffset = 0.42
            camera.saturation = 1.04
            camera.contrast = 1.02
            camera.vignettingIntensity = 0.28
            camera.vignettingPower = 2.4
            camera.bloomIntensity = 0.14
            camera.bloomThreshold = 0.98
            camera.bloomBlurRadius = 2.2
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            // 0.8.6: un poco más atrás + centrado para que no se corte nada.
            cameraNode.position = SCNVector3(0, 1.16, 4.45)
            cameraNode.look(at: SCNVector3(0, 1.00, 0))
            scene.rootNode.addChildNode(cameraNode)

            // 0.8.7: iluminación NEUTRA (blanca) para que los colores del outfit
            // sean los reales del juego (antes las luces teñían todo de azul/verde).
            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(white: 1.0, alpha: 1)
            ambient.light?.intensity = 260
            scene.rootNode.addChildNode(ambient)

            // IBL neutro: volumen y brillos sin cambiar el color de la ropa.
            scene.lightingEnvironment.contents = UIColor(white: 1.0, alpha: 1)
            scene.lightingEnvironment.intensity = 1.25

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.color = UIColor(white: 1.0, alpha: 1)
            key.light?.intensity = 1400
            key.eulerAngles = SCNVector3(-0.62, 0.55, 0)
            key.light?.castsShadow = true
            key.light?.shadowMode = .deferred
            key.light?.shadowSampleCount = 24
            key.light?.shadowRadius = 9
            key.light?.shadowColor = UIColor.black.withAlphaComponent(0.52)
            scene.rootNode.addChildNode(key)

            let fill = SCNNode()
            fill.light = SCNLight()
            fill.light?.type = .omni
            fill.light?.color = UIColor(white: 1.0, alpha: 0.92)
            fill.light?.intensity = 340
            fill.position = SCNVector3(1.75, 1.25, 1.45)
            scene.rootNode.addChildNode(fill)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(white: 0.94, alpha: 1)
            rim.light?.intensity = 620
            rim.position = SCNVector3(-1.65, 1.8, -1.35)
            scene.rootNode.addChildNode(rim)

            let back = SCNNode()
            back.light = SCNLight()
            back.light?.type = .omni
            back.light?.color = UIColor(white: 0.9, alpha: 1)
            back.light?.intensity = 200
            back.position = SCNVector3(0, 2.25, -1.5)
            scene.rootNode.addChildNode(back)

            // Buen rollo de contraste: foco blanco bajo que recorta la figura.
            let under = SCNNode()
            under.light = SCNLight()
            under.light?.type = .omni
            under.light?.color = UIColor(white: 1.0, alpha: 0.4)
            under.light?.intensity = 180
            under.light?.attenuationStartDistance = 1.2
            under.light?.attenuationEndDistance = 3.2
            under.position = SCNVector3(0, 0.35, 1.9)
            scene.rootNode.addChildNode(under)

            scene.rootNode.addChildNode(makeStage())

            installCharacter(defaultCharacter(), animated: false)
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

        /// Personaje por defecto: OBJ del bundle si está empaquetado y, si no,
        /// el procedural de siempre (`Resources/Character/**` está excluido en
        /// `project.yml`, así que en la IPA se usa el procedural).
        private func defaultCharacter() -> CharacterAsset {
            if let node = loadCharacterNode() {
                return .mesh(node)
            }
            return .procedural(makeFallbackCharacter())
        }

        /// Devuelve la malla **sin normalizar**: la escala/posición las aplica
        /// `CharacterNodeFactory` una sola vez al instalar.
        private func loadCharacterNode() -> SCNNode? {
            CharacterModelLoader.load()
        }

        private func makeFallbackCharacter() -> SCNNode {
            let node = SCNNode()
            let body = SCNMaterial()
            body.diffuse.contents = AimEnterprisePalette.deep
            body.emission.contents = AimEnterprisePalette.emerald.withAlphaComponent(0.42)
            body.emission.intensity = 0.5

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

        // MARK: Intercambio de personaje (outfit Free Fire)

        /// Instala un personaje normalizado como hijo 0 del pivote (detrás de la
        /// mira, el flash y las anclas). El anterior solo se elimina cuando el
        /// nuevo ya está dentro: la escena nunca se queda vacía.
        private func installCharacter(_ asset: CharacterAsset, animated: Bool = true) {
            let container: SCNNode
            switch asset {
            case .glb(let model, let normalization):
                // A-FF2: escala/posición calculadas en background con los
                // bounds ya parseados; main solo las aplica. No clona ni
                // recorre vértices.
                container = CharacterNodeFactory.normalizedContainer(
                    for: model,
                    normalization: normalization
                )
            case .mesh(let node):
                container = CharacterNodeFactory.normalizedContainer(for: node, kind: .mesh)
            case .procedural(let node):
                container = CharacterNodeFactory.normalizedContainer(
                    for: node,
                    kind: .procedural
                )
            }
            container.opacity = animated ? 0 : 1
            let previous = characterNode
            characterPivot.addChildNode(container)
            characterNode = container

            guard animated else {
                previous?.removeFromParentNode()
                return
            }
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.28
            previous?.opacity = 0
            container.opacity = 1
            SCNTransaction.commit()
            previous?.runAction(.sequence([.wait(duration: 0.32), .removeFromParentNode()]))
        }

        /// API que llama `updateUIView`. `revision` solo cambia cuando cambia de
        /// verdad el GLB, así que aquí no se recarga nada si no hace falta.
        func setCharacter(url: URL?, revision: Int) {
            guard revision != characterRevision else { return }
            characterRevision = revision
            characterGeneration += 1
            let generation = characterGeneration
            characterLoadTask?.cancel()

            guard let url else {
                // Sin outfit: se vuelve al personaje actual.
                characterLoadTask = nil
                installCharacter(defaultCharacter())
                return
            }

            characterLoadTask = Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    // Parseo fuera del main: el `SCNNode` aún no está en
                    // ninguna escena y `LoadedModel` trae los bounds ya
                    // calculados (A-FF2), así que instalar aquí es O(1).
                    let box = try await Task.detached(priority: .userInitiated) {
                        let model = try GLBSceneLoader.load(url: url)
                        let normalization = GLBSceneLoader.previewNormalization(
                            minBounds: model.minBounds,
                            maxBounds: model.maxBounds
                        )
                        return GLBLoadBox(model: model, normalization: normalization)
                    }.value
                    try Task.checkCancellation()
                    guard generation == self.characterGeneration else { return }
                    self.installCharacter(.glb(box.model, box.normalization))
                } catch is CancellationError {
                    return
                } catch {
                    guard generation == self.characterGeneration else { return }
                    // GLB corrupto o ilegible: fallback silencioso al personaje
                    // actual. El chip de estado ya avisa del fallo.
                    self.installCharacter(self.defaultCharacter())
                    self.onCharacterLoadFailure?(error)
                }
            }
        }

        // MARK: Escenario y efectos

        private func makeStage() -> SCNNode {
            let node = SCNNode()
            // 0.8.4: sombra de contacto suave bajo el personaje.
            let contact = SCNCylinder(radius: 0.46, height: 0.001)
            let contactMaterial = SCNMaterial()
            contactMaterial.lightingModel = .constant
            contactMaterial.diffuse.contents = UIColor.black.withAlphaComponent(0.34)
            contactMaterial.transparencyMode = .aOne
            contactMaterial.blendMode = .alpha
            contactMaterial.writesToDepthBuffer = false
            contact.firstMaterial = contactMaterial
            let contactNode = SCNNode(geometry: contact)
            contactNode.position = SCNVector3(0, 0.026, 0)
            contactNode.scale = SCNVector3(1.0, 1.0, 0.72)
            node.addChildNode(contactNode)
            let disc = SCNCylinder(radius: 0.85, height: 0.02)
            disc.firstMaterial = accentMaterial(
                AimEnterprisePalette.deep,
                intensity: 0.28
            )
            let discNode = SCNNode(geometry: disc)
            node.addChildNode(discNode)

            let outer = SCNTorus(ringRadius: 0.78, pipeRadius: 0.0032)
            outer.firstMaterial = accentMaterial(
                AimEnterprisePalette.emerald.withAlphaComponent(0.9),
                intensity: 1.0
            )
            let outerNode = SCNNode(geometry: outer)
            outerNode.position = SCNVector3(0, 0.016, 0)
            node.addChildNode(outerNode)

            let inner = SCNTorus(ringRadius: 0.64, pipeRadius: 0.0018)
            inner.firstMaterial = accentMaterial(
                AimEnterprisePalette.mint.withAlphaComponent(0.55),
                intensity: 0.7
            )
            let innerNode = SCNNode(geometry: inner)
            innerNode.position = SCNVector3(0, 0.018, 0)
            node.addChildNode(innerNode)

            let ticks = SCNNode()
            for index in 0..<24 {
                let angle = Float(index) / 24 * (Float.pi * 2)
                let tick = SCNBox(width: 0.010, height: 0.0025, length: 0.026, chamferRadius: 0)
                tick.firstMaterial = accentMaterial(
                    AimEnterprisePalette.emeraldHi.withAlphaComponent(index % 3 == 0 ? 0.9 : 0.35),
                    intensity: index % 3 == 0 ? 1.0 : 0.6
                )
                let tickNode = SCNNode(geometry: tick)
                tickNode.position = SCNVector3(
                    cos(angle) * 0.80,
                    0.022,
                    sin(angle) * 0.80
                )
                tickNode.eulerAngles = SCNVector3(0, angle, 0)
                ticks.addChildNode(tickNode)
            }
            node.addChildNode(ticks)
            return node
        }

        private func makeParticles() -> SCNNode {
            let node = SCNNode()

            // Motas de datos: partículas pequeñas, lentas y de baja densidad.
            let motes = SCNParticleSystem()
            motes.birthRate = 9
            motes.particleLifeSpan = 5.2
            motes.particleLifeSpanVariation = 1.4
            motes.particleSize = 0.010
            motes.particleSizeVariation = 0.006
            motes.particleColor = AimEnterprisePalette.emerald.withAlphaComponent(0.52)
            motes.particleColorVariation = SCNVector4(0.04, 0.08, 0.05, 0.18)
            motes.particleVelocity = 0.045
            motes.particleVelocityVariation = 0.025
            motes.spreadingAngle = 16
            motes.emittingDirection = SCNVector3(0, 1, 0)
            motes.emitterShape = SCNBox(width: 1.05, height: 1.75, length: 0.65, chamferRadius: 0.15)
            motes.birthLocation = .volume
            motes.blendMode = .additive
            motes.isAffectedByGravity = false
            motes.particleImage = softParticleImage()
            let motesNode = SCNNode()
            motesNode.position = SCNVector3(0, 1.0, 0)
            motesNode.addParticleSystem(motes)
            node.addChildNode(motesNode)

            // Líneas verticales de telemetría, muy finas y espaciadas.
            let streaks = SCNParticleSystem()
            streaks.birthRate = 4
            streaks.particleLifeSpan = 3.0
            streaks.particleLifeSpanVariation = 0.8
            streaks.particleSize = 0.12
            streaks.particleSizeVariation = 0.05
            streaks.particleColor = AimEnterprisePalette.mint.withAlphaComponent(0.23)
            streaks.particleColorVariation = SCNVector4(0.03, 0.04, 0.03, 0.10)
            streaks.particleVelocity = 0.055
            streaks.particleVelocityVariation = 0.02
            streaks.spreadingAngle = 2
            streaks.emittingDirection = SCNVector3(0, 1, 0)
            streaks.emitterShape = SCNCylinder(radius: 0.58, height: 0.02)
            streaks.birthLocation = .surface
            streaks.blendMode = .additive
            streaks.isAffectedByGravity = false
            streaks.particleImage = streakParticleImage()
            let streaksNode = SCNNode()
            streaksNode.position = SCNVector3(0, 0.25, 0)
            streaksNode.addParticleSystem(streaks)
            node.addChildNode(streaksNode)

            // Barrido vertical quirúrgico, sin partículas ruidosas.
            let scan = SCNNode()
            let scanRing = SCNTorus(ringRadius: 0.70, pipeRadius: 0.0016)
            scanRing.firstMaterial = accentMaterial(
                AimEnterprisePalette.emeraldHi.withAlphaComponent(0.85),
                intensity: 1.3
            )
            scan.addChildNode(SCNNode(geometry: scanRing))
            scan.position = SCNVector3(0, 0.03, 0)
            scan.opacity = 0

            let reset = SCNAction.run { n in
                n.position.y = 0.03
                n.opacity = 0
            }
            let move = SCNAction.move(to: SCNVector3(0, 1.95, 0), duration: 3.8)
            move.timingMode = .easeInEaseOut
            let scanSequence = SCNAction.sequence([
                .fadeOpacity(to: 0.34, duration: 0.45),
                .group([move, .sequence([.wait(duration: 2.7), .fadeOut(duration: 1.1)])]),
                reset
            ])
            scan.runAction(.repeatForever(scanSequence))
            node.addChildNode(scan)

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

        private func streakParticleImage() -> UIImage {
            let size = CGSize(width: 8, height: 64)
            let renderer = UIGraphicsImageRenderer(size: size)
            return renderer.image { context in
                let colors = [
                    UIColor.white.withAlphaComponent(0).cgColor,
                    UIColor.white.withAlphaComponent(0.65).cgColor,
                    UIColor.white.withAlphaComponent(0.65).cgColor,
                    UIColor.white.withAlphaComponent(0).cgColor
                ]
                guard let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: colors as CFArray,
                    locations: [0.0, 0.35, 0.7, 1.0]
                ) else { return }
                context.cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: size.width / 2, y: 0),
                    end: CGPoint(x: size.width / 2, y: size.height),
                    options: []
                )
            }
        }

        private func levitateAction() -> SCNAction {
            let up = SCNAction.moveBy(x: 0, y: 0.035, z: 0, duration: 2.8)
            up.timingMode = .easeInEaseOut
            let down = SCNAction.moveBy(x: 0, y: -0.035, z: 0, duration: 2.8)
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
            let accent = AimEnterprisePalette.emerald

            let ring = SCNTorus(ringRadius: 0.060, pipeRadius: 0.0042)
            ring.firstMaterial = accentMaterial(accent, intensity: 1.35)
            let ringNode = SCNNode(geometry: ring)
            ringNode.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
            content.addChildNode(ringNode)

            let dot = SCNSphere(radius: 0.009)
            dot.firstMaterial = accentMaterial(AimEnterprisePalette.mint, intensity: 1.6)
            content.addChildNode(SCNNode(geometry: dot))

            for (dx, dy, rotation) in [
                (0.088, 0.0, 0.0),
                (-0.088, 0.0, 0.0),
                (0.0, 0.088, Double.pi / 2),
                (0.0, -0.088, Double.pi / 2)
            ] {
                let tick = SCNBox(width: 0.036, height: 0.0055, length: 0.0055, chamferRadius: 0.002)
                tick.firstMaterial = accentMaterial(AimEnterprisePalette.emeraldHi, intensity: 1.0)
                let tickNode = SCNNode(geometry: tick)
                tickNode.position = SCNVector3(Float(dx), Float(dy), 0)
                tickNode.eulerAngles = SCNVector3(0, 0, Float(rotation))
                content.addChildNode(tickNode)
            }

            let billboard = SCNBillboardConstraint()
            billboard.freeAxes = .all
            container.constraints = [billboard]

            let pulse = SCNAction.sequence([
                .scale(to: 1.045, duration: 1.5),
                .scale(to: 1.0, duration: 1.5)
            ])
            content.runAction(.repeatForever(pulse))
            container.addChildNode(content)

            let flashGeometry = SCNSphere(radius: 0.020)
            flashGeometry.firstMaterial = accentMaterial(AimEnterprisePalette.mint, intensity: 4.0)
            shotFlash.geometry = flashGeometry
            shotFlash.opacity = 0
            container.addChildNode(shotFlash)

            for ringShot in [shotRingA, shotRingB] {
                let shotRingGeometry = SCNTorus(ringRadius: 0.062, pipeRadius: 0.0034)
                shotRingGeometry.firstMaterial = accentMaterial(AimEnterprisePalette.emeraldHi, intensity: 2.6)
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
