import SwiftUI
import UIKit

/// Registro de eventos de la app: lista en memoria, copia al portapapeles y
/// borrado con confirmación.
struct RegistroView: View {
    @EnvironmentObject private var state: AppState

    @State private var showClearConfirmation = false

    private var entries: [LogEntry] {
        state.logs.sorted { $0.date > $1.date }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                actions
                if entries.isEmpty {
                    EmptyState(
                        systemImage: "list.bullet.rectangle",
                        title: "Sin registros",
                        message: "Las acciones de JARVIS se irán registrando aquí durante la sesión."
                    )
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(entries) { entry in
                            row(entry)
                            if entry.id != entries.last?.id {
                                divider
                            }
                        }
                    }
                    .glassCardBackground()
                }
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Registro")
        .navigationBarTitleDisplayMode(.inline)
        .alert("¿Borrar todos los registros?", isPresented: $showClearConfirmation) {
            Button("Cancelar", role: .cancel) {}
            Button("Borrar", role: .destructive) {
                state.clearLogs()
            }
        } message: {
            Text("Se vaciará el registro de esta sesión. No se puede deshacer.")
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "REGISTRO",
            title: "Actividad",
            subtitle: entries.isEmpty
                ? "Sin eventos todavía."
                : "\(entries.count) eventos guardados en memoria."
        )
    }

    // MARK: - Acciones

    private var actions: some View {
        VStack(spacing: 9) {
            HStack(spacing: 9) {
                SecondaryButton("Copiar", systemImage: "doc.on.doc") {
                    copyAll()
                }
                .disabled(entries.isEmpty)

                SecondaryButton("Actualizar", systemImage: "arrow.clockwise") {
                    state.showToast("Registro actualizado")
                }
            }

            Button {
                showClearConfirmation = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Borrar")
                        .font(Typography.button)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(Tokens.danger)
                .background(
                    Tokens.danger.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                        .strokeBorder(Tokens.danger.opacity(0.30), lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minHeight: Tokens.minTouch)
            .disabled(entries.isEmpty)
        }
    }

    // MARK: - Lista

    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: entry.kind.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint(for: entry.kind))
                .frame(width: 16)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.text)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(Formatting.timestamp(entry.date))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
            .padding(.leading, 38)
    }

    private func tint(for kind: LogKind) -> Color {
        switch kind {
        case .info: return Tokens.accent
        case .success: return Tokens.success
        case .warning: return Tokens.warning
        }
    }

    // MARK: - Pie

    private var footer: some View {
        Text("Los registros viven en memoria: se pierden al cerrar la app o al pulsar «Borrar».")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }

    // MARK: - Acciones

    private func copyAll() {
        let text = entries
            .map { "[\(Formatting.timestamp($0.date))] \($0.text)" }
            .joined(separator: "\n")
        UIPasteboard.general.string = text
        state.showToast("Registro copiado", style: .success)
    }
}
