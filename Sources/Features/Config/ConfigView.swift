import SwiftUI
import UIKit
import Foundation

/// Enlaces de contacto del negocio. Van codificados para que las URLs no
/// aparezcan en claro al hacer `strings` sobre el binario de la build pública.
enum ConfigLinks {
    private static func decode(_ value: String) -> URL {
        let fallback = URL(string: "https://example.invalid")!
        guard let data = Data(base64Encoded: value),
              let text = String(data: data, encoding: .utf8),
              let url = URL(string: text) else { return fallback }
        return url
    }

    static let discord = decode("aHR0cHM6Ly9kaXNjb3JkLmdnLzdnVmZXNDhHNGo=")
    static let instagram = decode("aHR0cHM6Ly9pbnN0YWdyYW0uY29tL2h5cGVyc3Muc3R1ZGlv")
    static let tiktok = decode("aHR0cHM6Ly90aWt0b2suY29tL0BoeXBlcmxmbm0yMDIy")
    static let whatsapp = decode("aHR0cHM6Ly93YS5tZS81ODQyMjE3OTA1NzQ=")
}

/// Pestaña Configuración replicada de la app de referencia:
/// LICENSE STATUS, DEVICE y SOCIAL / CONTACT.
struct ConfigView: View {
    @EnvironmentObject private var state: AppState
    @State private var showSettings = false
    @State private var showFunciones = false

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd MMM yyyy 'at' h:mm a"
        return formatter
    }()

    private var license: RemoteLicense? { state.remoteSession?.license }
    private var hasSession: Bool { state.remoteSession != nil }
    private var licenseActive: Bool { license?.isActive ?? false }

    private var statusText: String {
        guard hasSession else { return t("SIN LICENCIA") }
        guard let license else { return t("ACTIVA") }
        return license.isActive ? t("ACTIVA") : t("EXPIRADA")
    }

    private var keyText: String { license?.keyMasked ?? "—" }

    private var planText: String {
        if let plan = license?.plan, !plan.isEmpty { return plan }
        if let note = license?.note, !note.isEmpty, note.lowercased() != "cliente estudio ipa" {
            return note
        }
        return "Private External"
    }

    private var activatedText: String {
        if let activated = license?.activatedAt, activated > 0 {
            return Self.dateFormatter.string(from: Date(timeIntervalSince1970: activated))
        }
        guard let saved = state.remoteSession?.savedAt, saved > 0 else { return "—" }
        return Self.dateFormatter.string(from: Date(timeIntervalSince1970: saved))
    }

    private var expiryText: String {
        guard let date = license?.expiresDate else { return "—" }
        return Self.dateFormatter.string(from: date)
    }

    private var durationText: String {
        if let days = license?.durationDays, days > 0 {
            return "\(days) " + t("días")
        }
        guard let date = license?.expiresDate,
              let saved = state.remoteSession?.savedAt, saved > 0 else { return "—" }
        let days = max(1, Int(((date.timeIntervalSince1970 - saved) / 86400).rounded()))
        return "\(days) " + t("días")
    }

    private var remainingText: String { license?.remainingText ?? "—" }

    private var modelIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafeBytes(of: &systemInfo.machine) { buffer -> String in
            let bytes = buffer.prefix { $0 != 0 }
            return String(bytes: bytes, encoding: .utf8) ?? ""
        }
        if machine.hasPrefix("iPhone") || machine.hasPrefix("iPad") {
            return machine
        }
        return UIDevice.current.model
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                licenseCard
                deviceCard
                herramientasCard
                socialCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showSettings) {
            ConfigSettingsSheet()
                .environmentObject(state)
        }
        // 0.10.23: las Funciones ya no son pestaña; se abren desde aquí a
        // pantalla completa y conservan su propia navegación interna.
        .fullScreenCover(isPresented: $showFunciones) {
            FuncionesDetailContainer(title: "Funciones", onClose: { showFunciones = false }) {
                FuncionesHubView()
            }
            .environmentObject(state)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-openSettings") {
                showSettings = true
            }
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "CONFIGURACIÓN",
            title: "Config",
            subtitle: "Licencia, dispositivo y apariencia."
        ) {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 46, height: 46)
                    .background(Tokens.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ajustes de apariencia")
        }
    }

    // MARK: - Licencia

    private var licenseCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("LICENSE STATUS")
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.4)
                .foregroundStyle(Tokens.accent)

            HStack(alignment: .center) {
                Text(statusText)
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(Tokens.textPrimary)
                Spacer()
                Image(systemName: licenseActive ? "checkmark.shield.fill" : "xmark.shield.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(licenseActive ? Tokens.success : Tokens.danger)
            }
            .padding(.top, 6)
            .padding(.bottom, 14)

            licenseRow("KEY", keyText, monospaced: true)
            licenseRow("PLAN", planText)
            licenseRow(t("DURACIÓN"), durationText)
            licenseRow(t("ACTIVADA"), activatedText)
            licenseRow(t("EXPIRA"), expiryText)
            licenseRow(t("RESTANTE"), remainingText)

            HStack(spacing: 10) {
                lightStat("BUILD", AppVersion.build)
                lightStat("VERSION", AppVersion.marketing)
            }
            .padding(.top, 12)
        }
        .padding(16)
        .background(configCardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Tokens.accent.opacity(0.30), lineWidth: 1.2)
        )
    }

    private func licenseRow(_ label: String, _ value: String, monospaced: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.3)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(
                    monospaced
                        ? .system(size: 13, weight: .semibold, design: .monospaced)
                        : .system(size: 13, weight: .semibold)
                )
                .foregroundStyle(Tokens.textPrimary)
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 6)
    }

    private func lightStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Color(white: 0.35))
            Text(value)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Color(white: 0.08))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color(white: 0.93), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Dispositivo

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("DEVICE")
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.4)
                .foregroundStyle(Tokens.accent)
                .padding(.bottom, 8)

            licenseRow("MODEL", modelIdentifier, monospaced: true)
            licenseRow("IOS", UIDevice.current.systemVersion, monospaced: true)

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("COMPATIBILITY")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.3)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.success)
                    Text("SUPPORTED")
                        .font(.system(size: 11, weight: .heavy))
                        .kerning(0.8)
                        .foregroundStyle(Tokens.success)
                }
            }
            .padding(.vertical, 6)
        }
        .padding(16)
        .background(configCardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Herramientas (0.10.23: Funciones movida desde la barra)

    private var herramientasCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("HERRAMIENTAS")
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.4)
                .foregroundStyle(Tokens.accent)
                .padding(.bottom, 8)

            Button {
                showFunciones = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Funciones")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Tokens.textPrimary)
                        Text("Dispositivo, diagnóstico, limpiador y probador.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 54)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Tokens.stroke, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Funciones")
        }
        .padding(16)
        .background(configCardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Social / Contacto (mismos enlaces)

    private var socialCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SOCIAL / CONTACT")
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.4)
                .foregroundStyle(Tokens.accent)

            socialButton(ConfigLinks.discord, icon: "envelope.fill", title: "Discord • Contact Dev")
            socialButton(ConfigLinks.whatsapp, icon: "bubble.left.fill", title: "WhatsApp")
            socialButton(ConfigLinks.tiktok, icon: "play.rectangle.fill", title: "TikTok")
            socialButton(ConfigLinks.instagram, icon: "globe", title: "Inst")
            socialButton(ConfigLinks.discord, icon: "bubble.left.and.bubble.right.fill", title: "Discord")
        }
        .padding(16)
        .background(configCardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func socialButton(_ url: URL, icon: String, title: String) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                Spacer(minLength: 6)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .background(
                Color(red: 0.20, green: 0.075, blue: 0.10),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Tokens.accent.opacity(0.28), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Fondo de tarjeta

    private var configCardBackground: Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.10, green: 0.055, blue: 0.075, alpha: 1)
                : UIColor(red: 0.975, green: 0.965, blue: 0.975, alpha: 1)
        })
    }
}

// MARK: - Hoja de ajustes (engranaje) · réplica del Settings real

struct ConfigSettingsSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @AppStorage("jarvis.videoBackgroundEnabled") private var videoBackgroundEnabled = true

    private let languages: [AppLanguage] = [.spanish, .english, .vietnamese, .chinese, .portuguese]

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    private var osVersionText: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    private var hardwareModel: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafeBytes(of: &systemInfo.machine) { buffer -> String in
            let bytes = buffer.prefix { $0 != 0 }
            return String(bytes: bytes, encoding: .utf8) ?? ""
        }
        if machine.hasPrefix("iPhone") || machine.hasPrefix("iPad") {
            return machine
        }
        return UIDevice.current.model
    }

    var body: some View {
        ZStack {
            Tokens.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        banner
                        appearanceSection
                        languageSection
                        deviceSection
                        verifiedSection
                        updatesSection
                        sessionSection
                        Spacer(minLength: 12)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 32)
                }
            }
        }
    }

    private var header: some View {
        ZStack {
            Text(t("Settings"))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Tokens.textPrimary)
            HStack {
                Spacer()
                Button(t("Done")) { dismiss() }
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.blue)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    private var banner: some View {
        HStack(spacing: 14) {
            BrandMark(size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text("JARVIS")
                    .font(.system(size: 23, weight: .heavy))
                    .foregroundStyle(Color.white)
                Text("Private Cheats")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.62))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.15, blue: 0.40),
                    Color(red: 0.20, green: 0.36, blue: 0.80)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color(red: 0.38, green: 0.58, blue: 1.0).opacity(0.55), lineWidth: 1)
        )
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(t("Apariencia"))
            Toggle(isOn: $videoBackgroundEnabled) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(t("Fondo animado"))
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Tokens.textPrimary)
                    Text(t("Vídeo de rayos y nubes. Desactívalo para ahorrar batería y arrancar más rápido."))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Tokens.accent)
            .padding(.vertical, 4)

            HStack(spacing: 7) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text(t("El fondo estático es más ligero y mantiene el estilo de la app."))
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(Tokens.textTertiary)
        }
    }

    private var languageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(t("Language"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(languages) { language in
                        languageChip(language)
                        if language != languages.last {
                            Rectangle()
                                .fill(Color.white.opacity(0.16))
                                .frame(width: 1, height: 16)
                        }
                    }
                }
                .background(Color(white: 0.16))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
    }

    private func languageChip(_ language: AppLanguage) -> some View {
        let selected = state.language == language
        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                state.setLanguage(language)
            }
        } label: {
            Text(language.title)
                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
                .padding(.horizontal, 9)
                .frame(height: 34)
                .background(selected ? Color(white: 0.34) : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    private var deviceSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle(t("Device"))
            settingsRow(t("Hardware model"), value: hardwareModel)
            settingsRow(t("iOS Version"), value: osVersionText)
        }
    }

    private var verifiedSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle(t("Verified versions"))
            HStack {
                Text(t("Current version"))
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Tokens.textPrimary)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tokens.success)
                    Text(t("Supported"))
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Tokens.success)
                }
            }
            .padding(.vertical, 7)
        }
    }

    private var sessionSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle(t("Cuenta"))
            if let session = state.remoteSession {
                HStack {
                    Text(session.name)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Tokens.textPrimary)
                    Spacer()
                    Text(session.role.uppercased())
                        .font(.system(size: 11, weight: .heavy))
                        .kerning(0.8)
                        .foregroundStyle(Tokens.textSecondary)
                }
                .padding(.vertical, 7)
            }
            Button {
                state.signOut()
                dismiss()
            } label: {
                HStack {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 15, weight: .semibold))
                    Text(t("Cerrar sesión"))
                        .font(.system(size: 16, weight: .medium))
                    Spacer()
                }
                .foregroundStyle(Tokens.danger)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var updatesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle(t("Updates"))
            settingsRow(t("Installed version"), value: AppVersion.marketing)
            Button {
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    state.present(.update)
                }
            } label: {
                HStack {
                    Text(t("Check for updates"))
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Tokens.textPrimary)
                    Spacer()
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.textSecondary)
                }
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(Tokens.textSecondary)
            .padding(.bottom, 2)
    }

    private func settingsRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Tokens.textPrimary)
            Spacer()
            Text(value)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Tokens.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 7)
    }
}
