import SwiftUI
import UIKit

/// Hoja de registros de la sesión (en memoria).
struct LogsSheet: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: "Registros", onClose: { state.dismissSheet() }) {
            if state.logs.isEmpty {
                EmptyState(
                    systemImage: "doc.text",
                    title: "Sin registros todavía",
                    message: "Las acciones de la demo aparecerán aquí."
                )
            } else {
                GlassCard(padding: 4) {
                    VStack(spacing: 0) {
                        ForEach(Array(state.logs.indices), id: \.self) { index in
                            logRow(state.logs[index])
                            if index < state.logs.count - 1 {
                                divider
                            }
                        }
                    }
                }
            }

            HStack(spacing: 9) {
                SecondaryButton("Copiar", systemImage: "doc.on.doc") {
                    copyLogs()
                }
                SecondaryButton("Vaciar", systemImage: "trash") {
                    state.clearLogs()
                }
            }

            Text("Los registros viven solo en memoria durante la sesión de esta demo.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
        }
    }

    private func logRow(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: entry.kind.systemImage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(color(for: entry.kind))
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.text)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(Formatting.timestamp(entry.date))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private func color(for kind: LogKind) -> Color {
        switch kind {
        case .info: return Tokens.accent
        case .success: return Tokens.success
        case .warning: return Tokens.warning
        }
    }

    private func copyLogs() {
        let text = state.logs
            .map { "[\(Formatting.timestamp($0.date))] \($0.text)" }
            .joined(separator: "\n")
        UIPasteboard.general.string = text
        state.showToast("Registros copiados", style: .success)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
            .padding(.leading, 35)
    }
}
