import SwiftUI
import UIKit

/// Hoja de acciones de un archivo (siempre simuladas).
struct FileActionsSheet: View {
    let file: FileItem
    @EnvironmentObject private var state: AppState
    @State private var confirmDelete = false

    var body: some View {
        SheetShell(title: file.name, onClose: { state.dismissSheet() }) {
            GlassCard {
                VStack(alignment: .leading, spacing: 9) {
                    infoRow(title: "Tamaño", value: Formatting.bytes(file.bytes))
                    infoRow(title: "Tipo", value: file.kind.rawValue.uppercased())
                    infoRow(title: "Ruta", value: file.path)
                }
            }

            PrimaryButton("Copiar ruta", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = file.path
                state.showToast("Ruta copiada", style: .success)
            }

            SecondaryButton("Exportar (demo)", systemImage: "square.and.arrow.up") {
                state.showToast("Exportación simulada")
            }

            Button {
                confirmDelete = true
            } label: {
                Text("Eliminar (demo)")
                    .font(Typography.button)
                    .foregroundStyle(Tokens.danger)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Tokens.danger.opacity(0.10), in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                            .strokeBorder(Tokens.danger.opacity(0.30), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minHeight: Tokens.minTouch)

            Text("Esta hoja no escribe, no comparte y no borra nada: es una demostración.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .alert("¿Eliminar archivo?", isPresented: $confirmDelete) {
            Button("Cancelar", role: .cancel) {}
            Button("Eliminar", role: .destructive) {
                state.dismissSheet()
                state.showToast("Eliminación simulada en la demo", style: .info)
            }
        } message: {
            Text("Esta acción es una demostración: no se borra nada.")
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .frame(width: 54, alignment: .leading)
            Text(value)
                .font(value.count > 26 ? Typography.mono : Typography.caption)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(2)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
    }
}
