import SwiftUI
import UIKit

/// Enlaces reales de la app de referencia (mismos que Configuración).
enum ConfigLinks {
    static let discord = URL(string: "https://discord.gg/7gVfW48G4j")!
    static let instagram = URL(string: "https://instagram.com/hyperss.studio")!
    static let tiktok = URL(string: "https://tiktok.com/@hyperlfnm2022")!
    static let whatsapp = URL(string: "https://wa.me/584221790574")!
}

/// Pestaña Configuración replicada de la app de referencia:
/// LICENSE STATUS, DEVICE y SOCIAL / CONTACT.
struct ConfigView: View {
    @EnvironmentObject private var state: AppState
    @State private var showSettings = false

    private static let activated: Date = Date().addingTimeInterval(-3 * 3600)
    private static let expiry = Calendar.current.date(byAdding: .day, value: 30, to: activated) ?? activated

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd MMM yyyy 'at' h:mm a"
        return formatter
    }()

    private var remainingText: String {
        let seconds = max(0, Self.expiry.timeIntervalSinceNow)
        let days = Int(seconds) / 86400
        let hours = (Int(seconds) % 86400) / 3600
        return "\(days)d \(hours)h"
    }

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
    }

    // MARK: - Encabezado

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text("CONFIG")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(Tokens.textPrimary)
                Text("LICENSE • DEVICE • APPEARANCE")
                    .font(.system(size: 10.5, weight: .heavy))
                    .kerning(1.5)
                    .foregroundStyle(Tokens.accent)
            }
            Spacer()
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
                Text("ACTIVA")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(Tokens.textPrimary)
                Spacer()
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Tokens.success)
            }
            .padding(.top, 6)
            .padding(.bottom, 14)

            licenseRow("KEY", "DEMO-5142-77A9-5F87-C63A", monospaced: true)
            licenseRow("PLAN", "Private External")
            licenseRow("DURACIÓN", "30 días")
            licenseRow("ACTIVADA", Self.dateFormatter.string(from: Self.activated))
            licenseRow("EXPIRA", Self.dateFormatter.string(from: Self.expiry))
            licenseRow("RESTANTE", remainingText)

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

// MARK: - Hoja de ajustes (engranaje)

struct ConfigSettingsSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionLabel(text: "APARIENCIA")
                    HStack(spacing: 8) {
                        ForEach(ThemeMode.allCases) { mode in
                            pill(title: mode.title, selected: state.themeMode == mode) {
                                state.setTheme(mode)
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach(AppLanguage.allCases) { language in
                            pill(title: language.shortTitle, selected: state.language == language) {
                                state.setLanguage(language)
                            }
                        }
                    }

                    SectionLabel(text: "APLICACIÓN")
                    VStack(spacing: 0) {
                        settingsRow(
                            icon: "arrow.down.circle.fill",
                            title: "Buscar actualizaciones",
                            detail: AppVersion.marketing,
                            tint: Tokens.success,
                            action: {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                    state.present(.update)
                                }
                            }
                        )
                        separator
                        settingsRow(
                            icon: "info.circle.fill",
                            title: "Versión instalada",
                            detail: AppVersion.text,
                            tint: Tokens.textSecondary,
                            action: nil
                        )
                        separator
                        settingsRow(
                            icon: "doc.text.magnifyingglass",
                            title: "Registros",
                            detail: nil,
                            tint: Tokens.textSecondary,
                            action: {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                    state.present(.logs)
                                }
                            }
                        )
                    }
                    .padding(.horizontal, 14)
                    .glassCardBackground(cornerRadius: 14)

                    SectionLabel(text: "SOPORTE")
                    VStack(spacing: 0) {
                        Link(destination: ConfigLinks.discord) {
                            supportRow(icon: "envelope.fill", title: "Discord • Contact Dev", tint: Tokens.accentHi)
                        }
                        .buttonStyle(.plain)
                        separator
                        Link(destination: ConfigLinks.whatsapp) {
                            supportRow(icon: "bubble.left.fill", title: "WhatsApp", tint: Tokens.success)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .glassCardBackground(cornerRadius: 14)

                    Text("OYE SIRI · v\(AppVersion.text) · interfaz P0")
                        .font(.system(size: 9, weight: .medium))
                        .kerning(1.0)
                        .foregroundStyle(Tokens.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, Tokens.screenPadding)
                .padding(.vertical, 16)
            }
            .background(SheetBackground())
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                        .foregroundStyle(Tokens.accentHi)
                }
            }
        }
    }

    private func pill(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    selected ? AnyShapeStyle(Tokens.accentGradient) : AnyShapeStyle(Tokens.surface),
                    in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                        .strokeBorder(selected ? Color.clear : Tokens.stroke, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: Tokens.minTouch)
    }

    private func settingsRow(
        icon: String,
        title: String,
        detail: String?,
        tint: Color,
        action: (() -> Void)?
    ) -> some View {
        Group {
            if let action = action {
                Button(action: action) {
                    settingsRowContent(icon: icon, title: title, detail: detail, tint: tint, showsChevron: true)
                }
                .buttonStyle(.plain)
            } else {
                settingsRowContent(icon: icon, title: title, detail: detail, tint: tint, showsChevron: false)
            }
        }
    }

    private func settingsRowContent(
        icon: String,
        title: String,
        detail: String?,
        tint: Color,
        showsChevron: Bool
    ) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 26)
            Text(title)
                .font(Typography.rowTitle)
                .foregroundStyle(Tokens.textPrimary)
            Spacer(minLength: 6)
            if let detail = detail {
                Text(detail)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }

    private func supportRow(icon: String, title: String, tint: Color) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 26)
            Text(title)
                .font(Typography.rowTitle)
                .foregroundStyle(Tokens.textPrimary)
            Spacer(minLength: 6)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }

    private var separator: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 1)
    }
}
