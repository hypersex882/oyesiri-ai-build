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

/// Pestaña Holo Arma: configuración conectada al servidor del Estudio.
/// Las imágenes y nombres salen de las tarjetas de la web; el paquete se genera
/// en el servidor y nunca se almacena en el dispositivo.
struct HoloArmView: View {
    @EnvironmentObject private var state: AppState

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    @State private var selectedArt: HoloArt = .verde
    @State private var selectedGame: HoloGame = .normal

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                if optionLocked {
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Tokens.warning)
                            .padding(.top, 1)
                        Text(t(lockReason))
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                previewCard
                gameSection
                    .disabled(optionLocked)
                    .opacity(optionLocked ? 0.55 : 1)
                artSection
                    .disabled(optionLocked)
                    .opacity(optionLocked ? 0.55 : 1)
                if state.holoEnabled {
                    tuningSection
                        .disabled(optionLocked)
                        .opacity(optionLocked ? 0.55 : 1)
                }
                holoActivateButton
                footnote
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            selectedArt = state.selectedHoloArt
            selectedGame = state.selectedHoloGame
        }
        .onChange(of: selectedArt) { _ in scheduleHoloSync() }
        .onChange(of: selectedGame) { _ in scheduleHoloSync() }
    }

    /// Botón HOLO: activa SOLO el holograma (aunque en Aim tengas un Aim
    /// elegido). Ritual: FF cerrado → este botón → entrar → pinta.
    private var holoActivateButton: some View {
        let activeHolo = state.activationState == .active && state.activeIncludesHolo
        let busy = state.activationState.isBusy
        let titleKey: String = {
            switch state.activationState {
            case .preparing: return "PREPARANDO…"
            case .activating: return "ACTIVANDO…"
            case .deactivating: return "DESACTIVANDO…"
            case .failed: return "REINTENTAR"
            case .ready where !activeHolo: return "ACTIVAR HOLO"
            case .active where activeHolo: return "HOLO ACTIVO"
            default: return "ACTIVAR HOLO"
            }
        }()
        let blocked = busy
            || !state.holoEnabled
            || state.forceDeactivateAvailable
            || (state.activationState == .active && activeHolo)
        return Button {
            state.activateHoloOnly()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: activeHolo ? "checkmark.circle.fill" : "sparkles")
                    .font(.system(size: 14, weight: .bold))
                Text(t(titleKey))
                    .font(.system(size: 12, weight: .heavy))
                    .kerning(1.0)
                Spacer(minLength: 0)
                if busy {
                    ProgressView().controlSize(.small).tint(.white)
                }
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .background(
                activeHolo
                    ? AnyShapeStyle(Tokens.success)
                    : AnyShapeStyle(Tokens.buttonGradient),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(blocked)
        .opacity(blocked ? 0.55 : 1)
        .accessibilityLabel(t(titleKey))
        .accessibilityHint("Activa solo el holograma; el Aim se añade después con AIM al 40%")
    }

    /// En PREPARADO no bloquea: cambiar la selección de Holo invalida el
    /// paquete y el motor re-prepara solo. Con sesión ACTIVA solo se
    /// desbloquea si aún no hay Holo (adición pura al 40%; el Holo recién
    /// añadido solo pintará con FF cerrado). Con restauración forzada
    /// pendiente, siempre bloqueado.
    private var optionLocked: Bool {
        if state.forceDeactivateAvailable { return true }
        if state.activationState.isActive { return !state.canAddHoloWhileActive }
        return false
    }

    private var lockReason: String {
        state.forceDeactivateAvailable
            ? "Primero fuerza la desactivación en Aim."
            : "Parches activos: desactiva en Aim para cambiar la selección."
    }

    /// Valor del tag AIM de la preview: la zona elegida en la pestaña Aim o
    /// NINGUNO — así se ve en Holo si la activación llevará Aim + Holo.
    private var aimTagValue: String {
        state.selectedAim == .none ? t("NINGUNO") : t(state.selectedAim.title)
    }

    private func scheduleHoloSync() {
        // onAppear sincroniza selectedArt/selectedGame con AppState; onChange no
        // debe preparar si el valor ya coincide.
        guard state.selectedHoloArt != selectedArt
            || state.selectedHoloGame != selectedGame else { return }
        state.selectedHoloArt = selectedArt
        state.selectedHoloGame = selectedGame
        guard !state.isDemoSession, state.remoteSession != nil else { return }
        state.scheduleActivationPrepare()
    }

    private var holoStatusText: String? {
        if !state.holoEnabled { return t("Sin holograma: solo se aplicará el Aim.") }

        guard state.remoteSession != nil, !state.isDemoSession else { return nil }
        switch state.holoSync {
        case .idle:
            return t("Configuración sincronizada")
        case .syncing:
            return t("Procesando en el servidor…")
        case .applied:
            return t("Aplicado en el servidor")
        case .failed(let message):
            return message
        }
    }

    private var holoStatusIcon: String {
        if !state.holoEnabled { return "slash.circle" }
        switch state.holoSync {
        case .idle: return "checkmark.circle"
        case .syncing: return "arrow.triangle.2.circlepath"
        case .applied: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var holoStatusTint: Color {
        if !state.holoEnabled { return Tokens.textTertiary }
        switch state.holoSync {
        case .idle: return Tokens.textTertiary
        case .syncing: return Tokens.accentHi
        case .applied: return Tokens.success
        case .failed: return Tokens.warning
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "HOLO LAB",
            title: "Holo Arma",
            subtitle: "Selecciona el arte y el servidor de destino."
        ) {
            serverPill
        }
    }

    @ViewBuilder
    private var serverPill: some View {
        if state.remoteSession != nil, !state.isDemoSession {
            HStack(spacing: 5) {
                Circle()
                    .fill(Tokens.success)
                    .frame(width: 5, height: 5)
                Text("SERVER")
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.2)
                    .foregroundStyle(Tokens.success)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Tokens.success.opacity(0.10), in: Capsule())
            .overlay(Capsule().strokeBorder(Tokens.success.opacity(0.35), lineWidth: 1))
        }
    }

    // MARK: - Vista previa con la imagen real del Estudio

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: t("VISTA PREVIA"))
                Spacer()
                Text(state.holoEnabled ? selectedArt.title : t("SIN HOLO"))
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(state.holoEnabled ? selectedArt.accent : Tokens.textTertiary)
            }

            ZStack(alignment: .topLeading) {
                Color(red: 0.015, green: 0.02, blue: 0.04)
                if state.holoEnabled {
                    HoloArtImage(asset: selectedArt.asset)
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    scanlineOverlay
                    hud
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "slash.circle")
                            .font(.system(size: 30, weight: .light))
                            .foregroundStyle(Tokens.textTertiary)
                        Text(t("SIN HOLO"))
                            .font(.system(size: 10, weight: .heavy))
                            .kerning(1.4)
                            .foregroundStyle(Tokens.textTertiary)
                        Text(t("Solo se aplicará el AIM seleccionado."))
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(Tokens.textTertiary.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1.1)
            )
            .shadow(color: (state.holoEnabled ? selectedArt.accent : Color.black).opacity(0.28), radius: 22, x: 0, y: 12)

            HStack(spacing: 10) {
                metaTag("ARTE", state.holoEnabled ? selectedArt.title : t("NINGUNO"))
                metaTag("JUEGO", selectedGame.title)
                metaTag("AIM", aimTagValue)
            }

            if let status = holoStatusText {
                HStack(spacing: 6) {
                    Image(systemName: holoStatusIcon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(holoStatusTint)
                    Text(status)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .padding(.top, 1)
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
                Spacer()
                hudChip(selectedArt.title)
            }
            Spacer()
            HStack {
                hudChip(t("PREVIEW"))
                Spacer()
                if let status = holoStatusText {
                    hudChip(status)
                }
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
            SectionLabel(text: t("ARTE HOLO"))
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                noHoloCard
                ForEach(HoloArt.allCases) { art in
                    artCard(art)
                }
            }
        }
    }

    private var noHoloCard: some View {
        let selected = !state.holoEnabled
        return Button {
            state.holoEnabled = false
            state.scheduleActivationPrepare()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        Color(red: 0.035, green: 0.03, blue: 0.05)
                        VStack(spacing: 4) {
                            Image(systemName: "slash.circle")
                                .font(.system(size: 18, weight: .light))
                                .foregroundStyle(Tokens.textTertiary)
                            Text(t("SIN HOLO"))
                                .font(.system(size: 7, weight: .heavy))
                                .kerning(0.8)
                                .foregroundStyle(Tokens.textTertiary)
                        }
                    }
                    .frame(height: 64)
                    .frame(maxWidth: .infinity)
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
                Text(t("NINGUNO"))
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
                    .strokeBorder(selected ? Tokens.accent.opacity(0.75) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t("Sin holograma"))
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    private func artCard(_ art: HoloArt) -> some View {
        let selected = state.holoEnabled && art == selectedArt
        return Button {
            state.holoEnabled = true
            withAnimation(.easeOut(duration: 0.16)) { selectedArt = art }
            // Si se toca el arte que ya estaba seleccionado (el primer HOLO
            // VERDE por defecto), onChange no dispara; preparar explícitamente.
            state.selectedHoloArt = art
            state.selectedHoloGame = selectedGame
            state.scheduleActivationPrepare()
            // `onChange(of: selectedArt)` ya llama a scheduleHoloSync(); evitar
            // un segundo schedule por toque.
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

    // MARK: - Ajustes del holograma (velocidad / intensidad)

    private var tuningSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: t("AJUSTES HOLO"))
            tuningRow(label: t("VELOCIDAD"), value: state.holoSpeed, valueBinding: $state.holoSpeed)
            tuningRow(label: t("INTENSIDAD"), value: state.holoIntensity, valueBinding: $state.holoIntensity)
        }
    }

    private func tuningRow(label: String, value: Double, valueBinding: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer(minLength: 8)
                Text(String(format: "%.1f×", value))
                    .font(.system(size: 10, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tokens.textSecondary)
            }
            // Preparar solo al soltar: mientras se arrastra no se lanzan
            // rondas de red al servidor del Estudio.
            Slider(value: valueBinding, in: 0.5...2.0, step: 0.1) { editing in
                if !editing { state.scheduleActivationPrepare() }
            }
            .tint(selectedArt.accent)
            .accessibilityLabel(label)
        }
    }

    // MARK: - Juego

    private var gameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: t("JUEGO"))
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
                    Text(t(game.title))
                        .font(.system(size: 11, weight: .heavy))
                        .kerning(0.8)
                        .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    Text(t(game.subtitle))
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

    private var footnote: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
            Text(t("Procesado en el servidor del Estudio. No se almacenan parches ni archivos en el dispositivo."))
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
