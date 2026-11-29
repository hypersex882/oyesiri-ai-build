import SwiftUI
import UIKit

/// Formulario de vínculo del UID de Free Fire.
///
/// Se reutiliza en dos sitios: el paso 3 del login (obligatorio, con salida
/// "Entrar sin outfit" cuando el servidor FF no está disponible) y la hoja
/// `FFLinkSheet` del preview AIM (voluntario, sin salida).
///
/// Reglas:
/// - `numberPad`, solo dígitos, máximo 15.
/// - El botón principal se deshabilita si el UID no cumple `5...15` dígitos.
/// - Los errores se muestran en un banner; el formulario **nunca** cierra la
///   sesión ni cambia el paso del login.
struct FFLinkForm: View {
    @EnvironmentObject private var state: AppState

    /// Versión reducida para la hoja del preview.
    var compact: Bool = false
    /// Muestra "Cambiar dispositivo" (solo en el login).
    var showsBackToUDID: Bool = false
    /// Si se pasa, se ofrece la salida "Entrar sin outfit", pero **solo** cuando
    /// `state.ffCanSkipLink` (servidor FF degradado, timeout o 2 fallos
    /// consecutivos de red/servidor). El título y el mensaje los decide
    /// `AppState` para que expliquen que el outfit se activará después.
    var onSkip: (() -> Void)?

    @FocusState private var uidFocused: Bool

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    private var canSubmit: Bool {
        state.ffUIDIsValid && !state.ffLinkBusy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            uidField
            regionPicker
            regionCoverageHint

            if let error = state.ffLinkError {
                FFBanner(
                    kind: .error,
                    title: t("NO SE PUDO VINCULAR"),
                    message: error
                )
            }

            if state.ffLinkBusy {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(Tokens.accentHi)
                    Text(t("Consultando la cuenta de Free Fire…"))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            PrimaryButton(
                t(state.isLoggedIn ? "Actualizar cuenta" : "Vincular y entrar"),
                systemImage: "person.crop.circle.badge.checkmark"
            ) {
                uidFocused = false
                state.submitOrRelinkFFUID()
            }
            .disabled(!canSubmit)
            .opacity(canSubmit ? 1 : 0.55)

            if let onSkip, state.ffCanSkipLink {
                FFBanner(
                    kind: .warn,
                    title: state.ffSkipTitle,
                    message: state.ffSkipMessage
                )
                FFSkipButton(
                    title: t("Continuar sin outfit (podrás vincularlo después)"),
                    action: onSkip
                )
            }

            if showsBackToUDID {
                Button {
                    state.backToUDID()
                } label: {
                    Text(t("Cambiar dispositivo"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("Volver al paso del UDID"))
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.success)
                Text(t("El UID se guarda cifrado en este iPhone y se envía al Estudio solo para cargar tu outfit."))
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .onAppear {
            state.updateFFUID(state.ffUIDInput)
        }
    }

    // MARK: - UID

    private var uidField: some View {
        HStack(spacing: 8) {
            Image(systemName: "number")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Tokens.accentHi)
            TextField(
                t("UID de Free Fire"),
                text: Binding(
                    get: { state.ffUIDInput },
                    set: { state.updateFFUID($0) }
                )
            )
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .foregroundStyle(Tokens.textPrimary)
            .keyboardType(.numberPad)
            .textContentType(.username)
            .autocorrectionDisabled()
            .focused($uidFocused)
            .accessibilityLabel(t("UID de Free Fire"))
            .disabled(state.ffLinkBusy)

            if !state.ffUIDInput.isEmpty {
                Button {
                    state.updateFFUID("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("Borrar UID"))
            }

            Button {
                if let value = UIPasteboard.general.string {
                    state.updateFFUID(value)
                }
            } label: {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(t("Pegar UID"))
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Región

    private var regionPicker: some View {
        HStack(spacing: 9) {
            Image(systemName: "globe.americas.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tokens.accentHi)
            VStack(alignment: .leading, spacing: 1) {
                Text(t("REGIÓN DE LA CUENTA"))
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(Tokens.textTertiary)
                Text(regionText)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Tokens.textPrimary)
            }
            Spacer(minLength: 0)
            if state.ffLinkBusy {
                ProgressView()
                    .tint(Tokens.accentHi)
            } else {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.success)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
        .accessibilityLabel(t("Región de Free Fire automatizada"))
    }

    private var regionText: String {
        if let detected = state.ffAccountRegion, !detected.isEmpty {
            return "\(t("Detectada")): \(detected)"
        }
        return t("Automática · se detecta al vincular")
    }

    /// La API solo distingue 3 grupos y ahora la detección es automática.
    private var regionCoverageHint: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
            Text(t("Al vincular se prueba la cuenta en los servidores BR, SG e IND y se usa el correcto."))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 2)
    }
}

// MARK: - Salida operativa

/// Botón secundario destacado: es la garantía de que nadie queda bloqueado
/// fuera de la app cuando el servidor FF no está configurado o está caído.
private struct FFSkipButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Tokens.warning)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .background(
                Tokens.warning.opacity(0.10),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Tokens.warning.opacity(0.32), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: Tokens.minTouch)
        .accessibilityLabel(title)
    }
}

// MARK: - Banner local

/// Copia local del banner del login (`InlineBanner` es `private` en
/// `LoginView.swift`). `private` = ámbito de fichero: no colisiona.
private struct FFBanner: View {
    enum Kind {
        case warn
        case error

        var tint: Color {
            switch self {
            case .warn: return Tokens.warning
            case .error: return Tokens.danger
            }
        }

        var icon: String {
            switch self {
            case .warn: return "wifi.exclamationmark"
            case .error: return "exclamationmark.triangle.fill"
            }
        }
    }

    let kind: Kind
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: kind.icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(kind.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(0.8)
                    .foregroundStyle(kind.tint)
                Text(message)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kind.tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(kind.tint.opacity(0.30), lineWidth: 1)
        )
    }
}
