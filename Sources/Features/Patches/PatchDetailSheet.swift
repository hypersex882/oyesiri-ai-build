import Foundation
import SwiftUI

/// Detalle de un parche: reglas, aviso de riesgo y acciones simuladas.
struct PatchDetailSheet: View {
    let patchID: UUID
    @EnvironmentObject private var state: AppState

    private var patch: PatchProject? {
        state.patches.first(where: { $0.id == patchID })
    }

    private var isBusy: Bool {
        state.busyPatchID == patchID
    }

    var body: some View {
        SheetShell(title: patch?.name ?? "Parche", onClose: { state.dismissSheet() }) {
            if let patch = patch {
                HStack(spacing: 8) {
                    StatusPill(
                        text: patch.status.title,
                        kind: patch.status == .applied ? .ok : .muted
                    )
                    Spacer(minLength: 6)
                    Text("Actualizado \(Formatting.shortDate(patch.updated))")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }

                HStack(spacing: 7) {
                    Image(systemName: "shippingbox")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                    Text(patch.bundleID)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 7) {
                    Image(systemName: "folder")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                    Text("Directorio base: Documentos/ · Library/ · tmp/")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    Spacer(minLength: 0)
                }

                SectionLabel(text: "Reglas del parche")
                GlassCard {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(patch.rules) { rule in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rule.bundleID)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(Tokens.accentHi)
                                Text("/" + rule.path)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(Tokens.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }

                WarningBanner(text: "Aplicar un parche reemplaza archivos de la app de destino. En esta demo solo se simula: no se escribe nada.")

                if isBusy {
                    ProgressBar(value: state.patchProgress)
                    HStack {
                        Text(state.patchBusyTitle)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                        Spacer()
                        Text(Formatting.percent(state.patchProgress))
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(Tokens.textSecondary)
                    }
                }

                HStack(spacing: 9) {
                    if patch.status == .applied {
                        SecondaryButton("Restaurar", systemImage: "arrow.uturn.backward") {
                            state.requestRestore(patch)
                        }
                        .disabled(isBusy)
                    } else {
                        PrimaryButton("Aplicar", systemImage: "play.fill") {
                            state.requestApply(patch)
                        }
                        .disabled(isBusy)
                    }
                    SecondaryButton("Cerrar") {
                        state.dismissSheet()
                    }
                }

                Text("El progreso y el registro de esta hoja son simulados.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
            } else {
                Text("Este parche ya no existe en la demo.")
                    .font(Typography.body)
                    .foregroundStyle(Tokens.textSecondary)
            }
        }
    }
}
