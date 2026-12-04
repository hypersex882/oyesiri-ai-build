import SwiftUI
import UIKit

/// Mini-tarjeta de Holo dentro de la pantalla Aim (0.10.19).
///
/// Es un **ciclo directo**: cada toque cambia de holograma mostrando su foto
/// completa (sin recortes), sin abrir ninguna configuración.
/// Secuencia: `SIN HOLO → HOLO VERDE → FUEGO → CALAVERA → SANGRE → HALOWEN → SIN HOLO`.
/// No incluye botón de activación: el Holo se activa con el flujo normal de la
/// app (ATAJOS/voz, «Abrir Free Fire» o el botón AIM · 40 %).
struct HoloMiniCard: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            cycleHolo()
        } label: {
            HStack(spacing: 12) {
                artwork
                VStack(alignment: .leading, spacing: 3) {
                    titleRow
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 6)
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(state.holoEnabled ? Tokens.accentHi : Tokens.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: 78)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(cardBorder)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.7 : 1)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(t("Toca para cambiar de holo"))
    }

    // MARK: - Arte (foto completa, sin recortes)

    private var artwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Tokens.bgElevated)
                .frame(width: 104, height: 58)

            if state.holoEnabled {
                HoloArtImage(asset: state.selectedHoloArt.asset)
                    .scaledToFit()
                    .frame(width: 100, height: 54)
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    state.holoEnabled
                        ? state.selectedHoloArt.accent.opacity(0.55)
                        : Tokens.textTertiary.opacity(0.45),
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: state.holoEnabled ? [] : [4, 3]
                    )
                )
        )
        .overlay(alignment: .topTrailing) {
            if locked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Tokens.warning)
                    .padding(3)
                    .background(Tokens.bgElevated, in: Circle())
                    .padding(3)
            }
        }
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
            Spacer(minLength: 0)
        }
    }

    private var subtitle: String {
        if !state.holoEnabled {
            return t("Toca para cambiar de holo")
        }
        if locked {
            return lockText
        }
        return "\(state.selectedHoloGame.title) · \(t("VELOCIDAD")) \(formatted(state.holoSpeed))× · \(t("INTENSIDAD")) \(formatted(state.holoIntensity))×"
    }

    private func formatted(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private var accessibilityText: String {
        if state.holoEnabled {
            return "Holo \(state.selectedHoloArt.title). Toca para cambiar al siguiente"
        }
        return "Sin holo. Toca para poner un holograma"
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

    // MARK: - Acción: ciclo directo de hologramas

    private func cycleHolo() {
        guard !locked else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        if !reduceMotion {
            withAnimation(.easeInOut(duration: 0.18)) {
                advanceHolo()
            }
        } else {
            advanceHolo()
        }
        schedulePrepare()
    }

    private func advanceHolo() {
        guard state.holoEnabled,
              let index = HoloArt.allCases.firstIndex(of: state.selectedHoloArt) else {
            // Sin holo → primer arte.
            state.holoEnabled = true
            state.selectedHoloArt = .verde
            return
        }
        let next = index + 1
        if next < HoloArt.allCases.count {
            state.selectedHoloArt = HoloArt.allCases[next]
        } else {
            // Después del último arte → sin holo.
            state.holoEnabled = false
        }
    }

    private func schedulePrepare() {
        guard !state.isDemoSession, state.remoteSession != nil else { return }
        state.scheduleActivationPrepare()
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
