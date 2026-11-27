import SwiftUI
import UIKit

/// Login de licencia (pantalla completa). Diseño profesional: fondo con el
/// vídeo real de rayos, glow de marca animado y tarjeta con borde luminoso.
struct LoginView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var keyFocused: Bool
    @State private var glowPulse = false

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 18) {
                    brand
                    loginCard
                    foot
                }
                .padding(.horizontal, 22)
                .padding(.top, 26)
                .padding(.bottom, 20)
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
        .onAppear(perform: startGlow)
        .onAppear { state.refreshUDIDAccess() }
    }

    private func startGlow() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            glowPulse = true
        }
    }

    // MARK: - Marca

    private var brand: some View {
        VStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Tokens.accent.opacity(0.55), Tokens.accentDeep.opacity(0.18), Color.clear],
                            center: .center,
                            startRadius: 6,
                            endRadius: 105
                        )
                    )
                    .frame(width: 210, height: 210)
                    .scaleEffect(glowPulse ? 1.08 : 0.90)
                    .opacity(glowPulse ? 0.95 : 0.55)
                BrandMark(size: 82)
                    .scaleEffect(glowPulse ? 1.03 : 1.0)
            }
            .frame(height: 150)

            Wordmark(size: 34)
            Text("OYE SIRI")
                .font(.system(size: 9.5, weight: .heavy))
                .kerning(3.2)
                .foregroundStyle(Tokens.textSecondary)
            Text("ACCESS CONTROL")
                .font(.system(size: 10, weight: .heavy))
                .kerning(3.2)
                .foregroundStyle(Tokens.accentHi)
        }
    }

    // MARK: - Tarjeta

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            statusBanner

            Text(t("Acceso privado"))
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(Tokens.textPrimary)

            Text(t("Introduce tu clave para activar la sesión."))
                .font(Typography.body)
                .foregroundStyle(Tokens.textSecondary)

            Text(t("CLAVE DE LICENCIA"))
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.5)
                .foregroundStyle(Tokens.textTertiary)
                .padding(.top, 2)

            keyField

            if state.licenseStep == .verifying {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(Tokens.accentHi)
                    Text(t("Verificando…"))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            PrimaryButton(t("Continuar"), systemImage: "arrow.right") {
                state.submitLicense()
            }
            .disabled(state.licenseStep == .verifying)

            buyButton

            udidCard

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("Tu key se valida de forma segura."))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    Text(t("Conexión cifrada TLS · validación en el servidor"))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.075, green: 0.035, blue: 0.05),
                    Color(red: 0.045, green: 0.025, blue: 0.035)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color(red: 0.36, green: 0.38, blue: 1.0).opacity(0.75),
                            Color(red: 0.62, green: 0.30, blue: 1.0).opacity(0.55),
                            Tokens.accent.opacity(0.45)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.4
                )
        )
        .shadow(color: Color(red: 0.35, green: 0.30, blue: 1.0).opacity(0.22), radius: 26, x: 0, y: 14)
    }

    private var udidCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "iphone.gen3")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
                Text(t("ACCESO AL ESTUDIO POR UDID"))
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.1)
                    .foregroundStyle(Tokens.textSecondary)
                Spacer(minLength: 0)
                statusPill
            }

            Text(t("Envía este UDID al dueño del Estudio. Cuando lo apruebe, tu licencia podrá abrir sesión."))
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text(DeviceUDID.display)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                Button {
                    state.copyDeviceUDID()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Tokens.accentHi)
                        .frame(width: 32, height: 32)
                        .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("Copiar UDID"))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Tokens.stroke, lineWidth: 1)
            )

            HStack(spacing: 8) {
                Button {
                    state.requestUDIDAccess()
                } label: {
                    Text(t("Solicitar aprobación"))
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 38)
                        .background(Tokens.buttonGradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(state.udidBusy)

                Button {
                    state.refreshUDIDAccess(showToast: true)
                } label: {
                    Text(t("Comprobar"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tokens.textPrimary)
                        .frame(minWidth: 88, minHeight: 38)
                        .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            if state.udidAccessRequired {
                Text(t("El Estudio exige UDID aprobado para abrir sesión."))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Tokens.warning)
            }
        }
        .padding(12)
        .background(Tokens.bgElevated.opacity(0.55), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private var statusPill: some View {
        let (label, color): (String, Color) = {
            switch state.udidAccessStatus {
            case "approved": return (t("APROBADO"), Tokens.success)
            case "pending": return (t("PENDIENTE"), Tokens.warning)
            case "denied": return (t("DENEGADO"), Tokens.danger)
            default: return (t("SIN SOLICITUD"), Tokens.textTertiary)
            }
        }()
        return Text(label)
            .font(.system(size: 8.5, weight: .heavy))
            .kerning(0.8)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(color.opacity(0.3), lineWidth: 1))
    }

    private var buyButton: some View {
        Button {
            UIApplication.shared.open(ConfigLinks.whatsapp)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "cart.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("COMPRAR KEY"))
                        .font(.system(size: 11.5, weight: .heavy))
                        .kerning(1.0)
                        .foregroundStyle(Tokens.accentHi)
                    Text(t("Por WhatsApp"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .background(
                Tokens.accentSoft,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Tokens.accent.opacity(0.28), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: Tokens.minTouch)
    }

    @ViewBuilder
    private var statusBanner: some View {
        if let warning = state.securityWarning {
            InlineBanner(kind: .error, title: t("DISPOSITIVO NO SEGURO"), message: warning)
        } else if let loginError = state.loginError {
            InlineBanner(kind: .error, title: t("NO SE PUDO VALIDAR"), message: loginError)
        }
        switch state.licenseStep {
        case .offline:
            InlineBanner(
                kind: .warn,
                title: t("SIN CONEXIÓN"),
                message: state.licenseMessage ?? t("No se pudo validar la licencia. Revisa tu conexión.")
            )
        case .invalid:
            InlineBanner(
                kind: .error,
                title: t("CLAVE NO VÁLIDA"),
                message: state.licenseMessage ?? t("Revisa la clave e inténtalo otra vez.")
            )
        case .expired:
            InlineBanner(
                kind: .error,
                title: t("CLAVE CADUCADA"),
                message: state.licenseMessage ?? t("Consigue una clave nueva para seguir.")
            )
        case .success:
            InlineBanner(
                kind: .ok,
                title: t("ACCESO CONCEDIDO"),
                message: state.licenseMessage ?? t("Entrando en la app…")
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
            TextField("Hyp-XXXXXXXXXXXXXXXX", text: Binding(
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
                Text(t("PEGAR"))
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(0.5)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(Tokens.accent.opacity(0.92), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(t("Pegar clave"))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 50)
        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private func pasteKey() {
        if let value = UIPasteboard.general.string, !value.isEmpty {
            state.updateLicenseKey(value.trimmingCharacters(in: .whitespacesAndNewlines))
        } else {
            state.showToast(t("El portapapeles está vacío"), style: .info)
        }
    }

    // MARK: - Pie

    private var foot: some View {
        VStack(spacing: 5) {
            Text(t("Conexión segura con el servidor del Estudio"))
                .font(.system(size: 9, weight: .medium))
                .kerning(0.8)
                .foregroundStyle(Tokens.textTertiary.opacity(0.9))
            Text("OYE SIRI · v\(AppVersion.text)")
                .font(.system(size: 9.5, weight: .heavy))
                .kerning(2.6)
                .foregroundStyle(Tokens.textTertiary.opacity(0.7))
        }
        .multilineTextAlignment(.center)
        .padding(.top, 2)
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
                    .font(.system(size: 10, weight: .heavy))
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
