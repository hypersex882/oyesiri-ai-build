import SwiftUI

/// Pestaña Archivos: apps, carpetas y ficheros de ejemplo (2 niveles).
struct FilesView: View {
    @EnvironmentObject private var state: AppState
    @State private var searchText: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                if state.selectedContainer != nil {
                    breadcrumb
                }
                if showsSearch {
                    SearchField(text: $searchText, placeholder: "Buscar apps o archivos")
                }
                content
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
        ScreenHeader(title: "Archivos", subtitle: subtitle) {
            HStack(spacing: 4) {
                if state.selectedContainer != nil {
                    Button {
                        if state.selectedFolder != nil {
                            state.closeFolder()
                        } else {
                            state.closeContainer()
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Atrás")
                }
                Button {
                    state.reloadFiles()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Actualizar")
            }
        }
    }

    private var subtitle: String {
        if let container = state.selectedContainer {
            return container.bundleID
        }
        return "\(state.containers.count) aplicaciones detectadas · datos de ejemplo"
    }

    private var breadcrumb: some View {
        HStack(spacing: 8) {
            Text("Aplicaciones")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
            Text("/")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
            Text(state.selectedContainer?.name ?? "")
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
            if let folder = state.selectedFolder {
                Text("/")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                Text(folder.name)
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.accentHi)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var showsSearch: Bool {
        state.selectedContainer == nil || state.selectedFolder != nil
    }

    // MARK: - Contenido

    @ViewBuilder
    private var content: some View {
        if state.filesLoading {
            loadingCard
        } else if state.selectedContainer == nil {
            containerList
        } else if state.selectedFolder == nil {
            folderList
        } else {
            fileList
        }
    }

    private var loadingCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(0..<4, id: \.self) { _ in
                    HStack(spacing: 11) {
                        SkeletonShimmer(height: 34)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 6) {
                            SkeletonShimmer(height: 11)
                                .frame(width: 150)
                            SkeletonShimmer(height: 9)
                                .frame(width: 90)
                        }
                    }
                }
                Text("Cargando carpeta…")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
    }

    @ViewBuilder
    private var containerList: some View {
        SectionLabel(text: "Aplicaciones")
        if filteredContainers.isEmpty {
            EmptyState(
                systemImage: "folder",
                title: "Sin resultados",
                message: "No hay apps que coincidan con la búsqueda."
            )
        } else {
            GlassCard(padding: 4) {
                VStack(spacing: 0) {
                    ForEach(Array(filteredContainers.indices), id: \.self) { index in
                        let container = filteredContainers[index]
                        ListRow(
                            systemImage: containerIcon(container),
                            title: container.name,
                            subtitle: container.bundleID,
                            detail: Formatting.bytes(container.bytes),
                            tint: tintColor(container.tint),
                            action: { state.openContainer(container) }
                        )
                        if index < filteredContainers.count - 1 {
                            rowSeparator
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var folderList: some View {
        if let container = state.selectedContainer {
            SectionLabel(text: "Carpetas")
            GlassCard(padding: 4) {
                VStack(spacing: 0) {
                    ForEach(Array(container.folders.indices), id: \.self) { index in
                        let folder = container.folders[index]
                        ListRow(
                            systemImage: "folder.fill",
                            title: folder.name,
                            subtitle: folder.detail,
                            detail: "\(folder.files.count)",
                            tint: Tokens.warning,
                            action: { state.openFolder(folder) }
                        )
                        if index < container.folders.count - 1 {
                            rowSeparator
                        }
                    }
                }
            }
            Text("Contenido simulado: ningún archivo real se abre ni se modifica.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
        }
    }

    @ViewBuilder
    private var fileList: some View {
        if let folder = state.selectedFolder {
            SectionLabel(text: folder.name)
            if filteredFiles.isEmpty {
                EmptyState(
                    systemImage: "shippingbox",
                    title: "Carpeta vacía",
                    message: "Aquí no hay nada en la demo. Prueba otra carpeta o vuelve atrás."
                )
            } else {
                GlassCard(padding: 4) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredFiles.indices), id: \.self) { index in
                            let file = filteredFiles[index]
                            ListRow(
                                systemImage: file.systemImage,
                                title: file.name,
                                subtitle: folder.name,
                                detail: Formatting.bytes(file.bytes),
                                tint: Tokens.textSecondary,
                                action: { state.present(.fileActions(file)) }
                            )
                            if index < filteredFiles.count - 1 {
                                rowSeparator
                            }
                        }
                    }
                }
                Text("Toca un archivo para ver sus acciones (solo demostración).")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
            .padding(.leading, 37)
    }

    private var footer: some View {
        Text("Datos de ejemplo. La app real leerá los contenedores del dispositivo en P1.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
    }

    // MARK: - Datos filtrados

    private var filteredContainers: [AppContainer] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return state.containers }
        return state.containers.filter {
            $0.name.lowercased().contains(query) || $0.bundleID.lowercased().contains(query)
        }
    }

    private var filteredFiles: [FileItem] {
        guard let folder = state.selectedFolder else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return folder.files }
        return folder.files.filter { $0.name.lowercased().contains(query) }
    }

    // MARK: - Presentación

    private func tintColor(_ tint: ContainerTint) -> Color {
        switch tint {
        case .red: return Tokens.color(hex: 0xFF6A76)
        case .violet: return Tokens.color(hex: 0x8B5CF6)
        case .teal: return Tokens.color(hex: 0x22C1A8)
        case .amber: return Tokens.color(hex: 0xF2B545)
        case .blue: return Tokens.color(hex: 0x5B8DEF)
        case .slate: return Tokens.color(hex: 0x6B7280)
        }
    }

    private func containerIcon(_ container: AppContainer) -> String {
        switch container.name {
        case "Notas de Aurora": return "doc.text.fill"
        case "Pixel Studio": return "paintpalette.fill"
        case "Vault Player": return "play.rectangle.fill"
        case "TaskFlow": return "checkmark.circle.fill"
        case "Nimbus Fotos": return "photo.fill"
        default: return "folder.fill"
        }
    }
}
