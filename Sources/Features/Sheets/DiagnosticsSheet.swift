import SwiftUI
import UIKit

/// Hoja de diagnóstico: comprobaciones mock y copia de informe.
struct DiagnosticsSheet: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: "Diagnóstico", onClose: { state.dismissSheet() }) {
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    row(title: "Backend", value: state.device.backendConnected ? "Conectado" : "Sin conexión", isOn: state.device.backendConnected)
                    row(title: "App Group", value: state.device.appGroupActive ? "Activo" : "Inactivo", isOn: state.device.appGroupActive)
                    row(title: "iOS", value: state.device.systemName, isOn: true)
                    row(title: "Motor", value: state.device.kernel, isOn: true)
                    row(title: "Versión", value: AppVersion.text, isOn: true)
                }
            }

            WarningBanner(text: "Informe informativo del dispositivo y del estado de la conexión segura.")

            PrimaryButton("Copiar informe", systemImage: "doc.on.doc") {
                copyReport()
            }

            Text("El informe copiado contiene datos del dispositivo y de la versión instalada.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(title: String, value: String, isOn: Bool) -> some View {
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

    private func copyReport() {
        let report = """
        OYE SIRI · informe de diagnóstico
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
