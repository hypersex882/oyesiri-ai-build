import SwiftUI

/// Mini-tarjeta de Holo dentro de la pantalla Aim (0.10.17).
///
/// Sustituye a la antigua pestaña «Holo Arma»: por defecto muestra `SIN HOLO`;
/// al tocarla abre el selector con las fotos reales de los 5 artes. El botón
/// `ACTIVAR HOLO` conserva el ritual en frío (Holo escrito con Free Fire
/// cerrado) sin añadir pasos.
struct HoloMiniCard: View {
    @EnvironmentObject private var state: AppState
    @State private var showPicker = false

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
        HStack(spacing: 10) {
            Button {
                showPicker = true
            } label: {
                HStack(spacing: 10) {
                    thumbnail
                    VStack(alignment: .leading, spacing: 3) {
                        titleRow
                        Text(subtitle)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.holoEnabled
                ? "Holo \(state.selectedHoloArt.title). Toca para cambiarlo"
                : "Sin holo. Toca para elegir un holograma")

            if state.holoEnabled {
                activateButton
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(cardBorder)
        .sheet(isPresented: $showPicker) {
            HoloPickerSheet()
                .environmentObject(state)
        }
    }

    // MARK: - Contenido

    private var thumbnail: some View {
        ZStack {
            if state.holoEnabled {
                HoloArtImage(asset: state.selectedHoloArt.asset)
                    .scaledToFill()
                    .frame(width: 46, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(state.selectedHoloArt.accent.opacity(0.55), lineWidth: 1)
                    )
            } else {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Tokens.bgElevated)
                    .frame(width: 46, height: 46)
                    .overlay(
                        Image(systemName: "sparkles")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Tokens.textTertiary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                Tokens.textTertiary.opacity(0.45),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                            )
                    )
            }
            if locked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Tokens.warning)
                    .padding(4)
                    .background(Tokens.bgElevated, in: Circle())
                    .offset(x: 16, y: 16)
            }
        }
        .frame(width: 46, height: 46)
    }

    private var titleRow: some View {
        HStack(spacing: 6) {
            Text(state.holoEnabled ? state.selectedHoloArt.title : t("SIN HOLO"))
                .font(.system(size: 11.5, weight: .heavy))
                .kerning(0.8)
                .foregroundStyle(state.holoEnabled ? Tokens.textPrimary : Tokens.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let status = statusPill {
                status
            }
        }
    }

    private var subtitle: String {
        if !state.holoEnabled {
            return t("Añade un holograma al Aim")
        }
        if locked {
            return lockText
        }
        return "\(state.selectedHoloGame.title) · \(t("VELOCIDAD")) \(formatted(state.holoSpeed))× · \(t("INTENSIDAD")) \(formatted(state.holoIntensity))×"
    }

    private func formatted(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private var statusPill: AnyView? {
        guard state.holoEnabled else { return nil }
        let text: String
        let tint: Color
        if state.activationState == .active && state.activeIncludesHolo {
            text = t("ACTIVO")
            tint = Tokens.success
        } else {
            switch state.activationState {
            case .preparing, .activating:
                text = t("PREPARANDO…")
                tint = Tokens.warning
            case .ready:
                text = t("PREPARADO")
                tint = Tokens.warning
            case .failed, .unsupported:
                text = t("REINTENTAR")
                tint = Tokens.danger
            default:
                text = t("LISTO PARA ACTIVAR")
                tint = Tokens.textTertiary
            }
        }
        return AnyView(
            Text(text)
                .font(.system(size: 8, weight: .heavy))
                .kerning(0.6)
                .foregroundStyle(tint)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(tint.opacity(0.12), in: Capsule())
                .overlay(Capsule().strokeBorder(tint.opacity(0.30), lineWidth: 0.8))
        )
    }

    // MARK: - CTA de activación (ritual en frío)

    private var activateButton: some View {
        let activeHolo = state.activationState == .active && state.activeIncludesHolo
        let busy = state.activationState.isBusy
        let blocked = busy
            || activeHolo
            || state.forceDeactivateAvailable
            || !state.holoEnabled

        return Button {
            state.activateHoloOnly()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: activeHolo ? "checkmark.circle.fill" : "sparkles")
                    .font(.system(size: 13, weight: .bold))
                Text(activeHolo ? t("ACTIVO") : t("ACTIVAR HOLO"))
                    .font(.system(size: 7.5, weight: .heavy))
                    .kerning(0.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(Color.white)
            .frame(width: 74, height: 46)
            .background(
                activeHolo
                    ? AnyShapeStyle(Tokens.success)
                    : AnyShapeStyle(Tokens.buttonGradient),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(blocked)
        .opacity(blocked ? 0.55 : 1)
        .accessibilityLabel(activeHolo ? "Holo activo" : "Activar Holo")
    }

    // MARK: - Estilo

    private var cardBackground: Color {
        state.holoEnabled ? Tokens.surfaceStrong : Tokens.surface
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(
                state.holoEnabled
                    ? Tokens.accent.opacity(0.35)
                    : Tokens.stroke,
                style: StrokeStyle(
                    lineWidth: 1,
                    dash: state.holoEnabled ? [] : [5, 4]
                )
            )
    }
}
