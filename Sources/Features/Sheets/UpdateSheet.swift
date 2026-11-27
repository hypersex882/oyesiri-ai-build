import SwiftUI

/// Hoja de actualización (simulada).
struct UpdateSheet: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: "Actualización", onClose: { state.dismissSheet() }) {
            GlassCard {
                VStack(spacing: 0) {
                    row(title: "Versión instalada", value: state.updateInfo.installedVersion)
                    divider
                    row(title: "Última publicada", value: state.updateInfo.latestVersion)
                    divider
                    HStack(spacing: 8) {
                        Text("Estado")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                        Spacer(minLength: 6)
                        StatusPill(
                            text: state.updateInfo.isUpdateAvailable ? "Disponible" : "Al día",
                            kind: state.updateInfo.isUpdateAvailable ? .warn : .ok
                        )
                    }
                    .frame(minHeight: 40)
                }
            }

            if state.updateChecking {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(Tokens.accentHi)
                    Text("Comprobando…")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            if state.updateInfo.isUpdateAvailable {
                SectionLabel(text: "Novedades")
                GlassCard {
                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(state.updateInfo.notes, id: \.self) { note in
                            Text("· " + note)
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                PrimaryButton("Actualizar (demo)", systemImage: "arrow.down.circle.fill") {
                    state.installUpdateMock()
                }
            }

            SecondaryButton("Buscar actualización", systemImage: "arrow.clockwise") {
                state.checkUpdates()
            }
            .disabled(state.updateChecking)

            Text("La comprobación y la descarga son simuladas: no hay red ni instalación.")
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
