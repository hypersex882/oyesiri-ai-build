import SwiftUI

/// Enlaces reales de la app de referencia (mismos que Configuración).
enum ConfigLinks {
    static let discord = URL(string: "https://discord.gg/7gVfW48G4j")!
    static let instagram = URL(string: "https://instagram.com/hyperss.studio")!
    static let tiktok = URL(string: "https://tiktok.com/@hyperlfnm2022")!
    static let whatsapp = URL(string: "https://wa.me/584221790574")!
}

/// Pestaña Configuración: licencia, accesos y contacto, replicando la
/// configuración de la app de referencia (mismos enlaces).
struct ConfigView: View {
    @EnvironmentObject private var state: AppState
    @State private var showSettings = false

    private static let expiryFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter
    }()

    private var statusText: String {
        if state.isDemoSession { return "DEMO" }
        return state.isLoggedIn ? "ACTIVA" : "SIN SESIÓN"
    }

    private var statusKind: PillKind {
        if state.isDemoSession { return .warn }
        return state.isLoggedIn ? .ok : .off
    }

    private var expiryDate: String {
        let date = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        return Self.expiryFormatter.string(from: date)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                licenseCard
                accessSection
                socialSection
                footer
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showSettings) {
            ConfigSettingsSheet()
                .environmentObject(state)
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        HStack(alignment: .center) {
            Text("CONFIG")
                .font(Typography.screenTitle)
                .foregroundStyle(Tokens.textPrimary)
            Spacer()
            StatusPill(text: statusText, kind: statusKind)
        }
    }

    // MARK: - Licencia

    private var licenseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "LICENCIA")
                Spacer()
                Text("v\(AppVersion.text)")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }
            HStack(spacing: 8) {
                statCard("ACTIVACIÓN", statusText)
                statCard("DURACIÓN", "30 DÍAS")
            }
            HStack(spacing: 8) {
                statCard("EXPIRA", expiryDate)
                statCard("RESTANTE", "30 DÍAS")
            }
        }
        .padding(14)
        .glassCardBackground(cornerRadius: 18)
    }

    private func statCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 8, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Accesos

    private var accessSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "ACCESOS")
            VStack(spacing: 0) {
                ListRow(
                    systemImage: "gearshape.fill",
                    title: "Ajustes",
                    subtitle: "Tema, idioma y versión",
                    action: { showSettings = true }
                )
                separator
                ListRow(
                    systemImage: "arrow.down.circle.fill",
                    title: "Buscar actualizaciones",
                    detail: AppVersion.marketing,
                    tint: Tokens.success,
                    action: { state.present(.update) }
                )
                separator
                ListRow(
                    systemImage: "key.fill",
                    title: "Mi licencia",
                    subtitle: "Estado y clave",
                    tint: Tokens.warning,
                    action: { state.present(.license) }
                )
                separator
                ListRow(
                    systemImage: "waveform.path.ecg",
                    title: "Diagnóstico",
                    subtitle: "Dispositivo y compatibilidad",
                    tint: Tokens.textSecondary,
                    action: { state.present(.diagnostics) }
                )
                separator
                ListRow(
                    systemImage: "doc.text.magnifyingglass",
                    title: "Registros",
                    subtitle: "Actividad de la app",
                    tint: Tokens.textSecondary,
                    action: { state.present(.logs) }
                )
                separator
                ListRow(
                    systemImage: "info.circle.fill",
                    title: "Acerca de",
                    detail: AppVersion.text,
                    tint: Tokens.textSecondary,
                    action: { state.present(.about) }
                )
            }
            .padding(.horizontal, 14)
            .glassCardBackground(cornerRadius: 14)
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 1)
    }

    // MARK: - Social / Contacto (mismos enlaces)

    private var socialSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "SOCIAL / CONTACT")
            VStack(spacing: 0) {
                socialLink(
                    ConfigLinks.discord,
                    icon: "bubble.left.and.bubble.right.fill",
                    tint: Color(red: 0.42, green: 0.50, blue: 0.98),
                    title: "Discord",
                    subtitle: "Comunidad y soporte"
                )
                separator
                socialLink(
                    ConfigLinks.instagram,
                    icon: "camera.fill",
                    tint: Color(red: 0.95, green: 0.35, blue: 0.55),
                    title: "Instagram",
                    subtitle: "@hyperss.studio"
                )
                separator
                socialLink(
                    ConfigLinks.tiktok,
                    icon: "music.note",
                    tint: Color(red: 0.35, green: 0.90, blue: 0.85),
                    title: "TikTok",
                    subtitle: "@hyperlfnm2022"
                )
                separator
                socialLink(
                    ConfigLinks.whatsapp,
                    icon: "phone.fill",
                    tint: Tokens.success,
                    title: "WhatsApp",
                    subtitle: "Contactar al desarrollador"
                )
            }
            .padding(.horizontal, 14)
            .glassCardBackground(cornerRadius: 14)
        }
    }

    private func socialLink(
        _ url: URL,
        icon: String,
        tint: Color,
        title: String,
        subtitle: String
    ) -> some View {
        Link(destination: url) {
            HStack(spacing: 11) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Typography.rowTitle)
                        .foregroundStyle(Tokens.textPrimary)
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
            }
            .padding(.vertical, 10)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Pie

    private var footer: some View {
        VStack(spacing: 4) {
            Text("OYE SIRI · v\(AppVersion.text)")
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.6)
                .foregroundStyle(Tokens.textTertiary)
            Text("Interfaz P0 · sin parches")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Tokens.textTertiary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

// MARK: - Hoja de ajustes

struct ConfigSettingsSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionLabel(text: "APARIENCIA")
                    themeSelector
                    languageSelector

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
                            HStack(spacing: 11) {
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Color(red: 0.42, green: 0.50, blue: 0.98))
                                    .frame(width: 26)
                                Text("Contactar al desarrollador")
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
                        .buttonStyle(.plain)
                        separator
                        Link(destination: ConfigLinks.whatsapp) {
                            HStack(spacing: 11) {
                                Image(systemName: "phone.fill")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Tokens.success)
                                    .frame(width: 26)
                                Text("WhatsApp")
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

    private var themeSelector: some View {
        HStack(spacing: 8) {
            ForEach(ThemeMode.allCases) { mode in
                pill(title: mode.title, selected: state.themeMode == mode) {
                    state.setTheme(mode)
                }
            }
        }
    }

    private var languageSelector: some View {
        HStack(spacing: 8) {
            ForEach(AppLanguage.allCases) { language in
                pill(title: language.shortTitle, selected: state.language == language) {
                    state.setLanguage(language)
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
                    settingsRowContent(
                        icon: icon,
                        title: title,
                        detail: detail,
                        tint: tint,
                        showsChevron: true
                    )
                }
                .buttonStyle(.plain)
            } else {
                settingsRowContent(
                    icon: icon,
                    title: title,
                    detail: detail,
                    tint: tint,
                    showsChevron: false
                )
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

    private var separator: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 1)
    }
}
