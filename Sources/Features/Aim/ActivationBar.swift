import SwiftUI

/// Barra de activación: botones ACTIVAR/DESACTIVAR y micrófono para voz.
struct ActivationBar: View {
    @EnvironmentObject private var state: AppState

    /// A-3: confirmación destructiva para la desactivación forzada.
    @State private var confirmForceDeactivate = false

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

    /// Solo se puede desactivar lo que de verdad está escrito en el juego; si la
    /// restauración falló por destinos cambiados, se ofrece la vía forzada (A-3).
    private var canDeactivate: Bool {
        state.activationState == .active || state.forceDeactivateAvailable
    }

    /// Resumen de lo que se va a aplicar al pulsar ACTIVAR: AIM, HOLO o la
    /// combinación de ambos (cada opción se prepara como paquete aparte).
    private var selectionSummary: String {
        var parts: [String] = []
        if state.selectedAim != .none {
            parts.append("AIM \(t(state.selectedAim.title))")
        }
        if state.holoEnabled {
            parts.append("HOLO \(state.selectedHoloArt.title)")
        }
        return parts.joined(separator: " + ")
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                activateButton
                deactivateButton
                voiceButton
            }

            if state.hasActivationSelection {
                HStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Tokens.textTertiary)
                    Text(selectionSummary)
                        .font(.system(size: 9.5, weight: .heavy))
                        .kerning(0.5)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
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
                    Text(state.hasActivationSelection ? t(state.activationState.detailKey) : t("Selecciona una zona de Aim o un Holo para preparar el paquete."))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if ExploitSupport.backend == .kernel {
                kernelRow
            }

            if state.forceDeactivateAvailable {
                forceDeactivateButton
            }

            if state.activationState.isReady {
                discardButton
            }

            if state.activationState.isActive {
                Toggle(isOn: $state.autoRestoreOnReturn) {
                    Text(t("Restaurar al volver a JARVIS"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Tokens.textSecondary)
                }
                .toggleStyle(.switch)
                .tint(Tokens.success)
            }
        }
        .padding(12)
        .glassCardBackground(cornerRadius: 14)
        .confirmationDialog(
            "¿Forzar la desactivación?",
            isPresented: $confirmForceDeactivate,
            titleVisibility: .visible
        ) {
            Button("Forzar desactivación", role: .destructive) {
                state.forceDeactivatePatches()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Devuelve los archivos originales aunque el juego los haya modificado o el parche quedara a medias. Esos cambios del juego se perderán; el estado actual queda guardado en la carpeta de recuperación del motor.")
        }
    }

    /// A-3: salida desde Aim cuando DESACTIVAR falló (destinos cambiados o
    /// sesión a medias), sin obligar a navegar a Funciones → Diagnóstico.
    private var forceDeactivateButton: some View {
        Button {
            confirmForceDeactivate = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .bold))
                Text("FORZAR DESACTIVACIÓN")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(0.8)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Tokens.danger)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 38)
            .background(
                Tokens.danger.opacity(0.10),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Tokens.danger.opacity(0.30), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(state.activationState.isBusy)
        .accessibilityLabel("Forzar desactivación")
    }

    /// Fila exclusiva del backend kernel (iOS 17 / 18.0–18.7.1): hay que
    /// desbloquear el motor una vez por lanzamiento antes de preparar nada.
    private var kernelRow: some View {
        VStack(alignment: .leading, spacing: 7) {
            Divider().overlay(Tokens.separator)
            HStack(spacing: 8) {
                Image(systemName: state.kernelUnlocked ? "checkmark.shield.fill" : "lock.shield.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(state.kernelUnlocked ? Tokens.success : Tokens.warning)
                Text(state.kernelUnlocked ? "KERNEL ACTIVO" : "KERNEL BLOQUEADO")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(state.kernelUnlocked ? Tokens.success : Tokens.warning)
                Spacer(minLength: 0)
                if state.kernelUnlockRunning {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Tokens.warning)
                } else if !state.kernelUnlocked {
                    Button {
                        state.unlockKernel()
                    } label: {
                        Text(t("DESBLOQUEAR"))
                            .font(.system(size: 10, weight: .heavy))
                            .kerning(0.9)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 30)
                            .background(Tokens.buttonGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(state.kernelUnlockMessage.isEmpty
                 ? "iOS 17/18: desbloquea el motor una vez por lanzamiento (10–30 s)."
                 : state.kernelUnlockMessage)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let error = state.kernelUnlockError {
                Text(error)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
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
        let stagedIncremental = state.hasStagedIncrementalForCurrentSelection
        let needsDeltaPrepare = state.needsIncrementalPrepareForCurrentSelection
        // Con sesión ACTIVA el botón solo se habilita si hay una adición pura
        // (Aim/Holo nuevo): stageado → AÑADIR; sin stagear → PREPARAR.
        let incrementalAction = state.activationState.isActive
            && (stagedIncremental || needsDeltaPrepare)
        let titleKey: String = {
            switch state.activationState {
            case .ready: return "ACTIVAR"
            case .preparing: return "PREPARANDO…"
            case .activating: return "ACTIVANDO…"
            case .deactivating: return "DESACTIVANDO…"
            case .failed: return "REINTENTAR"
            case .active where stagedIncremental: return "AÑADIR"
            case .active where needsDeltaPrepare: return "PREPARAR"
            case .active: return "ACTIVO"
            default: return "PREPARAR"
            }
        }()
        // En ACTIVO stageado se añade (ACTIVAR); si falta el delta, preparar.
        let isPrepare: Bool = {
            if state.activationState == .active { return !stagedIncremental }
            return state.activationState != .ready
        }()
        let action = {
            if isPrepare {
                state.prepareActivationNow()
            } else {
                state.activatePatches()
            }
        }
        let blocked = state.activationState.isBusy
            || !state.hasActivationSelection
            || (state.activationState.isActive && !incrementalAction)
        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isPrepare ? "arrow.clockwise" : "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                Text(t(titleKey))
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
        .disabled(blocked)
        .opacity(blocked ? 0.55 : 1)
        .accessibilityLabel(t(titleKey))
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
