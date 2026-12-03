import SwiftUI
import WebKit

/// Pestaña Skins: estudio 3D con el motor original de la app de referencia
/// (WKWebView servido por un HTTP local), catálogo real por categorías y botón
/// GENERAR/INYECTAR que escribe el skin en el contenedor de Free Fire.
struct SkinsView: View {
    @EnvironmentObject private var state: AppState
    @StateObject private var model = SkinsStudioModel()
    @ObservedObject private var engine = SkinWebEngine.shared

    var body: some View {
        ZStack {
            AppBackground()
            // Ancho fijado EXACTAMENTE al viewport: el contenido no puede ser
            // más ancho que la pantalla, así que el ScrollView no puede
            // desplazarse lateralmente (ni por rebote) aunque un hijo lo pida.
            GeometryReader { geo in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        previewCard
                        if engine.previewDraws == false {
                            previewDiagnosticCard
                        }
                        if model.snapshot != nil {
                            catalogCard
                            actionCard
                        } else {
                            engineCard
                        }
                        footer
                    }
                    .padding(.horizontal, Tokens.screenPadding)
                    .padding(.top, 10)
                    .padding(.bottom, 110)
                    .frame(width: geo.size.width, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
                .clipped()
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(Rectangle())
        .onAppear { model.prepare() }
        .onChange(of: model.phase) { _, phase in
            handlePhaseChange(phase)
        }
        .tint(Tokens.accent)
    }

    // MARK: - Cabecera

    private var header: some View {
        ScreenHeader(
            eyebrow: "ESTUDIO 3D",
            title: "Skins",
            subtitle: "Diseña tu apariencia y genera el skin para tu cuenta."
        ) {
            HStack(spacing: 6) {
                Circle()
                    .fill(engineTint)
                    .frame(width: 6, height: 6)
                    .shadow(color: engineTint.opacity(0.8), radius: 4)
                Text(engineLabel)
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.1)
                    .foregroundStyle(engineTint)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(engineTint.opacity(0.10), in: Capsule())
            .overlay(Capsule().strokeBorder(engineTint.opacity(0.32), lineWidth: 1))
        }
    }

    private var engineLabel: String {
        if model.snapshot != nil, model.phase.isReady { return "MOTOR LISTO" }
        if model.isBusy { return "PREPARANDO" }
        if model.phase.failureMessage != nil { return "SIN MOTOR" }
        return "EN ESPERA"
    }

    private var engineTint: Color {
        if model.snapshot != nil, model.phase.isReady { return Tokens.success }
        if model.isBusy { return Tokens.accentHi }
        if model.phase.failureMessage != nil { return Tokens.warning }
        return Tokens.textTertiary
    }

    // MARK: - Preview

    private var previewCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Tokens.bgElevated)

            if let webView = SkinWebEngine.shared.webView {
                SkinPreviewWebView(webView: webView)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // El motor consume arrastres (gira el muñeco / desplaza el
                    // canvas). Lo dejamos inerte: así el preview no se mueve ni
                    // de lado a lado y el gesto pasa a la página (scroll vertical).
                    .allowsHitTesting(false)
            } else {
                placeholderPreview
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Viñeta inferior para integrar la info sobre el canvas.
            VStack {
                Spacer()
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.78)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 128)
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            // Info de estado flotante.
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center) {
                    StatusPill(text: previewStatus, kind: previewPillKind)
                    Spacer(minLength: 8)
                    if model.snapshot != nil {
                        HStack(spacing: 6) {
                            Image(systemName: "person.fill")
                                .font(.system(size: 8, weight: .bold))
                            Text("ALOK 3D")
                                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                .kerning(0.9)
                        }
                        .foregroundStyle(Tokens.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.38), in: Capsule())
                        .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))

                        Text(model.version.title)
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .kerning(0.9)
                            .foregroundStyle(Tokens.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Tokens.accent.opacity(0.82), in: Capsule())
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 3) {
                    Text(previewHeadline)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(previewSubheadline)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(16)

            if model.isBusy {
                VStack {
                    Spacer()
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(Tokens.accentHi)
                            .scaleEffect(0.8)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.statusText)
                                .font(Typography.captionStrong)
                                .foregroundStyle(Tokens.textPrimary)
                                .lineLimit(1)
                            ProgressBar(value: min(max(model.progress, 0), 1))
                                .frame(width: 150)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Tokens.stroke, lineWidth: 1)
                    )
                    .padding(.bottom, 16)
                }
                .transition(.opacity)
            }
        }
        .frame(height: 430)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1)
        )
        .shadow(color: Tokens.accent.opacity(0.12), radius: 28, x: 0, y: 18)
    }

    private var placeholderPreview: some View {
        VStack(spacing: 12) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 36, weight: .ultraLight))
                .foregroundStyle(Tokens.textTertiary)
            Text(model.isBusy ? "Preparando el estudio…" : "Preview no disponible")
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textSecondary)
            if let failure = model.phase.failureMessage {
                Text(failure)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 28)
            }
            if !model.isBusy {
                SecondaryButton("Reintentar", systemImage: "arrow.clockwise") {
                    model.retry()
                }
                .frame(maxWidth: 220)
            }
        }
    }

    private var previewStatus: String {
        if model.isBusy { return "CARGANDO" }
        if model.phase.failureMessage != nil { return "SIN PREVIEW" }
        return "VISTA PREVIA"
    }

    private var previewPillKind: PillKind {
        if model.isBusy { return .accent }
        if model.phase.failureMessage != nil { return .warn }
        return .ok
    }

    private var previewHeadline: String {
        let changed = model.changedSelectionSummary
        if let first = changed.first {
            return first.value
        }
        return "Apariencia por defecto"
    }

    private var previewSubheadline: String {
        let changed = model.changedSelectionSummary
        if changed.isEmpty {
            return "Elige cabello, ropa y accesorios para crear tu combinación."
        }
        return "\(changed.count) cambio\(changed.count == 1 ? "" : "s") · listo para generar"
    }

    // MARK: - Diagnóstico de la preview

    private var previewDiagnosticCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "display.trianglebadge.exclamationmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.warning)
                    Text("PREVIEW 3D SIN IMAGEN")
                        .font(Typography.micro)
                        .kerning(1.2)
                        .foregroundStyle(Tokens.warning)
                }
                Text(engine.previewDetail.isEmpty
                     ? "El motor cargó pero el canvas 3D no está dibujando el personaje."
                     : "Diagnóstico: \(engine.previewDetail)")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                SecondaryButton("Recargar preview", systemImage: "arrow.clockwise") {
                    model.reloadPreview()
                }
            }
        }
    }

    // MARK: - Catálogo y versiones

    private var catalogCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                // Juego de destino
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "JUEGO DE DESTINO")
                    HStack(spacing: 8) {
                        versionChip(.normal)
                        versionChip(.max)
                    }
                }

                Divider()
                    .overlay(Tokens.separator)

                // Catálogo
                HStack(alignment: .firstTextBaseline) {
                    SectionLabel(text: "CATÁLOGO")
                    Spacer()
                    Text("\(model.categories.reduce(0) { $0 + $1.availableItems(for: model.version).count }) OPCIONES")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(Tokens.textTertiary)
                }

                // Sin ScrollView horizontal: las categorías se reparten en
                // filas y no se pueden arrastrar de lado a lado.
                FlowLayout(spacing: 7, lineSpacing: 7) {
                    ForEach(model.categories) { category in
                        categoryChip(category)
                    }
                }
                .padding(.vertical, 2)

                if let category = model.category(field: model.selectedField) {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 7),
                            GridItem(.flexible(), spacing: 7)
                        ],
                        spacing: 7
                    ) {
                        ForEach(model.availableItems(for: category)) { item in
                            optionChip(item, category: category)
                        }
                    }

                    HStack {
                        Spacer()
                        Button {
                            model.resetSelection()
                        } label: {
                            Label("Restaurar", systemImage: "arrow.counterclockwise")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Tokens.textTertiary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Tokens.input, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(model.isBusy)
                    }
                }
            }
        }
    }

    private func versionChip(_ value: SkinGameVersion) -> some View {
        let selected = model.version == value
        return Button {
            model.setVersion(value)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: value == .normal ? "flame.fill" : "flame")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? Color.white : Tokens.textTertiary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(value.title)
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(0.8)
                    Text(value == .normal ? "Free Fire" : "Free Fire MAX")
                        .font(.system(size: 8, weight: .medium))
                        .opacity(0.75)
                }
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white)
                }
            }
            .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(
                selected ? Tokens.accent : Tokens.input,
                in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                    .strokeBorder(selected ? Color.white.opacity(0.16) : Tokens.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(model.isBusy)
    }

    private func categoryChip(_ category: SkinCatalogCategory) -> some View {
        let selected = model.selectedField == category.field
        return Button {
            model.open(field: category.field)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: SkinCatalogSnapshot.fieldIcons[category.field] ?? "square.grid.2x2")
                    .font(.system(size: 10, weight: .semibold))
                Text(category.title.uppercased())
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(0.6)
            }
            .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                selected ? Tokens.accent : Tokens.input,
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(selected ? Color.white.opacity(0.16) : Tokens.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(model.isBusy)
    }

    private func optionChip(_ item: SkinEngineItem, category: SkinCatalogCategory) -> some View {
        let selected = model.selection[category.field] == item.globalIndex
        return Button {
            model.select(field: category.field, globalIndex: item.globalIndex)
        } label: {
            HStack(spacing: 7) {
                Circle()
                    .fill(selected ? Tokens.accentHi : Tokens.textTertiary.opacity(0.35))
                    .frame(width: 5, height: 5)
                Text(item.displayName)
                    .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Tokens.accentHi)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? Tokens.accentSoft.opacity(0.55) : Tokens.bgElevated.opacity(0.35),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.4) : Tokens.separator, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.isBusy)
    }

    // MARK: - Acción

    private var actionCard: some View {
        VStack(spacing: 10) {
            Button {
                model.generateAndInject()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: model.isBusy ? "hourglass" : "sparkles")
                        .font(.system(size: 16, weight: .semibold))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.isBusy ? "PROCESANDO…" : "GENERAR E INYECTAR SKIN")
                            .font(.system(size: 12, weight: .heavy))
                            .kerning(0.6)
                        Text(model.isBusy ? model.statusText : "Se escribirá en \(model.versionTitle)")
                            .font(.system(size: 9, weight: .medium))
                            .opacity(0.8)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                        .opacity(0.8)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(
                    Tokens.buttonGradient,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: Tokens.accent.opacity(0.30), radius: 20, x: 0, y: 12)
            }
            .buttonStyle(.plain)
            .disabled(model.isBusy || !model.phase.isReady)
            .opacity((model.isBusy || !model.phase.isReady) ? 0.55 : 1)

            if case .success(let text) = model.phase {
                statusBanner(text, ok: true)
            } else if let failure = model.phase.failureMessage, model.snapshot != nil {
                statusBanner(failure, ok: false)
            } else if let message = model.errorText, model.snapshot != nil {
                statusBanner(message, ok: false)
            }
        }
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

    // MARK: - Motor (antes de tener catálogo)

    private var engineCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("MOTOR DE SKINS")
                            .font(Typography.micro)
                            .kerning(1.4)
                            .foregroundStyle(Tokens.textTertiary)
                        Text(model.isBusy ? "Preparando el estudio…" : "Motor no disponible")
                            .font(Typography.cardTitle)
                            .foregroundStyle(Tokens.textPrimary)
                    }
                    Spacer()
                    if model.isBusy {
                        ProgressView()
                            .tint(Tokens.accentHi)
                    }
                }
                if model.isBusy {
                    ProgressBar(value: min(max(model.progress, 0), 1))
                }
                Text(model.statusText)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(model.cacheInfoText)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                if !model.isBusy {
                    SecondaryButton("Reintentar", systemImage: "arrow.clockwise") {
                        model.retry()
                    }
                }
            }
        }
    }

    // MARK: - Pie

    private var footer: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top, spacing: 7) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
                    .padding(.top, 1)
                Text("El skin se escribe en el contenedor de \(model.versionTitle) con copia de seguridad del archivo original.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Los assets del motor se descargan la primera vez y quedan en caché en este iPhone.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
    }

    // MARK: - Efectos de fase

    private func handlePhaseChange(_ phase: SkinsStudioModel.Phase) {
        switch phase {
        case .success(let text):
            state.appendLog("Skins · \(text)", kind: .success)
            state.showToast(text, style: .success)
        case .failure(let text):
            state.appendLog("Skins · \(text)", kind: .warning)
            state.showToast(text, style: .error)
        default:
            break
        }
    }
}
