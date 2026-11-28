import SwiftUI

private enum SkinPreviewMode {
    case model
    case texture
}

/// Estudio de Skins · réplica funcional del tab de la app original:
/// preview 3D, catálogo por categorías, texturas reales y generación.
struct SkinsView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selection: [String: Int] = SkinSelectionStore.load()
    @State private var modelKind: SkinModelKind = .rouk
    @State private var engineReady = false
    @State private var modelLoaded = true
    @State private var isInjecting = false
    @State private var progress: Double = 0
    @State private var message: String?
    @State private var messageOK = true
    @State private var showFullPreview = false
    @State private var previewResetToken = 0
    @State private var previewMode: SkinPreviewMode = .model
    @State private var textureDetail: SkinTexture?
    @AppStorage("jarvis.skin.texture.v1") private var selectedTextureID = ""

    private let categoryIcons: [String: String] = [
        "hair": "scissors",
        "top": "tshirt.fill",
        "bottom": "figure.walk",
        "shoes": "figure.walk",
        "mask": "theatermasks.fill",
        "face": "face.smiling.fill",
        "action": "sparkles"
    ]

    private var selectedTexture: SkinTexture? {
        SkinTextureCatalog.all.first { $0.id == selectedTextureID }
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    previewCard
                    pickerCard
                    textureSection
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
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity)
        .clipShape(Rectangle())
        .task {
            guard !engineReady else { return }
            if !reduceMotion { try? await Task.sleep(nanoseconds: 160_000_000) }
            engineReady = true
            if selectedTexture != nil {
                previewMode = .texture
            }
        }
        .onChange(of: selection) { _, newValue in
            SkinSelectionStore.save(newValue)
        }
        .fullScreenCover(isPresented: $showFullPreview) {
            SkinFullPreview(
                selection: selection,
                modelKind: modelKind,
                texture: selectedTexture
            )
            .environmentObject(state)
        }
        .sheet(item: $textureDetail) { texture in
            SkinTextureDetailView(
                texture: texture,
                isSelected: selectedTextureID == texture.id
            ) {
                if selectedTextureID == texture.id {
                    selectedTextureID = ""
                    previewMode = .model
                    message = "Textura quitada. Preview 3D restaurado."
                } else {
                    selectedTextureID = texture.id
                    previewMode = .texture
                    message = "Textura \(texture.title) renderizada en el preview."
                }
                messageOK = true
                textureDetail = nil
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .tint(Tokens.accent)
    }

    // MARK: - Header

    private var header: some View {
        ScreenHeader(
            eyebrow: "ESTUDIO 3D",
            title: "Skins",
            subtitle: "Diseña tu personaje y guarda tu combinación."
        ) {
            fullPreviewButton
        }
    }

    private var fullPreviewButton: some View {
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

    // MARK: - Preview

    private var previewCard: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Tokens.bgElevated)

            // Fondo difuminado acotado al tamaño exacto de la tarjeta: sin este
            // GeometryReader la imagen resizable podía aportar un tamaño enorme
            // y desbordar/descontrolar todo el estudio en modo TEXTURA.
            if let selectedTexture {
                GeometryReader { geo in
                    SkinTextureImageView(texture: selectedTexture)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .blur(radius: 24)
                        .opacity(0.16)
                        .clipped()
                }
            }

            if previewMode == .texture, let selectedTexture {
                GeometryReader { geo in
                    SkinTextureImageView(texture: selectedTexture)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .contentShape(Rectangle())
                        .onTapGesture { textureDetail = selectedTexture }
                }
            }

            RadialGradient(
                colors: [Tokens.accent.opacity(0.16), Color.clear],
                center: .top,
                startRadius: 4,
                endRadius: 280
            )
            LinearGradient(
                colors: [Color.black.opacity(0.02), Color.black.opacity(0.05), Color.black.opacity(0.86)],
                startPoint: .top,
                endPoint: .bottom
            )

            if previewMode == .model {
                SkinCharacterPreview(model: modelKind, resetToken: previewResetToken) { loaded in
                    modelLoaded = loaded
                }
                .id(modelKind)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 4)
            }

            HStack(spacing: 7) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(previewMode == .texture ? Tokens.accentHi : (modelLoaded ? Tokens.success : Tokens.warning))
                        .frame(width: 5, height: 5)
                    Text(previewMode == .texture ? "TEXTURE · PREVIEW" : (modelLoaded ? "3D · \(modelKind.title)" : "3D · FALLBACK"))
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                        .kerning(0.8)
                        .foregroundStyle(Tokens.textSecondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.38), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.09), lineWidth: 1))

                if let selectedTexture {
                    Text(selectedTexture.title)
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .foregroundStyle(Tokens.accentHi)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.38), in: Capsule())
                        .overlay(Capsule().strokeBorder(Tokens.accent.opacity(0.30), lineWidth: 1))
                }

                Spacer()

                if selectedTexture != nil {
                    previewModeControl
                }

                if previewMode == .model {
                    Button {
                        previewResetToken += 1
                        previewMode = .model
                    } label: {
                        Image(systemName: "scope")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(width: 26, height: 26)
                            .background(Color.black.opacity(0.34), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Centrar personaje")

                    modelMenu
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(selectedHeadline)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Tokens.textPrimary)
                            .lineLimit(2)
                        Text(selectedSubheadline)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .lineLimit(2)
                        HStack(spacing: 5) {
                            Image(systemName: previewMode == .texture ? "photo" : "hand.draw")
                                .font(.system(size: 8, weight: .semibold))
                            Text(previewMode == .texture ? "TOCA LA IMAGEN PARA VER EL DETALLE" : "ARRASTRA PARA GIRAR · SOLO HORIZONTAL")
                                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                                .kerning(0.6)
                        }
                        .foregroundStyle(Tokens.textTertiary)
                    }
                    Spacer(minLength: 4)
                    if let selectedTexture {
                        SkinTextureImageView(texture: selectedTexture)
                            .frame(width: 42, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Tokens.accent.opacity(0.45), lineWidth: 1)
                            )
                    }
                }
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
        .frame(maxWidth: .infinity)
        .frame(height: 382)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1)
        )
        .shadow(color: Tokens.accent.opacity(0.10), radius: 26, x: 0, y: 16)
    }

    private var modelMenu: some View {
        Menu {
            ForEach(SkinModelKind.allCases) { kind in
                Button {
                    modelKind = kind
                    previewMode = .model
                } label: {
                    if kind == modelKind {
                        Label("\(kind.title) · \(kind.subtitle)", systemImage: "checkmark")
                    } else {
                        Text("\(kind.title) · \(kind.subtitle)")
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(modelKind.title)
                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
            }
            .foregroundStyle(Tokens.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.34), in: Capsule())
        }
    }

    private var previewModeControl: some View {
        HStack(spacing: 2) {
            previewModeChip(title: "3D", icon: "cube", mode: .model)
            previewModeChip(title: "TEXTURA", icon: "photo", mode: .texture)
        }
        .padding(2)
        .background(Color.black.opacity(0.34), in: Capsule())
    }

    private func previewModeChip(title: String, icon: String, mode: SkinPreviewMode) -> some View {
        Button {
            previewMode = mode
        } label: {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 7, weight: .bold))
                Text(title)
                    .font(.system(size: 7, weight: .heavy, design: .monospaced))
            }
            .foregroundStyle(previewMode == mode ? Color.white : Tokens.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(previewMode == mode ? Tokens.accent : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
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

    // MARK: - Textures

    private var textureSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("TEXTURAS")
                        .font(Typography.micro)
                        .kerning(1.4)
                        .foregroundStyle(Tokens.textTertiary)
                    Text("Previews reales incluidas en la IPA")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
                Spacer()
                Text("\(SkinTextureCatalog.all.count) DISPONIBLES")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(SkinTextureCatalog.all) { texture in
                        textureCard(texture)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func textureCard(_ texture: SkinTexture) -> some View {
        let isSelected = selectedTextureID == texture.id
        return Button {
            textureDetail = texture
        } label: {
            ZStack(alignment: .bottomLeading) {
                SkinTextureImageView(texture: texture)
                    .frame(width: 158, height: 196)
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.88)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text(texture.subtitle)
                        .font(.system(size: 7.5, weight: .heavy, design: .monospaced))
                        .kerning(0.5)
                        .foregroundStyle(Tokens.accentHi)
                        .lineLimit(1)
                    Text(texture.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                .padding(10)

                if isSelected {
                    VStack {
                        HStack {
                            Spacer()
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(Tokens.accent, in: Circle())
                                .padding(7)
                        }
                        Spacer()
                    }
                }
            }
            .frame(width: 158, height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isSelected ? Tokens.accentHi : Tokens.stroke,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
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
            Text("Preview 3D local · Modelos y texturas reales de la IPA")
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

    private var selectedChangeCount: Int {
        SkinCatalog.categories.filter { category in
            !SkinCatalog.selectedOption(in: category, selection: selection).isDefault
        }.count
    }

    private var selectedHeadline: String {
        let names = SkinCatalog.categories.compactMap { category -> String? in
            let option = SkinCatalog.selectedOption(in: category, selection: selection)
            return option.isDefault ? nil : option.name
        }
        if let first = names.first { return first }
        return selectedTexture?.title ?? "Apariencia por defecto"
    }

    private var selectedSubheadline: String {
        let count = SkinCatalog.categories.filter { category in
            !SkinCatalog.selectedOption(in: category, selection: selection).isDefault
        }.count
        if count == 0, let selectedTexture {
            return "Textura \(selectedTexture.title) · \(textureBaseMessage)"
        }
        return count == 0 ? "Elige cabello, ropa, calzado y más." : "\(count) cambios seleccionados · listo para generar"
    }

    private var textureBaseMessage: String {
        "preview 2D real; el modelo OBJ no usa estas capturas como atlas UV"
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
        let game = state.containers.first(where: isFreeFire)
        let gameName = game?.name ?? "Free Fire"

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
            let url = try SkinSelectionExporter.export(
                selection: selection,
                model: modelKind,
                texture: selectedTexture
            )
            progress = 1
            try? await Task.sleep(nanoseconds: 220_000_000)
            let textureSuffix = selectedTexture.map { " · textura \($0.title)" } ?? ""
            message = "Selección generada para \(gameName)\(textureSuffix). Archivo: \(url.lastPathComponent). La inyección real requiere el motor de Skins conectado."
            messageOK = true
            state.appendLog("Skin preparada · \(selectedHeadline)\(textureSuffix) · \(gameName)", kind: .success)
        } catch {
            message = "No se pudo generar el archivo. Vuelve a intentarlo."
            messageOK = false
        }
        isInjecting = false
    }
}

// MARK: - Texture detail

private struct SkinTextureDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let texture: SkinTexture
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(texture.subtitle)
                                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                .kerning(1.1)
                                .foregroundStyle(Tokens.accentHi)
                            Text(texture.title)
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

                    SkinTextureImageView(texture: texture, contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: 460)
                        .background(Tokens.bgElevated, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )

                    Text(texture.detail)
                        .font(Typography.body)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !texture.targetFileName.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "doc.badge.gearshape")
                                .foregroundStyle(Tokens.textTertiary)
                            Text(texture.targetFileName)
                                .font(.system(size: 9, weight: .medium, design: .monospaced))
                                .foregroundStyle(Tokens.textTertiary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .padding(10)
                        .background(Tokens.input, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Button {
                        onSelect()
                    } label: {
                        HStack {
                            Image(systemName: isSelected ? "xmark.circle.fill" : "paintbrush.pointed.fill")
                            Text(isSelected ? "QUITAR TEXTURA" : "USAR ESTA TEXTURA")
                                .font(.system(size: 12, weight: .heavy))
                                .kerning(0.5)
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Tokens.buttonGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Text("La imagen se muestra tal cual viene en la IPA. El modelo OBJ usa sus propios mapas UV; esta captura no se puede aplicar como textura 3D sin el motor de wardrobe del juego.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
        }
    }
}

// MARK: - Fullscreen preview

private struct SkinFullPreview: View {
    @Environment(\.dismiss) private var dismiss
    let selection: [String: Int]
    let modelKind: SkinModelKind
    let texture: SkinTexture?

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
                ZStack {
                    if let texture {
                        GeometryReader { geo in
                            SkinTextureImageView(texture: texture)
                                .frame(width: geo.size.width, height: geo.size.height)
                                .blur(radius: 24)
                                .opacity(0.14)
                                .clipped()
                        }
                    }
                    SkinCharacterPreview(model: modelKind)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                }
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
                    if let texture {
                        HStack {
                            Text("TEXTURA")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(Tokens.textTertiary)
                            Spacer()
                            Text(texture.title)
                                .font(Typography.captionStrong)
                                .foregroundStyle(Tokens.accentHi)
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
