import SwiftUI

/// Estudio de Skins · réplica funcional del tab de la app original:
/// preview 3D, catálogo por categorías, selección persistente y generación.
struct SkinsView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selection: [String: Int] = SkinSelectionStore.load()
    @State private var engineReady = false
    @State private var isInjecting = false
    @State private var progress: Double = 0
    @State private var message: String?
    @State private var messageOK = true
    @State private var showFullPreview = false

    private let categoryIcons: [String: String] = [
        "hair": "scissors",
        "top": "tshirt.fill",
        "bottom": "figure.walk",
        "shoes": "shoeprints.fill",
        "mask": "theatermasks.fill",
        "face": "face.smiling.fill",
        "action": "sparkles"
    ]

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    previewCard
                    pickerCard
                    actionButton
                    if let message {
                        statusBanner(message, ok: messageOK)
                    }
                    footer
                }
                .padding(.horizontal, Tokens.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 108)
            }
        }
        .task {
            guard !engineReady else { return }
            if !reduceMotion { try? await Task.sleep(nanoseconds: 520_000_000) }
            engineReady = true
        }
        .onChange(of: selection) { _, newValue in
            SkinSelectionStore.save(newValue)
        }
        .fullScreenCover(isPresented: $showFullPreview) {
            SkinFullPreview(selection: selection)
                .environmentObject(state)
        }
        .tint(Tokens.accent)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(Tokens.accent)
                        .frame(width: 5, height: 5)
                        .shadow(color: Tokens.accent.opacity(0.8), radius: 4)
                    Text("PERSONALIZACIÓN 3D")
                        .font(Typography.micro)
                        .kerning(1.8)
                        .foregroundStyle(Tokens.accentHi)
                }
                Text("Skins")
                    .font(Typography.display)
                    .foregroundStyle(Tokens.textPrimary)
                Text("Diseña tu personaje y guarda tu combinación.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
            }
            Spacer(minLength: 6)
            Button {
                showFullPreview = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "rotate.3d")
                        .font(.system(size: 12, weight: .semibold))
                    Text("VIEW CHARACTER OPTIONS • 3D")
                        .font(.system(size: 8, weight: .heavy))
                        .kerning(0.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .foregroundStyle(Tokens.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .background(Tokens.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Preview

    private var previewCard: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Tokens.bgElevated)
            RadialGradient(
                colors: [Tokens.accent.opacity(0.18), Color.clear],
                center: .top,
                startRadius: 4,
                endRadius: 280
            )
            LinearGradient(
                colors: [Color.black.opacity(0.02), Color.black.opacity(0.06), Color.black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )

            SkinCharacterPreview()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 4)

            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Tokens.success)
                        .frame(width: 5, height: 5)
                    Text("3D · LIVE PREVIEW")
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                        .kerning(1.0)
                        .foregroundStyle(Tokens.textSecondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.34), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
                Spacer()
                Text("\(selectedNameCount)/\(SkinCatalog.categories.count)")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.34), in: Capsule())
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 4) {
                Text(selectedHeadline)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(2)
                Text(selectedSubheadline)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)

            if !engineReady {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(Tokens.accentHi)
                    Text("Preparando el motor de Skins…")
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.42))
            }
        }
        .frame(height: 382)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1)
        )
        .shadow(color: Tokens.accent.opacity(0.10), radius: 26, x: 0, y: 16)
    }

    // MARK: - Picker

    private var pickerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("APARIENCIA")
                        .font(Typography.micro)
                        .kerning(1.4)
                        .foregroundStyle(Tokens.textTertiary)
                    Text("Toca una categoría para cambiar")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
                Spacer()
                Text("\(SkinCatalog.categories.count) CATEGORÍAS")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }

            VStack(spacing: 8) {
                ForEach(SkinCatalog.categories) { category in
                    categoryRow(category)
                }
            }

            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    selection = SkinCatalog.defaultSelection
                }
                SkinSelectionStore.save(selection)
                message = "Apariencia restaurada a los valores por defecto."
                messageOK = true
            } label: {
                Label("Restaurar apariencia", systemImage: "arrow.counterclockwise")
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func categoryRow(_ category: SkinCategory) -> some View {
        let option = SkinCatalog.selectedOption(in: category, selection: selection)
        return HStack(spacing: 10) {
            Image(systemName: categoryIcons[category.id] ?? "square.grid.2x2")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Tokens.accentHi)
                .frame(width: 30, height: 30)
                .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(category.title)
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textPrimary)
                Text(option.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Menu {
                ForEach(Array(category.options.enumerated()), id: \.offset) { index, item in
                    Button {
                        selection[category.id] = index
                    } label: {
                        if selection[category.id] == index {
                            Label(item.name, systemImage: "checkmark")
                        } else {
                            Text(item.name)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(option.name)
                        .font(.system(size: 9.5, weight: .semibold))
                        .lineLimit(1)
                        .frame(maxWidth: 108, alignment: .trailing)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(Tokens.textSecondary)
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(Tokens.input, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Tokens.stroke, lineWidth: 1)
                )
            }
        }
        .padding(9)
        .background(Tokens.bgElevated.opacity(0.55), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Tokens.separator, lineWidth: 1)
        )
    }

    // MARK: - Action

    private var actionButton: some View {
        VStack(spacing: 8) {
            if isInjecting {
                ProgressView(value: progress)
                    .tint(Tokens.accentHi)
                    .scaleEffect(x: 1, y: 0.7, anchor: .center)
            }
            Button {
                Task { await generateSkin() }
            } label: {
                HStack(spacing: 9) {
                    if isInjecting {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.80)
                    } else {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    Text(isInjecting ? "GENERANDO TU SKIN…" : "GENERAR SKIN")
                        .font(.system(size: 12, weight: .heavy))
                        .kerning(0.7)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .bold))
                        .opacity(0.75)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Tokens.buttonGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: Tokens.accent.opacity(0.26), radius: 18, x: 0, y: 12)
            }
            .buttonStyle(.plain)
            .disabled(isInjecting || !engineReady)
            .opacity(engineReady ? 1 : 0.55)
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 11, weight: .semibold))
            Text("Preview 3D local · Catálogo de Skins del Estudio")
                .font(.system(size: 9.5, weight: .medium))
        }
        .foregroundStyle(Tokens.textTertiary)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 4)
    }

    private func statusBanner(_ text: String, ok: Bool) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(ok ? Tokens.success : Tokens.warning)
            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            (ok ? Tokens.success : Tokens.warning).opacity(0.08),
            in: RoundedRectangle(cornerRadius: 13, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder((ok ? Tokens.success : Tokens.warning).opacity(0.22), lineWidth: 1)
        )
    }

    // MARK: - Logic

    private var selectedNameCount: Int {
        selection.values.count
    }

    private var selectedHeadline: String {
        let names = SkinCatalog.categories.compactMap { category -> String? in
            let option = SkinCatalog.selectedOption(in: category, selection: selection)
            return option.isDefault ? nil : option.name
        }
        return names.first ?? "Apariencia por defecto"
    }

    private var selectedSubheadline: String {
        let count = SkinCatalog.categories.filter { category in
            !SkinCatalog.selectedOption(in: category, selection: selection).isDefault
        }.count
        return count == 0 ? "Elige cabello, ropa, calzado y más." : "\(count) cambios seleccionados · listo para generar"
    }

    private func isFreeFire(_ container: AppContainer) -> Bool {
        let bundle = container.bundleID.lowercased()
        let name = container.name.lowercased()
        return bundle.contains("freefire") || bundle.contains("garena.game.freefire")
            || name.contains("free fire") || name.contains("freefire")
    }

    @MainActor
    private func generateSkin() async {
        guard !isInjecting else { return }
        guard state.isLoggedIn, state.remoteSession != nil else {
            message = "Inicia sesión en el Estudio antes de generar una skin."
            messageOK = false
            return
        }
        guard let game = state.containers.first(where: isFreeFire) else {
            message = "No se pudo acceder al contenedor de Free Fire. Abre el juego y vuelve a intentarlo."
            messageOK = false
            return
        }

        isInjecting = true
        message = nil
        progress = 0.04
        let stages: [(Double, String)] = [
            (0.16, "Preparando el motor de Skins…"),
            (0.38, "Generando tu skin…"),
            (0.64, "Comprobando assets del personaje…"),
            (0.88, "Preparando la inyección…")
        ]
        for (value, label) in stages {
            try? await Task.sleep(nanoseconds: reduceMotion ? 90_000_000 : 360_000_000)
            progress = value
            message = label
            messageOK = true
        }

        do {
            let url = try SkinSelectionExporter.export(selection: selection)
            progress = 1
            try? await Task.sleep(nanoseconds: 220_000_000)
            message = "Selección generada para \(game.name). Archivo: \(url.lastPathComponent). La inyección real requiere el motor de Skins conectado."
            messageOK = true
            state.appendLog("Skin preparada · \(selectedHeadline) · \(game.name)", kind: .success)
        } catch {
            message = "No se pudo generar el archivo. Vuelve a intentarlo."
            messageOK = false
        }
        isInjecting = false
    }
}

// MARK: - Fullscreen preview

private struct SkinFullPreview: View {
    @Environment(\.dismiss) private var dismiss
    let selection: [String: Int]

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("VIEW CHARACTER OPTIONS • 3D")
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .kerning(1.1)
                            .foregroundStyle(Tokens.accentHi)
                        Text("Vista del personaje")
                            .font(Typography.screenTitle)
                            .foregroundStyle(Tokens.textPrimary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(width: 42, height: 42)
                            .background(Tokens.surface, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                SkinCharacterPreview(autoRotate: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        RadialGradient(colors: [Tokens.accent.opacity(0.20), Color.clear],
                                       center: .center, startRadius: 4, endRadius: 340)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1)
                    )
                VStack(spacing: 6) {
                    ForEach(SkinCatalog.categories) { category in
                        let option = SkinCatalog.selectedOption(in: category, selection: selection)
                        HStack {
                            Text(category.title.uppercased())
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(Tokens.textTertiary)
                            Spacer()
                            Text(option.name)
                                .font(Typography.captionStrong)
                                .foregroundStyle(Tokens.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(14)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 28)
        }
    }
}
