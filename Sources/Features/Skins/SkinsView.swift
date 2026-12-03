import SwiftUI
import WebKit

/// Pestaña Skins: estudio real con el preview 3D del motor original (WKWebView
/// servido por un HTTP local), catálogo real por categorías y botón
/// GENERAR/INYECTAR que escribe el skin en el contenedor de Free Fire.
struct SkinsView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var model = SkinsStudioModel()
    @ObservedObject private var engine = SkinWebEngine.shared

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    previewCard
                    if engine.previewDraws == false {
                        previewDiagnosticCard
                    }
                    if model.snapshot != nil {
                        versionCard
                        catalogCard
                        actionCard
                    } else {
                        engineCard
                    }
                    if let error = model.errorText,
                       model.snapshot != nil || !model.isBusy {
                        WarningBanner(text: error)
                    }
                    footer
                }
                .padding(.horizontal, Tokens.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 108)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity)
        .clipShape(Rectangle())
        .onAppear {
            // En la demo (y en las capturas de CI) no se descargan 38 MB solos:
            // el usuario pulsa «Preparar motor». En uso real se descarga al abrir.
            if !state.isDemoSession {
                model.prepare()
            }
        }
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
            subtitle: "Elige tu apariencia y genera el skin para tu cuenta."
        ) {
            HStack(spacing: 6) {
                Circle()
                    .fill(engineTint)
                    .frame(width: 5, height: 5)
                Text(engineLabel)
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(engineTint)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(engineTint.opacity(0.10), in: Capsule())
            .overlay(Capsule().strokeBorder(engineTint.opacity(0.35), lineWidth: 1))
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
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Tokens.bgElevated)

            RadialGradient(
                colors: [Tokens.accent.opacity(0.16), Color.clear],
                center: .top,
                startRadius: 4,
                endRadius: 280
            )

            if let webView = SkinWebEngine.shared.webView {
                SkinPreviewWebView(webView: webView)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            } else {
                previewPlaceholder
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if model.isBusy {
                VStack(spacing: 8) {
                    ProgressBar(value: min(max(model.progress, 0), 1))
                    Text(model.statusText)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 74)
                .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    StatusPill(text: previewTitle, kind: previewPillKind)
                    Spacer(minLength: 4)
                    if model.snapshot != nil {
                        Text(model.version.title)
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .kerning(0.8)
                            .foregroundStyle(Tokens.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.34), in: Capsule())
                            .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
                    }
                }
                Text(previewHeadline)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(2)
                Text(previewSubheadline)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(2)
                Text("ARRASTRA EL PERSONAJE PARA GIRARLO · EL MOTOR ES EL ORIGINAL")
                    .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                    .kerning(0.6)
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.72)],
                    startPoint: .center,
                    endPoint: .bottom
                )
            )
        }
        .frame(height: 400)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1)
        )
        .shadow(color: Tokens.accent.opacity(0.10), radius: 26, x: 0, y: 16)
    }

    private var previewPlaceholder: some View {
        VStack(spacing: 10) {
            Image(systemName: "tshirt")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Tokens.textTertiary)
            Text(model.isBusy ? "Cargando el motor de Skins…" : "Preview no disponible")
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textSecondary)
            if let failure = model.phase.failureMessage {
                Text(failure)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .lineLimit(3)
            }
            if model.phase.failureMessage != nil {
                SecondaryButton("Reintentar", systemImage: "arrow.clockwise") {
                    model.retry()
                }
                .frame(maxWidth: 220)
            } else if !model.isBusy && !state.isDemoSession {
                SecondaryButton("Preparar motor", systemImage: "arrow.down.circle") {
                    model.prepare()
                }
                .frame(maxWidth: 220)
            }
        }
        .padding(.vertical, 10)
    }

    private var previewTitle: String {
        if model.isBusy { return "CARGANDO" }
        if model.phase.failureMessage != nil { return "SIN PREVIEW" }
        return "3D · ALOK"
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
            return "Elige cabello, ropa, calzado y más para crear tu combinación."
        }
        return "\(changed.count) cambio\(changed.count == 1 ? "" : "s") seleccionado\(changed.count == 1 ? "" : "s") · listo para generar"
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
                Text("Puedes generar e inyectar el skin igualmente; si la preview sigue en blanco, pulsa Recargar.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                SecondaryButton("Recargar preview", systemImage: "arrow.clockwise") {
                    model.reloadPreview()
                }
            }
        }
    }

    // MARK: - Versión (NORMAL / MÁX)

    private var versionCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "JUEGO DE DESTINO")
                HStack(spacing: 8) {
                    versionChip(.normal)
                    versionChip(.max)
                }
                Text(
                    model.version == .normal
                        ? "Free Fire normal (com.dts.freefireth)."
                        : "Free Fire MAX (com.dts.freefiremax)."
                )
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
            }
        }
    }

    private func versionChip(_ value: SkinGameVersion) -> some View {
        let selected = model.version == value
        return Button {
            model.setVersion(value)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(value.title)
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(0.8)
                Text(value == .normal ? "Free Fire" : "Free Fire MAX")
                    .font(.system(size: 9, weight: .medium))
            }
            .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                selected ? Tokens.accent : Tokens.input,
                in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                    .strokeBorder(selected ? Color.white.opacity(0.18) : Tokens.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(model.isBusy)
    }

    // MARK: - Catálogo

    private var catalogCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    SectionLabel(text: "CATÁLOGO REAL")
                    Spacer()
                    Text("\(model.categories.reduce(0) { $0 + $1.availableItems(for: model.version).count }) OPCIONES")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(Tokens.textTertiary)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(model.categories) { category in
                            categoryChip(category)
                        }
                    }
                    .padding(.vertical, 2)
                }

                if let category = model.category(field: model.selectedField) {
                    VStack(spacing: 6) {
                        ForEach(model.availableItems(for: category)) { item in
                            optionRow(item, category: category)
                        }
                    }
                    Button {
                        model.resetSelection()
                    } label: {
                        Label("Restaurar apariencia", systemImage: "arrow.counterclockwise")
                            .font(Typography.captionStrong)
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isBusy)
                }
            }
        }
    }

    private func categoryChip(_ category: SkinCatalogCategory) -> some View {
        let selected = model.selectedField == category.field
        let current = model.selectedItem(in: category)
        return Button {
            model.open(field: category.field)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(category.title)
                    .font(.system(size: 10, weight: .heavy))
                Text(current?.displayName ?? "—")
                    .font(.system(size: 8, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: 108, alignment: .leading)
            }
            .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                selected ? Tokens.accent : Tokens.input,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(selected ? Color.white.opacity(0.16) : Tokens.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(model.isBusy)
    }

    private func optionRow(_ item: SkinEngineItem, category: SkinCatalogCategory) -> some View {
        let selected = model.selection[category.field] == item.globalIndex
        return Button {
            model.select(field: category.field, globalIndex: item.globalIndex)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: SkinCatalogSnapshot.fieldIcons[category.field] ?? "square.grid.2x2")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? Tokens.accentHi : Tokens.textTertiary)
                    .frame(width: 26, height: 26)
                    .background(
                        (selected ? Tokens.accentSoft : Tokens.input),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text(item.displayName)
                        .font(Typography.rowTitle)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                    if item.isDefault {
                        Text("POR DEFECTO")
                            .font(.system(size: 7.5, weight: .heavy, design: .monospaced))
                            .kerning(0.6)
                            .foregroundStyle(Tokens.textTertiary)
                    }
                }

                Spacer(minLength: 4)

                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? Tokens.accentSoft.opacity(0.7) : Tokens.bgElevated.opacity(0.4),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.35) : Tokens.separator, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.isBusy)
    }

    // MARK: - Acción

    private var actionCard: some View {
        VStack(spacing: 10) {
            if model.isBusy {
                VStack(spacing: 6) {
                    ProgressBar(value: min(max(model.progress, 0), 1))
                    HStack(spacing: 6) {
                        ProgressView()
                            .tint(Tokens.accentHi)
                            .scaleEffect(0.7)
                        Text(model.statusText)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                }
            }

            Button {
                model.generateAndInject()
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: model.isBusy ? "hourglass" : "wand.and.stars")
                        .font(.system(size: 15, weight: .semibold))
                    Text(model.isBusy ? "TRABAJANDO…" : "GENERAR E INYECTAR SKIN")
                        .font(.system(size: 12, weight: .heavy))
                        .kerning(0.6)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .bold))
                        .opacity(0.75)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    Tokens.buttonGradient,
                    in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: Tokens.accent.opacity(0.26), radius: 18, x: 0, y: 12)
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
                        Text(
                            model.isBusy
                                ? "Preparando el estudio…"
                                : (model.phase.failureMessage != nil ? "Motor no disponible" : "Motor en espera")
                        )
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
                    if model.phase.failureMessage != nil {
                        SecondaryButton("Reintentar", systemImage: "arrow.clockwise") {
                            model.retry()
                        }
                    } else {
                        SecondaryButton("Preparar motor", systemImage: "arrow.down.circle") {
                            model.prepare()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pie

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 7) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Tokens.warning)
                    .padding(.top, 1)
                Text("Modificar archivos del juego puede provocar el baneo de la cuenta. Usa una cuenta desechable y acepta el riesgo.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Los assets del motor se descargan en runtime y se guardan solo en este iPhone; no van dentro del IPA.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Al generar, JARVIS escribe el skin en el contenedor de \(model.versionTitle) (con copia de seguridad del original).")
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
