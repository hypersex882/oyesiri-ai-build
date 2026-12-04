import SwiftUI

/// Selector de Holo (0.10.17). Se abre desde la mini-tarjeta de Aim y sustituye
/// a la antigua pestaña «Holo Arma»: arte con su foto real, servidor, ajustes y
/// estado del Estudio, sin salir de la pantalla de partida.
struct HoloPickerSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    private var lockedByActiveSession: Bool {
        state.activationState.isActive && !state.canAddHoloWhileActive
    }

    private var lockedByForcedRestore: Bool {
        state.forceDeactivateAvailable
    }

    private var locked: Bool {
        lockedByActiveSession || lockedByForcedRestore
    }

    private var lockText: String {
        lockedByForcedRestore
            ? t("Primero fuerza la desactivación en Aim.")
            : t("Parches activos: desactiva en Aim para cambiar la selección.")
    }

    var body: some View {
        SheetShell(title: t("HOLO ARMA"), onClose: { dismiss() }) {
            Text(t("Elige el arte holográfico y el servidor. Se prepara al elegir."))
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if locked {
                lockBanner
            }

            if let syncLabel {
                syncRow(syncLabel)
            }

            SectionLabel(text: t("ARTE HOLO"))
            artCarousel

            SectionLabel(text: t("JUEGO"))
            gameRow

            if state.holoEnabled {
                SectionLabel(text: t("AJUSTES HOLO"))
                tuningSection
            }

            footer
        }
    }

    // MARK: - Arte

    private var artCarousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                noHoloTile
                ForEach(HoloArt.allCases) { art in
                    artTile(art)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var noHoloTile: some View {
        let selected = !state.holoEnabled
        return Button {
            selectNoHolo()
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Tokens.bgElevated)
                    Image(systemName: "slash.circle")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(Tokens.textTertiary)
                }
                .frame(width: 126, height: 84)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            selected ? Tokens.accent.opacity(0.7) : Tokens.stroke,
                            style: StrokeStyle(lineWidth: 1, dash: selected ? [] : [5, 4])
                        )
                )
                Text(t("SIN HOLO"))
                    .font(.system(size: 9.5, weight: .heavy))
                    .kerning(0.6)
                    .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    .lineLimit(1)
            }
            .padding(6)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.6) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.55 : 1)
        .accessibilityLabel(t("Sin holograma"))
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    private func artTile(_ art: HoloArt) -> some View {
        let selected = state.holoEnabled && state.selectedHoloArt == art
        return Button {
            selectArt(art)
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    HoloArtImage(asset: art.asset)
                        .scaledToFill()
                        .frame(width: 126, height: 84)
                        .clipped()
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .black))
                            .foregroundStyle(Color.white)
                            .frame(width: 17, height: 17)
                            .background(Tokens.accent, in: Circle())
                            .padding(4)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(selected ? art.accent.opacity(0.8) : Color.white.opacity(0.10), lineWidth: 1)
                )
                Text(art.title)
                    .font(.system(size: 9.5, weight: .heavy))
                    .kerning(0.5)
                    .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(6)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(selected ? art.accent.opacity(0.65) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.55 : 1)
        .accessibilityLabel("Arte \(art.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    // MARK: - Juego

    private var gameRow: some View {
        HStack(spacing: 10) {
            ForEach(HoloGame.allCases) { game in
                gameTile(game)
            }
        }
    }

    private func gameTile(_ game: HoloGame) -> some View {
        let selected = state.selectedHoloGame == game
        return Button {
            selectGame(game)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(game.title)
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(0.7)
                    .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                Text(t(game.subtitle))
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.6) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.55 : 1)
        .accessibilityLabel("Juego \(game.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    // MARK: - Ajustes

    private var tuningSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            tuningRow(label: t("VELOCIDAD"), value: $state.holoSpeed)
            tuningRow(label: t("INTENSIDAD"), value: $state.holoIntensity)
        }
    }

    private func tuningRow(label: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 9.5, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer(minLength: 8)
                Text(String(format: "%.1f×", value.wrappedValue))
                    .font(.system(size: 10, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tokens.textSecondary)
            }
            Slider(value: value, in: 0.5...2.0, step: 0.1) { editing in
                if !editing { schedulePrepare() }
            }
            .tint(state.selectedHoloArt.accent)
            .disabled(locked)
            .accessibilityLabel(label)
        }
    }

    // MARK: - Estado y pie

    private var syncLabel: String? {
        guard state.holoEnabled, state.remoteSession != nil, !state.isDemoSession else { return nil }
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

    private func syncRow(_ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var lockBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.warning)
                .padding(.top, 1)
            Text(lockText)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(Tokens.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Tokens.warning.opacity(0.28), lineWidth: 1)
        )
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if state.holoEnabled {
                Button {
                    selectNoHolo()
                    dismiss()
                } label: {
                    Text(t("QUITAR HOLO"))
                        .font(.system(size: 10.5, weight: .heavy))
                        .kerning(0.6)
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 42)
                        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(locked)
                .opacity(locked ? 0.55 : 1)
            }

            Button {
                dismiss()
            } label: {
                Text(t("LISTO"))
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(0.8)
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 42)
                    .background(Tokens.buttonGradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    // MARK: - Acciones

    private func selectNoHolo() {
        guard !locked else { return }
        state.holoEnabled = false
        schedulePrepare()
    }

    private func selectArt(_ art: HoloArt) {
        guard !locked else { return }
        state.holoEnabled = true
        state.selectedHoloArt = art
        schedulePrepare()
    }

    private func selectGame(_ game: HoloGame) {
        guard !locked else { return }
        state.selectedHoloGame = game
        if state.holoEnabled {
            schedulePrepare()
        }
    }

    private func schedulePrepare() {
        // La preparación necesita sesión del Estudio; en demo o sin sesión el
        // cambio se guarda y se prepara al entrar en una sesión real.
        guard !state.isDemoSession, state.remoteSession != nil else { return }
        state.scheduleActivationPrepare()
    }
}
