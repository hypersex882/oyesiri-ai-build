import SwiftUI
import UIKit

/// Login de licencia (pantalla completa). Todos los estados son simulados.
struct LoginView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var keyFocused: Bool
    @State private var showDevStates = false

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 15) {
                    brand
                    loginCard
                    foot
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 18)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)

            if let toast = state.toast {
                VStack {
                    Spacer(minLength: 0)
                    ToastPill(message: toast)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 26)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: state.toast?.id)
    }

    // MARK: - Marca

    private var brand: some View {
        VStack(spacing: 9) {
            BrandMark(size: 64)
            Wordmark(size: 27)
            Text("OYE SIRI")
                .font(.system(size: 10, weight: .bold))
                .kerning(2.4)
                .foregroundStyle(Tokens.textSecondary)
            Text("ACCESS CONTROL")
                .font(.system(size: 9.5, weight: .heavy))
                .kerning(2.8)
                .foregroundStyle(Tokens.textTertiary)
        }
    }

    // MARK: - Tarjeta

    private var loginCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 11) {
                Text("Acceso privado")
                    .font(Typography.cardTitle)
                    .foregroundStyle(Tokens.textPrimary)
                Text("Introduce tu clave para activar la sesión.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)

                statusBanner

                Text("CLAVE DE LICENCIA")
                    .font(Typography.micro)
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)

                keyField

                if state.licenseStep == .verifying {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(Tokens.accentHi)
                        Text("Verificando…")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                }

                PrimaryButton("Continuar", systemImage: "arrow.right") {
                    state.submitLicense()
                }
                .disabled(state.licenseStep == .verifying)

                Button {
                    state.present(.buy)
                } label: {
                    VStack(spacing: 3) {
                        Text("COMPRAR KEY")
                            .font(.system(size: 11, weight: .heavy))
                            .kerning(1.4)
                            .foregroundStyle(Tokens.accentHi)
                        Text("Por WhatsApp")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Tokens.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        Tokens.accentSoft,
                        in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                            .strokeBorder(Tokens.accent.opacity(0.30), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(minHeight: Tokens.minTouch)

                Button {
                    state.enterDemo()
                } label: {
                    Text("Entrar en modo demo →")
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.accentHi)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: Tokens.minTouch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                    Text("La validación es una simulación local. Esta demo no envía tu clave a ningún servidor.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var statusBanner: some View {
        switch state.licenseStep {
        case .offline:
            InlineBanner(
                kind: .warn,
                title: "SIN CONEXIÓN",
                message: state.licenseMessage ?? "No se pudo validar la licencia. Revisa tu conexión."
            )
        case .invalid:
            InlineBanner(
                kind: .error,
                title: "CLAVE NO VÁLIDA",
                message: state.licenseMessage ?? "Revisa la clave e inténtalo otra vez."
            )
        case .expired:
            InlineBanner(
                kind: .error,
                title: "CLAVE CADUCADA",
                message: state.licenseMessage ?? "Consigue una clave nueva para seguir."
            )
        case .success:
            InlineBanner(
                kind: .ok,
                title: "ACCESO CONCEDIDO",
                message: state.licenseMessage ?? "Entrando en la app…"
            )
        default:
            EmptyView()
        }
    }

    // MARK: - Campo de clave

    private var keyField: some View {
        HStack(spacing: 9) {
            Image(systemName: "key.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.accentHi)
            TextField("OYE-XXXX-XXXX-XXXX", text: Binding(
                get: { state.licenseKey },
                set: { state.updateLicenseKey($0) }
            ))
            .font(.system(.subheadline, design: .monospaced))
            .foregroundStyle(Tokens.textPrimary)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused($keyFocused)
            .submitLabel(.go)
            .onSubmit { state.submitLicense() }
            .disabled(state.licenseStep == .verifying)

            Button {
                pasteKey()
            } label: {
                Text("PEGAR")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(0.5)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Tokens.accent.opacity(0.9), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pegar clave")
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 48)
        .background(Tokens.input, in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func pasteKey() {
        if let value = UIPasteboard.general.string, !value.isEmpty {
            state.updateLicenseKey(value.trimmingCharacters(in: .whitespacesAndNewlines))
        } else {
            state.updateLicenseKey("OYE-DEMO-0000-0001")
            state.showToast("Portapapeles no disponible: clave de ejemplo", style: .info)
        }
    }

    // MARK: - Pie

    private var foot: some View {
        VStack(spacing: 9) {
            Button {
                if reduceMotion {
                    showDevStates.toggle()
                } else {
                    withAnimation(.easeInOut(duration: 0.18)) { showDevStates.toggle() }
                }
            } label: {
                Text(showDevStates ? "OCULTAR ESTADOS" : "PROBAR ESTADOS")
                    .font(Typography.micro)
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Tokens.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minHeight: 40)

            if showDevStates {
                HStack(spacing: 6) {
                    devChip("Verificando", .verifying)
                    devChip("Sin conexión", .offline)
                    devChip("Inválida", .invalid)
                    devChip("Éxito", .success)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Text("Prototipo de interfaz · OYE SIRI v1. Datos de ejemplo. No modifica el sistema.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("OYE SIRI")
                .font(.system(size: 10, weight: .heavy))
                .kerning(3.0)
                .foregroundStyle(Tokens.textTertiary)
        }
    }

    private func devChip(_ title: String, _ step: LicenseStep) -> some View {
        Button {
            state.simulateLicense(step)
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Tokens.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(Tokens.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 40)
    }
}

/// Aviso interno del login (sin dependencias de otras pantallas).
private struct InlineBanner: View {
    enum Kind {
        case warn
        case error
        case ok

        var tint: Color {
            switch self {
            case .warn: return Tokens.warning
            case .error: return Tokens.danger
            case .ok: return Tokens.success
            }
        }

        var icon: String {
            switch self {
            case .warn: return "wifi.exclamationmark"
            case .error: return "exclamationmark.triangle.fill"
            case .ok: return "checkmark.circle.fill"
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
                    .font(Typography.micro)
                    .kerning(0.8)
                    .foregroundStyle(kind.tint)
                Text(message)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
