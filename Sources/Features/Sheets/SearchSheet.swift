import SwiftUI

/// Hoja de búsqueda de repositorio (fuentes de paquetes, demo).
struct SearchSheet: View {
    @EnvironmentObject private var state: AppState
    @State private var query: String = ""

    var body: some View {
        SheetShell(title: "Búsqueda de repositorio", onClose: { state.dismissSheet() }) {
            SectionLabel(text: "Fuentes de paquetes")
            SearchField(text: $query, placeholder: "Nombre o URL del repositorio")

            GlassCard(padding: 4) {
                VStack(spacing: 0) {
                    if filteredRepositories.isEmpty {
                        Text("Sin resultados para «\(query)».")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    } else {
                        ForEach(Array(filteredRepositories.indices), id: \.self) { index in
                            repositoryRow(filteredRepositories[index])
                            if index < filteredRepositories.count - 1 {
                                divider
                            }
                        }
                    }
                }
            }

            Text("En la app real, un repositorio añade una fuente de paquetes. Aquí es una demostración.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var filteredRepositories: [RepositorySource] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return state.repositories }
        return state.repositories.filter {
            $0.name.lowercased().contains(clean) || $0.url.lowercased().contains(clean)
        }
    }

    private func repositoryRow(_ repository: RepositorySource) -> some View {
        HStack(spacing: 11) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Tokens.textSecondary)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(repository.name)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                Text(repository.url)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 6)
            if repository.isAdded {
                StatusPill(text: "Añadido", kind: .ok)
            } else {
                Button {
                    state.addRepository(repository)
                } label: {
                    Text("Añadir")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tokens.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Tokens.stroke, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(minHeight: Tokens.minTouch)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
            .padding(.leading, 37)
    }
}
