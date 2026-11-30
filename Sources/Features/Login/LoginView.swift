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
                    switch state.loginStage {
                    case .license:
                        loginCard
                    case .udid:
                        udidStepCard
                    case .freeFire:
                        ffIDStepCard
                    }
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
            Text("JARVIS")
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
            stepHeader(current: 1)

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
            .disabled(state.licenseStep == .verifying || state.isLicenseLockedOut)

            buyButton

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

    // MARK: - Paso 2 · UDID

    private var udidStepCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            statusBanner
            stepHeader(current: 2)

            Text(t("Verificación del dispositivo"))
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(Tokens.textPrimary)

            Text(t("Licencia verificada. Introduce el UDID de este iPhone para abrir la sesión del Estudio."))
                .font(Typography.body)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.success)
                Text(t("Licencia") + " · " + (state.verifiedLicensePlan.isEmpty ? t("verificada") : state.verifiedLicensePlan))
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                Spacer(minLength: 0)
                Text(RemoteConfig.maskLicenseKey(state.licenseKey))
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(alignment: .center, spacing: 10) {
                Text(t("Introduce el UDID que muestra udid.tech; debe corresponder a este iPhone."))
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button {
                    if let url = URL(string: "https://udid.tech/") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 10, weight: .bold))
                        Text(t("Obtener UDID"))
                            .font(.system(size: 9.5, weight: .heavy))
                            .kerning(0.4)
                    }
                    .foregroundStyle(Tokens.accentHi)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(Tokens.accentSoft, in: Capsule())
                    .overlay(Capsule().strokeBorder(Tokens.accent.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            udidField

            if state.udidAccessStatus == "pending" {
                InlineBanner(
                    kind: .warn,
                    title: t("UDID PENDIENTE"),
                    message: t("El dueño del Estudio debe aprobar tu UDID. Puedes comprobarlo ahora.")
                )
            } else if state.udidAccessStatus == "denied" {
                InlineBanner(
                    kind: .error,
                    title: t("UDID DENEGADO"),
                    message: t("El dueño del Estudio denegó este UDID. Contacta con soporte.")
                )
            } else if state.udidAccessStatus == "approved" {
                InlineBanner(
                    kind: .ok,
                    title: t("UDID APROBADO"),
                    message: t("Tu dispositivo está aprobado. Pulsa «Verificar y entrar».")
                )
            }

            if state.udidBusy {
                HStack(spacing: 8) {
                    ProgressView().tint(Tokens.accentHi)
                    Text(t("Verificando dispositivo…"))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            PrimaryButton(t("Verificar y entrar"), systemImage: "checkmark.shield.fill") {
                state.submitUDID()
            }
            .disabled(
                state.udidBusy
                    || state.isLicenseLockedOut
                    || state.udidInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            )

            HStack(spacing: 10) {
                Button {
                    state.refreshUDIDAccess(notify: true)
                } label: {
                    Text(t("Comprobar aprobación"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    state.backToLicense()
                } label: {
                    Text(t("Volver"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(minWidth: 86, minHeight: 40)
                        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.success)
                Text(t("El UDID se envía al Estudio solo para aprobar tu dispositivo. No se muestra en la interfaz."))
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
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
                .strokeBorder(Tokens.stroke, lineWidth: 1.2)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 26, x: 0, y: 14)
    }

    // MARK: - Paso 3 · UID de Free Fire

    private var ffIDStepCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            statusBanner
            stepHeader(current: 3)

            Text(t("Vinculación de la cuenta de Free Fire"))
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(Tokens.textPrimary)

            Text(t("Con tu UID cargamos el equipamiento de tu cuenta en el preview 3D. Si el servicio de Free Fire no está disponible, podrás continuar sin outfit y vincularlo más tarde."))
                .font(Typography.body)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            FFLinkForm(
                showsBackToUDID: true,
                onSkip: { state.skipFFUID() }
            )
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
                .strokeBorder(Tokens.stroke, lineWidth: 1.2)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 26, x: 0, y: 14)
    }

    private var udidField: some View {
        HStack(spacing: 8) {
            TextField(t("Pega el UDID"), text: $state.udidInput)
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(Tokens.textPrimary)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
            if !state.udidInput.isEmpty {
                Button {
                    state.udidInput = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("Borrar UDID"))
            }
            Button {
                if let value = UIPasteboard.general.string {
                    state.udidInput = value
                }
            } label: {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(t("Pegar UDID"))
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func stepHeader(current: Int) -> some View {
        HStack(spacing: 7) {
            stepDot(index: 1, title: t("LICENCIA"), current: current)
            Rectangle()
                .fill(current >= 2 ? Tokens.success.opacity(0.7) : Tokens.stroke)
                .frame(height: 1)
            stepDot(index: 2, title: t("UDID"), current: current)
            Rectangle()
                .fill(current >= 3 ? Tokens.success.opacity(0.7) : Tokens.stroke)
                .frame(height: 1)
            stepDot(index: 3, title: t("UID FF"), current: current)
        }
        .padding(.top, 2)
    }

    private func stepDot(index: Int, title: String, current: Int) -> some View {
        let done = index < current
        let active = index == current
        return HStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(done ? Tokens.success : (active ? Tokens.accent : Tokens.surfaceStrong))
                    .frame(width: 17, height: 17)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(Color.white)
                } else {
                    Text("\(index)")
                        .font(.system(size: 8.5, weight: .heavy))
                        .foregroundStyle(active ? Color.white : Tokens.textTertiary)
                }
            }
            Text(title)
                .font(.system(size: 8.5, weight: .heavy))
                .kerning(0.7)
                .foregroundStyle(active ? Tokens.textPrimary : Tokens.textTertiary)
        }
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
        if state.isLicenseLockedOut {
            InlineBanner(
                kind: .warn,
                title: t("DEMASIADOS INTENTOS"),
                message: state.licenseLockoutMessage
            )
        } else if let warning = state.securityWarning {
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
        case .sessionExpired:
            InlineBanner(
                kind: .warn,
                title: t("VUELVE A ENTRAR"),
                message: state.licenseMessage ?? t("La firma de esta instalación cambió. Valida tu licencia otra vez.")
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
            TextField(t("Escribe tu clave de acceso"), text: Binding(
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
            .disabled(state.licenseStep == .verifying || state.isLicenseLockedOut)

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
            Text("JARVIS · v\(AppVersion.text)")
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
