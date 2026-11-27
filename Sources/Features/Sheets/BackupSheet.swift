import SwiftUI

/// Hoja de copias de seguridad (creación simulada con pasos).
struct BackupSheet: View {
    @EnvironmentObject private var state: AppState
    @State private var name: String = ""
    @State private var includeData: Bool = true

    var body: some View {
        SheetShell(title: "Copias de seguridad", onClose: { state.dismissSheet() }) {
            VStack(alignment: .leading, spacing: 7) {
                Text("NOMBRE DE LA COPIA")
                    .font(Typography.micro)
                    .kerning(1.1)
                    .foregroundStyle(Tokens.textTertiary)
                TextField("Copia de seguridad", text: $name)
                    .font(Typography.body)
                    .foregroundStyle(Tokens.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 46)
                    .background(Tokens.input, in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                            .strokeBorder(Tokens.stroke, lineWidth: 1)
                    )
            }

            ToggleRow(
                title: "Incluir datos de apps",
                subtitle: "Añade ajustes y datos de ejemplo",
                isOn: $includeData
            )

            if state.backupProgressStep > 0 {
                ProgressBar(value: Double(state.backupProgressStep) / 3.0)
                HStack {
                    Text(stepLabel)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    Spacer()
                    Text("\(state.backupProgressStep)/3")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            PrimaryButton(state.backupProgressStep > 0 ? "Creando copia…" : "Crear copia", systemImage: "externaldrive.badge.timemachine") {
                state.createBackup(name: name)
            }
            .disabled(state.backupProgressStep > 0)

            SectionLabel(text: "Copias guardadas")
            if state.backups.isEmpty {
                Text("Todavía no hay copias.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                GlassCard(padding: 4) {
                    VStack(spacing: 0) {
                        ForEach(Array(state.backups.indices), id: \.self) { index in
                            let backup = state.backups[index]
                            HStack(spacing: 10) {
                                Image(systemName: "externaldrive.fill")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Tokens.success)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(backup.name)
                                        .font(Typography.captionStrong)
                                        .foregroundStyle(Tokens.textPrimary)
                                }
                                Spacer(minLength: 6)
                                Text("\(Formatting.timestamp(backup.date)) · \(Formatting.bytes(backup.bytes))")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(Tokens.textTertiary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            if index < state.backups.count - 1 {
                                divider
                            }
                        }
                    }
                }
            }

            Text("Las copias son simuladas: no se escribe ningún archivo real.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var stepLabel: String {
        switch state.backupProgressStep {
        case 1: return "Preparando archivos…"
        case 2: return "Comprimiendo datos…"
        default: return "Guardando copia…"
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
            .padding(.leading, 35)
    }
}
