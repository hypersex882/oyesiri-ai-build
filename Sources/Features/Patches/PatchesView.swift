import SwiftUI

/// Pestaña Parches: filtros, tarjetas, progreso simulado e importación demo.
struct PatchesView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                filters
                if state.filteredPatches.isEmpty {
                    EmptyState(
                        systemImage: "rectangle.stack",
                        title: "Nada por aquí",
                        message: "No hay parches con este filtro."
                    )
                } else {
                    ForEach(state.filteredPatches) { patch in
                        patchCard(patch)
                    }
                }
                importCard
                footer
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Cabecera

    private var header: some View {
        ScreenHeader(title: "Parches", subtitle: subtitle) {
            Button {
                state.showToast("Importación de paquetes simulada")
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Importar parche")
        }
    }

    private var subtitle: String {
        let applied = state.patches.filter { $0.status == .applied }.count
        return "\(state.patches.count) proyectos · \(applied) aplicados"
    }

    private var filters: some View {
        HStack(spacing: 7) {
            ForEach(PatchFilter.allCases) { filter in
                Button {
                    state.patchFilter = filter
                } label: {
                    Text(filter.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(state.patchFilter == filter ? Tokens.accentHi : Tokens.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            state.patchFilter == filter ? Tokens.accentSoft : Tokens.surface,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                state.patchFilter == filter ? Tokens.accentHi.opacity(0.30) : Tokens.stroke,
                                lineWidth: 1
                            )
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(minHeight: Tokens.minTouch)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Tarjeta de parche

    private func patchCard(_ patch: PatchProject) -> some View {
        let busy = state.busyPatchID == patch.id
        return GlassCard {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(patch.name)
                            .font(Typography.cardTitle)
                            .foregroundStyle(Tokens.textPrimary)
                        Text(patch.bundleID)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(Tokens.textTertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    StatusPill(
                        text: patch.status.title,
                        kind: patch.status == .applied ? .ok : .muted
                    )
                }

                HStack(spacing: 7) {
                    Image(systemName: "rectangle.stack")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                    Text("\(patch.rules.count) reglas")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    Text("·")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                    Text("Actualizado \(Formatting.shortDate(patch.updated))")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    Spacer(minLength: 0)
                }

                if busy {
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
                        .disabled(busy)
                    } else {
                        PrimaryButton("Aplicar", systemImage: "play.fill") {
                            state.requestApply(patch)
                        }
                        .disabled(busy)
                    }
                    SecondaryButton("Detalle", systemImage: "doc.text.magnifyingglass") {
                        state.present(.patchDetail(patch.id))
                    }
                    .disabled(busy)
                }
            }
        }
    }

    // MARK: - Importar

    private var importCard: some View {
        Button {
            state.showToast("Selector de paquetes (demo)")
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Tokens.accentHi)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Importar paquete .oys")
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textPrimary)
                    Text("Demostración: no se importa nada")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }
                Spacer(minLength: 6)
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(Tokens.stroke, style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 64)
    }

    private var footer: some View {
        Text("Los parches son simulados: no se escribe en ninguna app de destino.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
    }
}
