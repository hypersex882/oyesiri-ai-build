import SwiftUI

// MARK: - Modelos de la configuración (interfaz)

enum HoloArt: String, CaseIterable, Identifiable {
    case aurora
    case rgb
    case sakura
    case galaxy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aurora: return "AURORA RTX"
        case .rgb: return "RGB CHAMS"
        case .sakura: return "SAKURA"
        case .galaxy: return "DARK GALAXY"
        }
    }

    var subtitle: String {
        switch self {
        case .aurora: return "Cian con aura RTX"
        case .rgb: return "Cambia de color en partida"
        case .sakura: return "Rosa con destellos dorados"
        case .galaxy: return "Violeta con brillo cósmico"
        }
    }

    var colors: [Color] {
        switch self {
        case .aurora: return [Color(red: 0.00, green: 0.85, blue: 0.95), Color(red: 0.42, green: 0.30, blue: 0.95)]
        case .rgb: return [Color(red: 0.95, green: 0.20, blue: 0.30), Color(red: 0.20, green: 0.85, blue: 0.45), Color(red: 0.30, green: 0.45, blue: 0.98)]
        case .sakura: return [Color(red: 0.98, green: 0.45, blue: 0.72), Color(red: 0.98, green: 0.78, blue: 0.42)]
        case .galaxy: return [Color(red: 0.55, green: 0.28, blue: 0.95), Color(red: 0.08, green: 0.05, blue: 0.20)]
        }
    }
}

enum HoloGame: String, CaseIterable, Identifiable {
    case normal
    case max

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "NORMAL"
        case .max: return "MÁX"
        }
    }

    var subtitle: String {
        switch self {
        case .normal: return "Servidor normal"
        case .max: return "Servidor máximo"
        }
    }
}

enum HoloEffect: String, CaseIterable, Identifiable {
    case aura
    case chams
    case neon
    case crystal
    case mate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aura: return "AURA RTX"
        case .chams: return "CHAMS"
        case .neon: return "NEÓN"
        case .crystal: return "CRISTAL"
        case .mate: return "MATE"
        }
    }

    var subtitle: String {
        switch self {
        case .aura: return "Brillo envolvente"
        case .chams: return "Silueta RGB"
        case .neon: return "Bordes encendidos"
        case .crystal: return "Cristal translúcido"
        case .mate: return "Acabado sin reflejos"
        }
    }

    var icon: String {
        switch self {
        case .aura: return "sparkles"
        case .chams: return "square.stack.3d.up"
        case .neon: return "bolt.fill"
        case .crystal: return "diamond"
        case .mate: return "circle.slash"
        }
    }
}

struct HoloPalette {
    let name: String
    let color: Color
    let hex: String
}

// MARK: - Pantalla

/// Pestaña Holo Arma: configuración estilo Estudio.
/// SOLO INTERFAZ: no incluye parches ni archivos del juego dentro de la IPA.
struct HoloArmView: View {
    @State private var selectedArt: HoloArt = .aurora
    @State private var selectedGame: HoloGame = .normal
    @State private var selectedEffect: HoloEffect = .aura
    @State private var selectedColorIndex = 0
    @State private var customColor = Color(red: 0.55, green: 0.30, blue: 0.98)
    @State private var useCustomColor = false
    @State private var intensity: Double = 72
    @State private var brightness: Double = 54
    @State private var didApply = false

    private let palettes: [HoloPalette] = [
        HoloPalette(name: "Rojo", color: Color(red: 0.88, green: 0.11, blue: 0.18), hex: "#E11D2E"),
        HoloPalette(name: "Dorado", color: Color(red: 0.95, green: 0.72, blue: 0.25), hex: "#F2B840"),
        HoloPalette(name: "Cian", color: Color(red: 0.00, green: 0.82, blue: 0.92), hex: "#00D1EA"),
        HoloPalette(name: "Verde", color: Color(red: 0.24, green: 0.88, blue: 0.52), hex: "#3DE085"),
        HoloPalette(name: "Violeta", color: Color(red: 0.55, green: 0.32, blue: 0.98), hex: "#8C52FA"),
        HoloPalette(name: "Rosa", color: Color(red: 0.98, green: 0.35, blue: 0.68), hex: "#FA5AAD"),
        HoloPalette(name: "Azul", color: Color(red: 0.24, green: 0.52, blue: 0.98), hex: "#3D85FA"),
        HoloPalette(name: "Blanco", color: Color(white: 0.92), hex: "#EBEBF0")
    ]

    private var activeColor: Color {
        useCustomColor ? customColor : palettes[selectedColorIndex].color
    }

    private var activeHex: String {
        useCustomColor ? "PERSONALIZADO" : palettes[selectedColorIndex].hex
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                previewCard
                artSection
                gameSection
                colorSection
                effectSection
                slidersSection
                applySection
                footnote
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("HOLO ARMA")
                    .font(Typography.screenTitle)
                    .foregroundStyle(Tokens.textPrimary)
                Text("Configura el holograma del arma como en el Estudio.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
            }
            Spacer()
            Text("INTERFAZ")
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.accentHi)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Tokens.accentSoft, in: Capsule())
                .overlay(Capsule().strokeBorder(Tokens.accent.opacity(0.35), lineWidth: 1))
        }
    }

    // MARK: - Vista previa

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: "VISTA PREVIA")
                Spacer()
                Text(selectedEffect.title)
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(activeColor)
            }

            HoloWeaponStage(
                color: activeColor,
                effect: selectedEffect,
                intensity: intensity,
                brightness: brightness
            )
            .aspectRatio(1.62, contentMode: .fit)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1.1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: activeColor.opacity(0.24), radius: 22, x: 0, y: 12)

            HStack(spacing: 10) {
                metaTag("ARTE", selectedArt.title)
                metaTag("JUEGO", selectedGame.title)
                metaTag("COLOR", activeHex)
            }
        }
    }

    private func metaTag(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8, weight: .heavy))
                .kerning(1.1)
                .foregroundStyle(Tokens.textTertiary)
            Text(value)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Tokens.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Arte

    private var artSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "ARTE HOLO")
            HStack(spacing: 8) {
                ForEach(HoloArt.allCases) { art in
                    artTile(art)
                }
            }
        }
    }

    private func artTile(_ art: HoloArt) -> some View {
        let selected = art == selectedArt
        return Button {
            withAnimation(.easeOut(duration: 0.16)) { selectedArt = art }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: art.colors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    HoloMiniWeapon()
                        .padding(6)
                    if selected {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark")
                                    .font(.system(size: 7, weight: .black))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 14, height: 14)
                                    .background(Tokens.accent, in: Circle())
                            }
                            Spacer()
                        }
                        .padding(4)
                    }
                }
                .frame(height: 44)
                Text(art.title)
                    .font(.system(size: 8, weight: .heavy))
                    .kerning(0.5)
                    .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.55) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Arte \(art.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    // MARK: - Juego

    private var gameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "JUEGO")
            HStack(spacing: 8) {
                ForEach(HoloGame.allCases) { game in
                    gameTile(game)
                }
            }
        }
    }

    private func gameTile(_ game: HoloGame) -> some View {
        let selected = game == selectedGame
        return Button {
            withAnimation(.easeOut(duration: 0.16)) { selectedGame = game }
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .strokeBorder(selected ? Tokens.accentHi : Tokens.textTertiary.opacity(0.5), lineWidth: 1.3)
                        .frame(width: 16, height: 16)
                    if selected {
                        Circle()
                            .fill(Tokens.accentHi)
                            .frame(width: 8, height: 8)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(game.title)
                        .font(.system(size: 11, weight: .heavy))
                        .kerning(0.8)
                        .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    Text(game.subtitle)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.45) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Juego \(game.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    // MARK: - Color

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "COLOR HOLO")
            HStack(spacing: 7) {
                ForEach(Array(palettes.enumerated()), id: \.offset) { index, palette in
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            selectedColorIndex = index
                            useCustomColor = false
                        }
                    } label: {
                        Circle()
                            .fill(palette.color)
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        !useCustomColor && selectedColorIndex == index
                                            ? Color.white
                                            : Color.white.opacity(0.22),
                                        lineWidth: !useCustomColor && selectedColorIndex == index ? 2 : 1
                                    )
                            )
                            .shadow(
                                color: !useCustomColor && selectedColorIndex == index ? palette.color.opacity(0.9) : .clear,
                                radius: 7
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(palette.name)
                    .accessibilityAddTraits(!useCustomColor && selectedColorIndex == index ? .isSelected : AccessibilityTraits())
                }
                Spacer(minLength: 0)
                customColorButton
            }
        }
    }

    private var customColorButton: some View {
        HStack(spacing: 5) {
            ColorPicker("", selection: $customColor, supportsOpacity: false)
                .labelsHidden()
                .frame(width: 26, height: 26)
                .onChange(of: customColor) { _ in
                    useCustomColor = true
                }
            Text("CUSTOM")
                .font(.system(size: 8.5, weight: .heavy))
                .kerning(0.8)
                .foregroundStyle(useCustomColor ? Tokens.textPrimary : Tokens.textTertiary)
        }
        .padding(.leading, 4)
    }

    // MARK: - Efecto

    private var effectSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "ACABADO")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(HoloEffect.allCases) { effect in
                    effectTile(effect)
                }
            }
        }
    }

    private func effectTile(_ effect: HoloEffect) -> some View {
        let selected = effect == selectedEffect
        return Button {
            withAnimation(.easeOut(duration: 0.16)) { selectedEffect = effect }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: effect.icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? activeColor : Tokens.textTertiary)
                    .frame(width: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text(effect.title)
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(0.5)
                        .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    Text(effect.subtitle)
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.45) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Acabado \(effect.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    // MARK: - Sliders

    private var slidersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "AJUSTES")
            sliderRow(title: "INTENSIDAD", value: $intensity)
            sliderRow(title: "BRILLO", value: $brightness)
        }
        .padding(12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func sliderRow(title: String, value: Binding<Double>) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.0)
                .foregroundStyle(Tokens.textTertiary)
                .frame(width: 82, alignment: .leading)
            Slider(value: value, in: 0...100)
                .tint(activeColor)
            Text("\(Int(value.wrappedValue))%")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(Tokens.textPrimary)
                .frame(width: 40, alignment: .trailing)
        }
    }

    // MARK: - Aplicar

    private var applySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) { didApply = true }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14, weight: .bold))
                    Text("APLICAR HOLO ARMA")
                        .font(.system(size: 13, weight: .heavy))
                        .kerning(0.6)
                }
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(Tokens.buttonGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                )
                .shadow(color: Tokens.accent.opacity(0.35), radius: 16, x: 0, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Aplicar Holo Arma")

            if didApply {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Configuración guardada en la interfaz. La generación real llega en P1.")
                        .font(Typography.caption)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Tokens.success)
                .padding(10)
                .background(Tokens.success.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .strokeBorder(Tokens.success.opacity(0.35), lineWidth: 1)
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var footnote: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
            Text("Solo interfaz: esta versión no incluye parches ni archivos del juego dentro de la IPA. La generación real se conecta en la fase P1.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Escenario con el arma holográfica (dibujada, sin assets)

struct HoloWeaponStage: View {
    var color: Color
    var effect: HoloEffect
    var intensity: Double
    var brightness: Double

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                drawBackground(context, size: size)
                drawGrid(context, size: size)
                drawWeapon(context, size: size)
                drawScanline(context, size: size, time: time)
                drawSparkles(context, size: size, time: time)
            }
        }
        .background(Color(red: 0.02, green: 0.025, blue: 0.05))
        .accessibilityHidden(true)
    }

    private var glowStrength: Double { 0.35 + intensity / 100 * 0.65 }
    private var weaponOpacity: Double { 0.65 + brightness / 100 * 0.35 }

    private func drawBackground(_ context: GraphicsContext, size: CGSize) {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(
                Gradient(colors: [color.opacity(0.30), color.opacity(0.06), Color.clear]),
                center: CGPoint(x: size.width * 0.5, y: size.height * 0.72),
                startRadius: 4,
                endRadius: size.width * 0.75
            )
        )
    }

    private func drawGrid(_ context: GraphicsContext, size: CGSize) {
        var grid = Path()
        let step: CGFloat = 24
        var x: CGFloat = 0
        while x < size.width {
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
            x += step
        }
        var y: CGFloat = 0
        while y < size.height {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
            y += step
        }
        context.stroke(grid, with: .color(color.opacity(0.10)), lineWidth: 0.6)
    }

    private func drawWeapon(_ context: GraphicsContext, size: CGSize) {
        let scale = min(size.width / 340, size.height / 170)
        let ox = (size.width - 340 * scale) / 2
        let oy = (size.height - 170 * scale) / 2
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> Path {
            Path(
                roundedRect: CGRect(
                    x: ox + x * scale,
                    y: oy + y * scale,
                    width: w * scale,
                    height: h * scale
                ),
                cornerRadius: radius * scale
            )
        }
        func shape(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> Path {
            rect(x, y, w, h, radius)
        }

        var weapon = Path()
        weapon.addPath(shape(14, 66, 58, 26, 7))     // culata
        weapon.addPath(shape(64, 52, 118, 38, 7))    // cuerpo
        weapon.addPath(shape(168, 60, 82, 22, 6))    // guardamanos
        weapon.addPath(shape(240, 65, 62, 9, 4))     // cañón
        weapon.addPath(shape(296, 58, 18, 22, 6))    // boca
        weapon.addPath(shape(108, 28, 58, 13, 6))    // mira
        weapon.addPath(shape(118, 41, 7, 13, 2))     // soporte mira
        weapon.addPath(shape(148, 41, 7, 13, 2))     // soporte mira
        weapon.addPath(shape(176, 76, 40, 8, 3))     // carril
        // cargador
        var magazine = Path()
        magazine.move(to: CGPoint(x: ox + 118 * scale, y: oy + 90 * scale))
        magazine.addLine(to: CGPoint(x: ox + 152 * scale, y: oy + 90 * scale))
        magazine.addLine(to: CGPoint(x: ox + 146 * scale, y: oy + 128 * scale))
        magazine.addLine(to: CGPoint(x: ox + 112 * scale, y: oy + 122 * scale))
        magazine.closeSubpath()
        weapon.addPath(magazine)
        // empuñadura
        var grip = Path()
        grip.move(to: CGPoint(x: ox + 86 * scale, y: oy + 90 * scale))
        grip.addLine(to: CGPoint(x: ox + 108 * scale, y: oy + 90 * scale))
        grip.addLine(to: CGPoint(x: ox + 98 * scale, y: oy + 120 * scale))
        grip.addLine(to: CGPoint(x: ox + 76 * scale, y: oy + 112 * scale))
        grip.closeSubpath()
        weapon.addPath(grip)

        let gradient = Gradient(colors: [
            color.opacity(0.95),
            Color.white.opacity(0.92),
            color.opacity(0.78)
        ])

        context.drawLayer { glow in
            glow.addFilter(.shadow(color: color.opacity(glowStrength), radius: 22 * scale + 6))
            glow.fill(weapon, with: .linearGradient(
                gradient,
                startPoint: CGPoint(x: ox, y: oy),
                endPoint: CGPoint(x: ox + 340 * scale, y: oy + 170 * scale)
            ))
        }

        let fillGradient = Gradient(colors: [
            color.opacity(0.95 * weaponOpacity),
            Color.white.opacity(0.92 * weaponOpacity),
            color.opacity(0.78 * weaponOpacity)
        ])
        context.fill(weapon, with: .linearGradient(
            fillGradient,
            startPoint: CGPoint(x: ox, y: oy),
            endPoint: CGPoint(x: ox + 340 * scale, y: oy + 170 * scale)
        ))

        context.stroke(weapon, with: .color(Color.white.opacity(0.55)), lineWidth: 1)
        context.stroke(weapon, with: .color(color.opacity(0.85)), lineWidth: 0.5)
    }

    private func drawScanline(_ context: GraphicsContext, size: CGSize, time: Double) {
        let progress = time.truncatingRemainder(dividingBy: 5.2) / 5.2
        let y = CGFloat(progress) * size.height
        let band = CGRect(x: 0, y: y - 18, width: size.width, height: 36)
        context.fill(
            Path(band),
            with: .linearGradient(
                Gradient(colors: [Color.clear, color.opacity(0.16), Color.clear]),
                startPoint: CGPoint(x: 0, y: band.minY),
                endPoint: CGPoint(x: 0, y: band.maxY)
            )
        )
        context.fill(
            Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
            with: .color(color.opacity(0.35))
        )
    }

    private func drawSparkles(_ context: GraphicsContext, size: CGSize, time: Double) {
        for index in 0..<9 {
            let seed = Double(index)
            let progress = (time * (0.10 + seed * 0.02) + seed * 0.31).truncatingRemainder(dividingBy: 1)
            let x = size.width * CGFloat(0.12 + 0.76 * ((seed * 0.618).truncatingRemainder(dividingBy: 1)))
            let y = size.height * CGFloat(1.05 - progress * 1.0)
            let radius = CGFloat(0.8 + 1.4 * ((seed * 0.37).truncatingRemainder(dividingBy: 1)))
            context.fill(
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                with: .color(color.opacity(0.25 + 0.35 * (1 - progress)))
            )
        }
    }
}

/// Mini arma para los thumbnails de arte.
struct HoloMiniWeapon: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 340, size.height / 170)
            let ox = (size.width - 340 * scale) / 2
            let oy = (size.height - 170 * scale) / 2
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(
                    roundedRect: CGRect(
                        x: ox + x * scale,
                        y: oy + y * scale,
                        width: w * scale,
                        height: h * scale
                    ),
                    cornerRadius: r * scale
                )
            }
            var path = Path()
            path.addPath(rect(14, 66, 58, 26, 7))
            path.addPath(rect(64, 52, 118, 38, 7))
            path.addPath(rect(168, 60, 82, 22, 6))
            path.addPath(rect(240, 65, 62, 9, 4))
            path.addPath(rect(296, 58, 18, 22, 6))
            path.addPath(rect(108, 28, 58, 13, 6))
            path.addPath(rect(176, 76, 40, 8, 3))
            context.fill(path, with: .color(Color.white.opacity(0.92)))
            context.stroke(path, with: .color(Color.white.opacity(0.7)), lineWidth: 1)
        }
    }
}
