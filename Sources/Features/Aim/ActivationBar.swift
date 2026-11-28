import SwiftUI

/// Barra de activación: botones ACTIVAR/DESACTIVAR y micrófono para voz.
struct ActivationBar: View {
    @EnvironmentObject private var state: AppState

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    private var stateColor: Color {
        switch state.activationState {
        case .active: return Tokens.success
        case .ready: return Tokens.warning
        case .failed, .unsupported: return Tokens.danger
        case .preparing, .activating, .deactivating: return Tokens.warning
        case .inactive: return Tokens.textTertiary
        }
    }

    private var stateIcon: String {
        switch state.activationState {
        case .active: return "bolt.fill"
        case .ready: return "checkmark.seal.fill"
        case .failed, .unsupported: return "exclamationmark.triangle.fill"
        case .preparing, .activating, .deactivating: return "arrow.triangle.2.circlepath"
        case .inactive: return "circle"
        }
    }

    /// Solo se puede desactivar lo que de verdad está escrito en el juego.
    private var canDeactivate: Bool {
        state.activationState == .active
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                activateButton
                deactivateButton
                voiceButton
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: stateIcon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(stateColor)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t(state.activationState.titleKey))
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(1.1)
                        .foregroundStyle(stateColor)
                    Text(state.hasActivationSelection ? t(state.activationState.detailKey) : t("Selecciona un Aim o un Holo para preparar el paquete."))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if state.activationState.isReady {
                discardButton
            }
        }
        .padding(12)
        .glassCardBackground(cornerRadius: 14)
    }

    /// Descarta el paquete preparado sin tocar el juego (no confundir con DESACTIVAR).
    private var discardButton: some View {
        Button {
            state.discardPreparation()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 10, weight: .bold))
                Text(t("DESCARTAR"))
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.0)
            }
            .foregroundStyle(Tokens.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 34)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Tokens.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t("Descartar preparación"))
    }

    private var activateButton: some View {
        Button {
            state.activatePatches()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                Text(t("ACTIVAR"))
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(0.8)
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .background(
                state.activationState.isActive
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
        .disabled(state.activationState.isBusy || state.activationState.isActive || !state.hasActivationSelection)
        .opacity(state.activationState.isBusy || state.activationState.isActive || !state.hasActivationSelection ? 0.55 : 1)
    }

    private var deactivateButton: some View {
        Button {
            state.deactivatePatches()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 12, weight: .bold))
                Text(t("DESACTIVAR"))
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(0.7)
            }
            .foregroundStyle(Tokens.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Tokens.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canDeactivate || state.activationState.isBusy)
        .opacity(canDeactivate ? 1 : 0.45)
    }

    private var voiceButton: some View {
        Button {
            state.toggleVoiceCommands()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: state.voiceEnabled ? "mic.fill" : "mic")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(state.voiceEnabled ? Tokens.accentHi : Tokens.textSecondary)
                Text(t("VOZ"))
                    .font(.system(size: 8, weight: .heavy))
                    .kerning(0.8)
                    .foregroundStyle(state.voiceEnabled ? Tokens.accentHi : Tokens.textTertiary)
            }
            .frame(width: 54, height: 44)
            .background(
                state.voiceEnabled ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        state.voiceEnabled ? Tokens.accent.opacity(0.45) : Tokens.stroke,
                        lineWidth: 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t("Comandos de voz"))
    }
}
