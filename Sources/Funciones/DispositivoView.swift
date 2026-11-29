import SwiftUI
import UIKit

/// Pantalla «Dispositivo» de la pestaña Funciones: compatibilidad del motor,
/// MobileGestalt de solo lectura, licencia/UDID y matriz de versiones
/// verificadas. Se empuja desde `FuncionesHubView`.
struct DispositivoView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared
    @Environment(\.dismiss) private var dismiss

    // MARK: - Derivados

    private var license: RemoteLicense? { state.remoteSession?.license }

    private var isLicenseActive: Bool { license?.isActive ?? false }

    private var licenseStatusText: String {
        guard license != nil else { return "Sin licencia" }
        return isLicenseActive ? "Activa" : "Expirada"
    }

    private var licenseStatusTint: Color {
        guard license != nil else { return Tokens.textTertiary }
        return isLicenseActive ? Tokens.success : Tokens.danger
    }

    private var appGroupText: String {
        let availability = SupportPolicy.appGroupAvailable ? "sí" : "no"
        return availability + " · " + (ExploitSupport.appGroupIdentifier ?? "—")
    }

    private var maskedUDID: String {
        let clean = state.verifiedUDID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "—" }
        return "••••••" + String(clean.suffix(6))
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                compatibilityCard
                gestaltCard
                licenseCard
                SectionLabel(text: "MATRIZ DE COMPATIBILIDAD")
                compatibilityTable
                actions
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Dispositivo")
        .navigationBarTitleDisplayMode(.inline)
        // El hub oculta la barra; al entrar aquí se muestra con un Atrás
        // explícito y se desactiva el swipe de borde para que el contenido no
        // se desplace de derecha a izquierda por accidente.
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                        Text("Atrás")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(Tokens.textPrimary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Volver")
            }
        }
        .background(
            InteractivePopDisabled()
                .frame(width: 0, height: 0)
        )
        .task { engine.refreshAll() }
    }

    // MARK: - Compatibilidad

    private var compatibilityCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    Text(engine.assessment.supported ? "SOPORTADO" : "NO SOPORTADO")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(engine.assessment.supported ? Tokens.success : Tokens.danger)
                    Spacer(minLength: 6)
                    StatusPill(
                        text: engine.assessment.backendLabel.uppercased(),
                        kind: engine.assessment.supported ? .ok : .bad
                    )
                }
                Text(engine.assessment.reason)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().overlay(Tokens.separator)
                deviceRow("MODELO", FuncionesDevice.machine, monospaced: true)
                deviceRow("iOS", FuncionesDevice.systemVersion, monospaced: true)
                deviceRow("BUILD", FuncionesDevice.build, monospaced: true)
                deviceRow("CHIP", FuncionesDevice.chipFamily)
                deviceRow("APP GROUP", appGroupText, monospaced: true)
            }
        }
    }

    // MARK: - MobileGestalt (solo lectura)

    private var gestaltCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("DISPOSITIVO")
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(1.3)
                        .foregroundStyle(Tokens.accent)
                    Spacer(minLength: 6)
                    StatusPill(
                        text: engine.gestalt.available ? "DISPONIBLE" : "NO DISPONIBLE",
                        kind: engine.gestalt.available ? .ok : .off
                    )
                }
                WarningBanner(
                    text: "Solo lectura. Cambiar la región exige reiniciar el dispositivo y no está incluido en esta build."
                )
                Divider().overlay(Tokens.separator)
                deviceRow("REGIÓN", engine.gestalt.regionCode, monospaced: true)
                deviceRow("REGION INFO", engine.gestalt.regionInfo, monospaced: true)
                deviceRow("PRODUCTO", engine.gestalt.productType, monospaced: true)
                deviceRow("CLASE", engine.gestalt.deviceClass, monospaced: true)
                deviceRow("BUILD", engine.gestalt.buildVersion, monospaced: true)
                deviceRow("DISPONIBLE", engine.gestalt.available ? "sí" : "no")
            }
        }
    }

    // MARK: - Licencia y UDID

    private var licenseCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("LICENCIA / UDID")
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(1.3)
                        .foregroundStyle(Tokens.accent)
                    Spacer(minLength: 6)
                    StatusPill(
                        text: licenseStatusText.uppercased(),
                        kind: isLicenseActive ? .ok : .bad
                    )
                }
                Divider().overlay(Tokens.separator)
                deviceRow("PLAN", license?.plan ?? "—")
                deviceRow("ESTADO", licenseStatusText, tint: licenseStatusTint)
                deviceRow("CLAVE", license?.keyMasked ?? "—", monospaced: true)
                deviceRow("UDID", maskedUDID, monospaced: true)
                deviceRow("APP", AppVersion.text, monospaced: true)
            }
        }
    }

    // MARK: - Matriz de compatibilidad

    private var compatibilityTable: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(SupportPolicy.verifiedRanges.enumerated()), id: \.offset) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: item.element.supported ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(item.element.supported ? Tokens.success : Tokens.danger)
                        Text(item.element.label)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                    }
                    .padding(.vertical, 9)
                    if item.offset < SupportPolicy.verifiedRanges.count - 1 {
                        Divider().overlay(Tokens.separator)
                    }
                }
            }
        }
    }

    // MARK: - Acciones

    private var actions: some View {
        VStack(spacing: 10) {
            PrimaryButton("Copiar informe", systemImage: "doc.on.doc") {
                copyReport()
            }
            SecondaryButton("Actualizar", systemImage: "arrow.clockwise") {
                engine.refreshAll()
                state.showToast("Datos del dispositivo actualizados")
            }
        }
        .padding(.top, 4)
    }

    private func copyReport() {
        UIPasteboard.general.string = reportText
        state.showToast("Informe del dispositivo copiado", style: .success)
    }

    // MARK: - Filas

    private func deviceRow(
        _ title: String,
        _ value: String,
        monospaced: Bool = false,
        tint: Color = Tokens.textPrimary
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(
                    monospaced
                        ? .system(size: 12, weight: .semibold, design: .monospaced)
                        : .system(size: 12, weight: .semibold)
                )
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
    }

    // MARK: - Informe de texto

    private var reportText: String {
        var lines: [String] = []
        let supportLabel = engine.assessment.supported ? "SOPORTADO" : "NO SOPORTADO"
        let gestaltAvailability = engine.gestalt.available ? "sí" : "no"
        lines.append("JARVIS · INFORME DEL DISPOSITIVO")
        lines.append("Generado: " + Formatting.timestamp(Date()))
        lines.append("")
        lines.append("COMPATIBILIDAD")
        lines.append("Resultado: " + supportLabel)
        lines.append("Backend: " + engine.assessment.backendLabel)
        lines.append("Motivo: " + engine.assessment.reason)
        lines.append("")
        lines.append("HARDWARE")
        lines.append("Modelo: " + FuncionesDevice.machine)
        lines.append("iOS: " + FuncionesDevice.systemVersion)
        lines.append("Build: " + FuncionesDevice.build)
        lines.append("Chip: " + FuncionesDevice.chipFamily)
        lines.append("App Group: " + appGroupText)
        lines.append("")
        lines.append("DISPOSITIVO (SOLO LECTURA)")
        lines.append("Región: " + engine.gestalt.regionCode)
        lines.append("RegionInfo: " + engine.gestalt.regionInfo)
        lines.append("ProductType: " + engine.gestalt.productType)
        lines.append("DeviceClass: " + engine.gestalt.deviceClass)
        lines.append("BuildVersion: " + engine.gestalt.buildVersion)
        lines.append("Disponible: " + gestaltAvailability)
        lines.append("")
        lines.append("LICENCIA")
        lines.append("Plan: " + (license?.plan ?? "—"))
        lines.append("Estado: " + licenseStatusText)
        lines.append("Clave: " + (license?.keyMasked ?? "—"))
        lines.append("UDID: " + maskedUDID)
        lines.append("App: " + AppVersion.text)
        lines.append("")
        lines.append("MATRIZ DE COMPATIBILIDAD")
        for range in SupportPolicy.verifiedRanges {
            let marker = range.supported ? "[OK] " : "[NO] "
            lines.append(marker + range.label)
        }
        return lines.joined(separator: "\n")
    }
}
