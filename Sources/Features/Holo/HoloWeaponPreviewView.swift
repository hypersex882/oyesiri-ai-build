import SceneKit
import SwiftUI
import UIKit

// MARK: - HOLO 3D · vista previa del arma real con el holograma
//
// Nueva función (0.10.21): el Estudio sirve modelos GLB reales de armas del
// juego (`GET /api/ff/weapons`) y esta tarjeta los pinta en SceneKit con el
// holograma elegido (arte/velocidad/intensidad) antes de generar el parche.
//
// - Carga los bytes autenticados con `WeaponService` (SHA-256 verificado).
// - Reutiliza `GLBSceneLoader` (cargador GLB propio de la app).
// - El shader del holo es inocuo: con `holoEnabled == false` pinta la textura
//   real del arma sin modificar.

// MARK: - Tarjeta SwiftUI

struct HoloWeaponPreviewCard: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var weapons: [HoloWeapon] = []
    @State private var selected: HoloWeapon?
    @State private var modelURL: URL?
    @State private var loadingCatalog = false
    @State private var loadingModel = false
    @State private var message: String?

    private let service = WeaponService.shared

    private var accent: UIColor { UIColor(state.selectedHoloArt.accent) }

    var body: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                header
                preview
                if weapons.count > 1 {
                    selector
                }
                footer
            }
        }
        .task {
            await loadCatalogIfNeeded()
        }
        .onChange(of: state.selectedHoloArt) { _ in
            // Solo repinta: el GLB no cambia al cambiar el arte.
        }
    }

    // MARK: Cabecera

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "viewfinder.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(accent))
            Text("HOLO 3D")
                .font(.system(size: 12, weight: .heavy))
                .kerning(0.9)
                .foregroundStyle(Tokens.textPrimary)
            Text(" · ARMA REAL")
                .font(.system(size: 9, weight: .bold))
                .kerning(0.5)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 4)
            if loadingCatalog || loadingModel {
                ProgressView()
                    .controlSize(.mini)
                    .tint(Tokens.textTertiary)
            } else if let selected {
                Text(selected.badge)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
            }
        }
    }

    // MARK: Preview 3D

    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Tokens.bgElevated)

            if let modelURL {
                HoloWeaponPreviewView(
                    modelURL: modelURL,
                    accent: accent,
                    speed: state.holoSpeed,
                    intensity: state.holoIntensity,
                    holoEnabled: state.holoEnabled,
                    animates: !reduceMotion
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "cube.transparent")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(Tokens.textTertiary)
                    Text(message ?? "Preparando arma 3D…")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                }
            }

            if loadingModel {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Tokens.bg.opacity(0.35))
                ProgressView()
                    .tint(Color(accent))
            }

            VStack {
                HStack {
                    Spacer()
                    Text(state.holoEnabled ? state.selectedHoloArt.title : "SIN HOLO")
                        .font(.system(size: 8, weight: .heavy))
                        .kerning(0.6)
                        .foregroundStyle(state.holoEnabled ? Color(accent) : Tokens.textTertiary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Tokens.bg.opacity(0.75), in: Capsule())
                        .overlay(Capsule().strokeBorder(
                            (state.holoEnabled ? Color(accent) : Tokens.textTertiary).opacity(0.35),
                            lineWidth: 0.8
                        ))
                    Spacer()
                }
                .padding(.top, 7)
                .padding(.horizontal, 8)
                Spacer()
                HStack {
                    Text(selected?.name ?? "—")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Tokens.textPrimary)
                    Spacer()
                    if let texture = selected?.texture, !texture.isEmpty {
                        Text(texture)
                            .font(.system(size: 7.5, weight: .medium))
                            .foregroundStyle(Tokens.textTertiary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }
        }
        .frame(height: 196)
    }

    // MARK: Selector de armas

    private var selector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(weapons) { weapon in
                    Button {
                        select(weapon)
                    } label: {
                        Text(weapon.name)
                            .font(.system(size: 9.5, weight: .heavy))
                            .kerning(0.4)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .foregroundStyle(selected?.id == weapon.id ? Color(accent) : Tokens.textSecondary)
                            .background(
                                (selected?.id == weapon.id ? Color(accent).opacity(0.14) : Tokens.surface),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().strokeBorder(
                                    (selected?.id == weapon.id ? Color(accent) : Tokens.stroke),
                                    lineWidth: 0.8
                                )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 1)
        }
    }

    // MARK: Pie

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Tokens.success)
            Text(message ?? "Modelo 3D real del juego · verifica el holo antes de generar el parche")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Tokens.textTertiary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
    }

    // MARK: Carga

    private func loadCatalogIfNeeded() async {
        guard weapons.isEmpty else { return }
        guard let session = state.remoteSession else {
            message = "Conecta el Estudio para descargar las armas 3D."
            return
        }
        loadingCatalog = true
        defer { loadingCatalog = false }
        do {
            let catalog = try await service.fetchCatalog(session: session)
            weapons = catalog.weapons
            if let first = catalog.weapons.first {
                selected = first
                message = nil
                await loadModel(first, session: session)
            }
        } catch {
            message = (error as? LocalizedError)?.errorDescription
                ?? "No se pudo cargar el catálogo de armas 3D."
        }
    }

    private func select(_ weapon: HoloWeapon) {
        guard selected?.id != weapon.id else { return }
        selected = weapon
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard let session = state.remoteSession else { return }
        Task { await loadModel(weapon, session: session) }
    }

    private func loadModel(_ weapon: HoloWeapon, session: RemoteSession) async {
        loadingModel = true
        defer { loadingModel = false }
        do {
            let url = try await service.ensureGLB(for: weapon, session: session)
            await MainActor.run {
                modelURL = url
                message = nil
            }
        } catch is CancellationError {
            return
        } catch {
            message = (error as? LocalizedError)?.errorDescription
                ?? "No se pudo descargar el modelo del arma."
        }
    }
}

// MARK: - SceneKit

struct HoloWeaponPreviewView: UIViewRepresentable {
    let modelURL: URL
    let accent: UIColor
    let speed: Double
    let intensity: Double
    let holoEnabled: Bool
    let animates: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(
            accent: accent,
            speed: speed,
            intensity: intensity,
            holoEnabled: holoEnabled,
            animates: animates
        )
    }

    func makeUIView(context: Context) -> SCNView {
        context.coordinator.makeView()
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.update(
            accent: accent,
            speed: speed,
            intensity: intensity,
            holoEnabled: holoEnabled,
            animates: animates
        )
        if context.coordinator.loadedURL != modelURL {
            context.coordinator.load(url: modelURL)
        }
    }

    final class Coordinator {
        private let scene = SCNScene()
        private let cameraNode = SCNNode()
        private let wrapper = SCNNode()
        private var view: SCNView?
        private var materials: [SCNMaterial] = []

        private var accent: UIColor
        private var speed: Double
        private var intensity: Double
        private var holoEnabled: Bool
        private var animates: Bool

        private(set) var loadedURL: URL?
        private var loadToken = 0

        init(accent: UIColor, speed: Double, intensity: Double,
             holoEnabled: Bool, animates: Bool) {
            self.accent = accent
            self.speed = speed
            self.intensity = intensity
            self.holoEnabled = holoEnabled
            self.animates = animates
            buildScene()
        }

        // MARK: Escena

        private func buildScene() {
            scene.background.contents = UIColor(red: 0.035, green: 0.038, blue: 0.052, alpha: 1)

            let camera = SCNCamera()
            camera.fieldOfView = 42
            camera.zFar = 30
            camera.wantsHDR = false
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(0, 0.32, 3.3)
            cameraNode.look(at: SCNVector3(0, 0.02, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            scene.rootNode.addChildNode(cameraNode)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.intensity = 900
            key.light?.color = UIColor(white: 1.0, alpha: 1)
            key.eulerAngles = SCNVector3(-0.55, 0.65, 0)
            scene.rootNode.addChildNode(key)

            let fill = SCNNode()
            fill.light = SCNLight()
            fill.light?.type = .omni
            fill.light?.intensity = 520
            fill.light?.color = UIColor(red: 0.55, green: 0.72, blue: 0.78, alpha: 1)
            fill.position = SCNVector3(-1.6, 0.5, 1.4)
            scene.rootNode.addChildNode(fill)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.intensity = 380
            rim.light?.color = accent.withAlphaComponent(1)
            rim.position = SCNVector3(1.1, 0.9, -1.4)
            rim.name = "holoRim"
            scene.rootNode.addChildNode(rim)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(white: 0.22, alpha: 1)
            ambient.light?.intensity = 260
            scene.rootNode.addChildNode(ambient)

            // Peana sutil para que el arma «flote» con referencia.
            let pad = SCNCylinder(radius: 1.05, height: 0.012)
            pad.firstMaterial?.diffuse.contents = UIColor(white: 0.10, alpha: 0.9)
            pad.firstMaterial?.emission.contents = UIColor(red: 0.06, green: 0.09, blue: 0.10, alpha: 1)
            pad.firstMaterial?.lightingModel = .constant
            let padNode = SCNNode(geometry: pad)
            padNode.position = SCNVector3(0, -0.62, 0)
            scene.rootNode.addChildNode(padNode)

            scene.rootNode.addChildNode(wrapper)
        }

        func makeView() -> SCNView {
            let scnView = SCNView()
            scnView.scene = scene
            scnView.backgroundColor = .clear
            scnView.isOpaque = false
            scnView.antialiasingMode = .multisampling4X
            scnView.preferredFramesPerSecond = 60
            scnView.autoenablesDefaultLighting = false
            scnView.allowsCameraControl = false
            scnView.rendersContinuously = true
            view = scnView
            return scnView
        }

        // MARK: Carga

        func load(url: URL) {
        loadedURL = url
        loadToken += 1
        let token = loadToken
        wrapper.childNodes.forEach { $0.removeFromParentNode() }
        materials.removeAll()
        do {
            let model = try GLBSceneLoader.load(url: url)
            guard loadToken == token else { return }
            install(model: model)
        } catch {
            loadedURL = url
        }
    }

        private func install(model: GLBSceneLoader.LoadedModel) {
            let minB = model.minBounds
            let maxB = model.maxBounds
            let extentX = maxB.x - minB.x
            let extentY = maxB.y - minB.y
            let extentZ = maxB.z - minB.z
            let longest = max(extentX, max(extentY, extentZ))
            let scale: Float = longest > 0.0001 ? 2.30 / longest : 1.0
            let center = SCNVector3(
                (minB.x + maxB.x) * 0.5,
                (minB.y + maxB.y) * 0.5,
                (minB.z + maxB.z) * 0.5
            )

            let container = SCNNode()
            container.name = "HOLO_WEAPON"
            model.node.position = SCNVector3(-center.x, -center.y, -center.z)
            container.addChildNode(model.node)
            container.scale = SCNVector3(scale, scale, scale)
            container.eulerAngles = SCNVector3(0, -0.55, 0)
            wrapper.addChildNode(container)

            var collected: [SCNMaterial] = []
            container.enumerateChildNodes { node, _ in
                guard let geometry = node.geometry else { return }
                for material in geometry.materials {
                    material.isDoubleSided = true
                    material.lightingModel = .blinn
                    material.diffuse.intensity = 1.0
                    collected.append(material)
                }
            }
            materials = collected
            applyHolo()

            if animates {
                container.removeAllActions()
                let spin = SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 16))
                container.runAction(spin, forKey: "holoSpin")
            }
        }

        // MARK: Holo

        func update(accent: UIColor, speed: Double, intensity: Double,
                    holoEnabled: Bool, animates: Bool) {
            let colorChanged = !Self.sameColor(accent, self.accent)
            self.accent = accent
            self.speed = speed
            self.intensity = intensity
            self.holoEnabled = holoEnabled
            if animates != self.animates {
                self.animates = animates
                if animates {
                    wrapper.childNodes.first?.runAction(
                        SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 16)),
                        forKey: "holoSpin"
                    )
                } else {
                    wrapper.childNodes.first?.removeAction(forKey: "holoSpin")
                }
            }
            if colorChanged || !materials.isEmpty {
                applyHolo()
            }
        }

        private func applyHolo() {
            guard !materials.isEmpty else { return }
            let color = accent
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            color.getRed(&red, green: &green, blue: &blue, alpha: nil)
            let shader = Self.fragmentShader(
                red: Double(red),
                green: Double(green),
                blue: Double(blue),
                speed: max(0.2, speed),
                intensity: holoEnabled ? max(0.15, min(1.6, intensity)) : 0.0
            )
            for material in materials {
                material.shaderModifiers = [.fragment: shader]
            }
            // El color del borde de la peana acompaña al arte elegida.
            if let rimLight = scene.rootNode.childNode(withName: "holoRim", recursively: false)?.light {
                rimLight.color = color
            }
        }

        private static func sameColor(_ a: UIColor, _ b: UIColor) -> Bool {
            var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
            var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
            guard a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa),
                  b.getRed(&br, green: &bg, blue: &bb, alpha: &ba) else { return false }
            return abs(ar - br) < 0.01 && abs(ag - bg) < 0.01 && abs(ab - bb) < 0.01
        }

        private static func fragmentShader(red: Double, green: Double, blue: Double,
                                           speed: Double, intensity: Double) -> String {
            """
            #pragma body
            float3 base = _output.color.rgb;
            float2 uv = _surface.diffuseTexcoord;
            float t = scn_frame.time * \(String(format: "%.3f", speed));
            float phase = fract(uv.y * 1.16 - t * 0.22);
            float bands = smoothstep(0.70, 1.0, phase) + 0.55 * smoothstep(0.16, 0.0, phase);
            float3 n = normalize(_surface.normal);
            float3 v = normalize(_surface.view);
            float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 1.6);
            float pulse = 0.5 + 0.5 * sin(t * 2.1);
            float3 holoColor = float3(\(String(format: "%.3f", red)), \(String(format: "%.3f", green)), \(String(format: "%.3f", blue)));
            float3 holo = holoColor * (0.10 + 0.60 * bands + 0.95 * fres + 0.22 * pulse);
            float3 tinted = base * 0.28 + holo;
            _output.color.rgb = mix(base, tinted, \(String(format: "%.3f", intensity)));
            """
        }
    }
}
