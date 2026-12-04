import SwiftUI

/// Mini-tarjeta de Holo dentro de la pantalla Aim (0.10.18).
///
/// Es solo un **selector**: por defecto muestra `SIN HOLO` y al tocarla abre la
/// hoja con la misma configuración de Holo (arte con su foto, servidor y
/// ajustes). No incluye botón de activación: el Holo se activa con el flujo
/// normal de la app (ATAJOS/voz, «Abrir Free Fire» o el botón AIM · 40 %).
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
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Tokens.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: 64)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(cardBorder)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.holoEnabled
            ? "Holo \(state.selectedHoloArt.title). Toca para cambiarlo"
            : "Sin holo. Toca para elegir un holograma")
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
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(state.selectedHoloArt.accent.opacity(0.55), lineWidth: 1)
                    )
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Tokens.bgElevated)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Tokens.textTertiary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                Tokens.textTertiary.opacity(0.45),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                            )
                    )
            }
            if locked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Tokens.warning)
                    .padding(3)
                    .background(Tokens.bgElevated, in: Circle())
                    .offset(x: 15, y: 15)
            }
        }
        .frame(width: 44, height: 44)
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
