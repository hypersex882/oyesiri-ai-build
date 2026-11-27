import SwiftUI
import UIKit

// MARK: - Modelos (interfaz)

enum HoloArt: String, CaseIterable, Identifiable {
    case verde
    case fuego
    case calavera
    case sangre
    case halowen

    var id: String { rawValue }

    var asset: String {
        switch self {
        case .verde: return "art-verde"
        case .fuego: return "art-fuego"
        case .calavera: return "art-calavera"
        case .sangre: return "art-sangre"
        case .halowen: return "art-halowen"
        }
    }

    var title: String {
        switch self {
        case .verde: return "HOLO VERDE"
        case .fuego: return "HOLO FUEGO"
        case .calavera: return "HOLO CALAVERA"
        case .sangre: return "HOLO SANGRE"
        case .halowen: return "HOLO HALOWEN"
        }
    }

    var accent: Color {
        switch self {
        case .verde: return Color(red: 0.35, green: 1.0, blue: 0.25)
        case .fuego: return Color(red: 1.0, green: 0.72, blue: 0.20)
        case .calavera: return Color(white: 0.88)
        case .sangre: return Color(red: 1.0, green: 0.25, blue: 0.30)
        case .halowen: return Color(red: 1.0, green: 0.55, blue: 0.15)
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

// MARK: - Pantalla

/// Pestaña Holo Arma: misma configuración del Estudio, SOLO INTERFAZ.
/// Las imágenes y nombres salen de las tarjetas de la web.
/// No incluye parches ni archivos del juego dentro de la IPA.
struct HoloArmView: View {
    @State private var selectedArt: HoloArt = .verde
    @State private var selectedGame: HoloGame = .normal
    @State private var didApply = false

    /// Nombres de las tarjetas de acabados del Estudio (solo informativo).
    private let finishNames = ["AURA RTX", "RGB CHAMS", "AURA RTX + HOLO"]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                previewCard
                artSection
                gameSection
                finishSection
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
                Text("Elige el arte del holograma como en el Estudio.")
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

    // MARK: - Vista previa con la imagen real del Estudio

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: "VISTA PREVIA")
                Spacer()
                Text(selectedArt.title)
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(selectedArt.accent)
            }

            ZStack(alignment: .topLeading) {
                Color(red: 0.015, green: 0.02, blue: 0.04)
                HoloArtImage(asset: selectedArt.asset)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                scanlineOverlay
                hud
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1.1)
            )
            .shadow(color: selectedArt.accent.opacity(0.28), radius: 22, x: 0, y: 12)

            HStack(spacing: 10) {
                metaTag("ARTE", selectedArt.title)
                metaTag("JUEGO", selectedGame.title)
            }
        }
    }

    private var scanlineOverlay: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
            Canvas { context, size in
                let progress = timeline.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 4.4) / 4.4
                let y = CGFloat(progress) * size.height
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: 1.2)),
                    with: .color(Color.white.opacity(0.22))
                )
                context.fill(
                    Path(CGRect(x: 0, y: y - 14, width: size.width, height: 14)),
                    with: .linearGradient(
                        Gradient(colors: [Color.clear, selectedArt.accent.opacity(0.10), Color.clear]),
                        startPoint: CGPoint(x: 0, y: y - 14),
                        endPoint: CGPoint(x: 0, y: y)
                    )
                )
            }
        }
        .blendMode(.screen)
        .allowsHitTesting(false)
    }

    private var hud: some View {
        VStack {
            HStack {
                hudChip("HOLO ARMA")
                Spacer()
                hudChip(selectedArt.title)
            }
            Spacer()
            HStack {
                hudChip("PREVIEW")
                Spacer()
                hudChip("SOLO INTERFAZ")
            }
        }
        .padding(10)
    }

    private func hudChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 7.5, weight: .heavy, design: .monospaced))
            .kerning(1.0)
            .foregroundStyle(Color.white.opacity(0.82))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
            )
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

    // MARK: - Arte (imágenes reales de las tarjetas)

    private var artSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "ARTE HOLO")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(HoloArt.allCases) { art in
                    artCard(art)
                }
            }
        }
    }

    private func artCard(_ art: HoloArt) -> some View {
        let selected = art == selectedArt
        return Button {
            withAnimation(.easeOut(duration: 0.16)) { selectedArt = art }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    HoloArtImage(asset: art.asset)
                        .scaledToFill()
                        .frame(height: 64)
                        .frame(maxWidth: .infinity)
                        .clipped()
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 7, weight: .black))
                            .foregroundStyle(Color.white)
                            .frame(width: 15, height: 15)
                            .background(Tokens.accent, in: Circle())
                            .padding(4)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8)
                )

                Text(art.title)
                    .font(.system(size: 8.5, weight: .heavy))
                    .kerning(0.4)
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
                    .strokeBorder(selected ? art.accent.opacity(0.75) : Tokens.stroke, lineWidth: 1)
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

    // MARK: - Acabados (solo nombres, sin checkbox)

    private var finishSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "ACABADOS")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(finishNames.enumerated()), id: \.offset) { index, name in
                    HStack(spacing: 8) {
                        Text(name)
                            .font(.system(size: 10.5, weight: .semibold))
                            .kerning(0.4)
                            .foregroundStyle(Tokens.textSecondary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 10)
                    if index < finishNames.count - 1 {
                        Rectangle()
                            .fill(Tokens.separator)
                            .frame(height: 1)
                            .padding(.leading, 11)
                    }
                }
            }
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Tokens.stroke, lineWidth: 1)
            )
            Text("Nombres de las tarjetas de acabados del Estudio.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .padding(.top, 1)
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
                    Text("Arte guardado en la interfaz. La generación real llega en P1.")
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
            Text("Solo interfaz: las imágenes son las tarjetas del Estudio y esta versión no incluye parches ni archivos del juego dentro de la IPA. La generación real se conecta en P1.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Carga de imágenes (carpeta Holo del bundle)

enum HoloAssetLoader {
    static func image(_ name: String) -> UIImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "Holo")
            ?? Bundle.main.url(forResource: name, withExtension: "webp")
        guard let url = url else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

struct HoloArtImage: View {
    let asset: String

    var body: some View {
        if let image = HoloAssetLoader.image(asset) {
            Image(uiImage: image)
                .resizable()
        } else {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.08, blue: 0.10), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}
