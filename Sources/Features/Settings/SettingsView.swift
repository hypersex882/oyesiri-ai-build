import SwiftUI
import UIKit

/// Pestaña Ajustes: cuenta, apariencia, actualización, diagnóstico, datos y acerca de.
struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @AppStorage("jarvis.videoBackgroundEnabled") private var videoBackgroundEnabled = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                ScreenHeader(title: "Ajustes", subtitle: "Sesión de demostración")
                accountCard
                appearanceSection
                updateSection
                diagnosticsSection
                dataSection
                aboutSection
                footer
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Cuenta

    private var accountCard: some View {
        GlassCard {
            HStack(spacing: 13) {
                Text("OS")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
                    .background(Tokens.logoGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Cuenta demo")
                        .font(Typography.cardTitle)
                        .foregroundStyle(Tokens.textPrimary)
                    Text("Prototipo · sin cuenta real")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    HStack(spacing: 6) {
                        StatusPill(text: "Activa", kind: .ok)
                        Text("31/12/2026")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Tokens.textTertiary)
                    }
                }

                Spacer(minLength: 4)

                Button {
                    state.present(.license)
                } label: {
                    Text("Gestionar")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tokens.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(minHeight: Tokens.minTouch)
            }
        }
    }

    // MARK: - Apariencia

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Apariencia")
            GlassCard {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Text("Tema")
                            .font(Typography.rowTitle)
                            .foregroundStyle(Tokens.textPrimary)
                        Spacer(minLength: 6)
                        themeSelector
                    }
                    divider
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Idioma")
                                .font(Typography.rowTitle)
                                .foregroundStyle(Tokens.textPrimary)
                            Text("Español / English")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textTertiary)
                        }
                        Spacer(minLength: 6)
                        languageSelector
                    }
                    divider
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Fondo animado")
                                .font(Typography.rowTitle)
                                .foregroundStyle(Tokens.textPrimary)
                            Text("Vídeo de rayos y nubes")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textTertiary)
                        }
                        Spacer(minLength: 6)
                        Toggle("", isOn: $videoBackgroundEnabled)
                            .labelsHidden()
                            .tint(Tokens.accent)
                    }
                }
            }
        }
    }

    private var themeSelector: some View {
        HStack(spacing: 2) {
            ForEach(ThemeMode.allCases) { mode in
                segmentButton(
                    title: mode.title,
                    selected: state.themeMode == mode
                ) {
                    state.setTheme(mode)
                }
            }
        }
        .padding(3)
        .background(Tokens.input, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private var languageSelector: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases) { language in
                segmentButton(
                    title: language.shortTitle,
                    selected: state.language == language
                ) {
                    state.setLanguage(language)
                }
            }
        }
        .padding(3)
        .background(Tokens.input, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func segmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(
                    selected ? Tokens.surfaceStrong : Color.clear,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 40)
    }

    // MARK: - Actualización

    private var updateSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Actualización")
            GlassCard {
                VStack(spacing: 0) {
                    settingRow(title: "Versión") {
                        Text(versionText)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    divider
                    settingRow(title: "Canal") {
                        Text("Estable")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    divider
                    Button {
                        state.present(.update)
                    } label: {
                        settingRow(title: "Buscar actualización", subtitle: state.updateInfo.isUpdateAvailable ? "Nueva versión disponible" : nil) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Tokens.textTertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Diagnóstico

    /// Version y build reales del bundle (no hardcodeados).
    private var versionText: String { AppVersion.text }

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Diagnóstico")
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    diagRow(title: "Backend", value: state.device.backendConnected ? "Conectado" : "Sin conexión", isOn: state.device.backendConnected)
                    diagRow(title: "App Group", value: state.device.appGroupActive ? "Activo" : "Inactivo", isOn: state.device.appGroupActive)
                    diagRow(title: "iOS", value: state.device.systemName, isOn: true)
                    diagRow(title: "Motor", value: state.device.kernel, isOn: true)
                    divider
                    HStack(spacing: 9) {
                        PrimaryButton("Copiar informe") {
                            copyReport()
                        }
                        SecondaryButton("Detalle") {
                            state.present(.diagnostics)
                        }
                    }
                    Text("Comprobaciones simuladas en esta demo.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }
            }
        }
    }

    private func diagRow(title: String, value: String, isOn: Bool) -> some View {
        HStack(spacing: 9) {
            Circle()
                .fill(isOn ? Tokens.success : Tokens.warning)
                .frame(width: 7, height: 7)
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
        }
    }

    // MARK: - Datos

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Datos")
            GlassCard(padding: 4) {
                VStack(spacing: 0) {
                    ListRow(
                        systemImage: "doc.text",
                        title: "Registros",
                        subtitle: "\(state.logs.count) entradas",
                        action: { state.present(.logs) }
                    )
                    divider
                    ListRow(
                        systemImage: "externaldrive.badge.timemachine",
                        title: "Copias de seguridad",
                        subtitle: "\(state.backups.count) guardadas",
                        action: { state.present(.backup) }
                    )
                    divider
                    ListRow(
                        systemImage: "arrow.counterclockwise",
                        title: "Restaurar demo",
                        subtitle: "Borra los cambios de la sesión",
                        tint: Tokens.danger,
                        action: { state.requestReset() }
                    )
                }
            }
        }
    }

    // MARK: - Acerca de

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Acerca de")
            GlassCard {
                VStack(spacing: 11) {
                    Wordmark(size: 20)
                    Text("Prototipo de interfaz v1. Demostración sin conexión: no modifica el sistema ni instala nada.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        state.requestSignOut()
                    } label: {
                        Text("Cerrar sesión")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.danger)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: Tokens.minTouch)
                            .background(
                                Tokens.danger.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(Tokens.danger.opacity(0.28), lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 5) {
            Text("JARVIS · P0 · datos de ejemplo")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
            Text("Siri fuera de la app: «Oye Siri, activar parches en JARVIS»")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Tokens.textTertiary.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Utilidades

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
    }

    private func settingRow<Accessory: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }
            }
            Spacer(minLength: 8)
            accessory()
        }
        .frame(minHeight: 48)
    }

    private func copyReport() {
        let report = """
        JARVIS · informe de diagnóstico (demo)
        Plataforma: \(state.device.systemName)
        Backend: \(state.device.backendConnected ? "conectado" : "sin conexión")
        App Group: \(state.device.appGroupActive ? "activo" : "inactivo")
        Motor: \(state.device.kernel)
        Versión: \(AppVersion.text)
        """
        UIPasteboard.general.string = report
        state.showToast("Informe copiado", style: .success)
    }
}
