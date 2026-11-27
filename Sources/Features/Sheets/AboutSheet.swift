import SwiftUI

/// Hoja «Acerca de».
struct AboutSheet: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: "Acerca de", onClose: { state.dismissSheet() }) {
            VStack(spacing: 12) {
                BrandMark(size: 56)
                Wordmark(size: 22)
                Text("Prototipo de interfaz v1. Demostración sin conexión: no modifica el sistema ni instala nada.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)

            GlassCard {
                VStack(spacing: 0) {
                    row(title: "Versión", value: AppVersion.text)
                    divider
                    row(title: "Canal", value: "Estable")
                    divider
                    row(title: "Fase", value: "P0 · esqueleto")
                }
            }

            Text("Los datos de la app son de ejemplo. La lógica real se conectará en P1 a través de los protocolos de AppEnvironment.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Tokens.textPrimary)
        }
        .frame(minHeight: 40)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
    }
}
