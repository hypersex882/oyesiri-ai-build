import Foundation
import SwiftUI
import UIKit

// MARK: - Archivos

/// Catálogo real de contenedores resueltos por el motor y navegador del sistema
/// de archivos de cada app, con medidas y operaciones reales sobre el contenedor.
struct ArchivosView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared
    @State private var search: String = ""
    @State private var measured: [String: Int64] = [:]
    @State private var measuring: Set<String> = []

    private var filteredContainers: [ContainerItem] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return engine.containers }
        return engine.containers.filter { $0.displayName.lowercased().contains(query) || $0.bundleID.lowercased().contains(query) }
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if !engine.assessment.supported {
                    WarningBanner(text: "Sin acceso al motor (\(engine.assessment.backendLabel)): este iOS no permite leer contenedores de otras apps. \(engine.assessment.reason)")
                }
                SearchField(text: $search, placeholder: "Buscar por app o bundle")
                statusRow
                content
            }
            .padding(.horizontal, 18).padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Archivos").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .refreshable { await engine.reloadContainers() }
        .task {
            if engine.containers.isEmpty && !engine.isLoadingContainers {
                await engine.reloadContainers()
            }
        }
    }

    private var statusRow: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                SectionLabel(text: "CONTENEDORES")
                Spacer(minLength: 8)
                StatusPill(text: engine.isLoadingContainers ? "Cargando" : "\(filteredContainers.count) de \(engine.containers.count)", kind: engine.isLoadingContainers ? .warn : .muted)
            }
            Text(engine.containerStatus).font(Typography.caption).foregroundStyle(Tokens.textTertiary).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var content: some View {
        if engine.isLoadingContainers && engine.containers.isEmpty {
            loadingCard
        } else if engine.containers.isEmpty {
            EmptyState(systemImage: "tray", title: "Sin contenedores", message: engine.containerStatus, actionTitle: "Reintentar", action: { reloadContainers() })
                .glassCardBackground()
        } else if filteredContainers.isEmpty {
            EmptyState(systemImage: "magnifyingglass", title: "Sin resultados", message: "Ningún contenedor coincide con «\(search)».", actionTitle: "Limpiar búsqueda", action: { search = "" })
                .glassCardBackground()
        } else {
            LazyVStack(spacing: 8) {
                ForEach(filteredContainers) { container in
                    containerRow(container)
                }
            }
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 11) {
            ProgressView().tint(Tokens.accentHi)
            Text("Buscando contenedores…").font(Typography.caption).foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(15)
        .glassCardBackground(cornerRadius: 14)
    }

    private func containerRow(_ container: ContainerItem) -> some View {
        HStack(spacing: 9) {
            NavigationLink {
                NavegadorCarpetasView(container: container)
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: container.isGame ? "gamecontroller.fill" : "folder.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(container.isGame ? Tokens.accentHi : Tokens.warning).frame(width: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(container.displayName).font(Typography.rowTitle).foregroundStyle(Tokens.textPrimary).lineLimit(1)
                        Text(container.bundleID).font(Typography.mono).foregroundStyle(Tokens.textTertiary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Tokens.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            measureButton(container)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .glassCardBackground(cornerRadius: 14)
    }

    @ViewBuilder
    private func measureButton(_ container: ContainerItem) -> some View {
        let isMeasuring = measuring.contains(container.bundleID)
        let sizeText = measured[container.bundleID].map { Formatting.bytes($0) }
        Button {
            measure(container)
        } label: {
            HStack(spacing: 4) {
                if isMeasuring {
                    ProgressView().tint(Tokens.accentHi).scaleEffect(0.7)
                }
                Text(sizeText ?? "MEDIR").font(.system(size: 10, weight: .heavy)).kerning(0.8).foregroundStyle(sizeText == nil ? Tokens.accentHi : Tokens.success)
            }
            .frame(minWidth: 52)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(Tokens.accentSoft, in: Capsule())
            .overlay(Capsule().strokeBorder(Tokens.accentHi.opacity(0.30), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isMeasuring)
        .accessibilityLabel("Medir \(container.displayName)")
    }

    private func reloadContainers() { Task { await engine.reloadContainers() } }
    private func measure(_ container: ContainerItem) {
        guard !measuring.contains(container.bundleID) else { return }
        measuring.insert(container.bundleID)
        Task {
            let bytes = await engine.measureContainer(container)
            measured[container.bundleID] = bytes
            measuring.remove(container.bundleID)
            let text = "\(container.displayName): \(Formatting.bytes(bytes))"
            state.appendLog("Medición · \(text)", kind: .info)
            state.showToast(text, style: .success)
        }
    }
}

// MARK: - Navegador de carpetas

/// Navegador del sistema de archivos de un contenedor: lista ordenada
/// (carpetas primero), operaciones reales y salto al inspector de archivos.
struct NavegadorCarpetasView: View {
    let container: ContainerItem

    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared
    @State private var path: String = ""
    @State private var entries: [FsEntry] = []
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var prompt: FolderPrompt?
    @State private var renameText = ""
    @State private var octalText = ""
    @State private var folderText = ""
    @State private var exported: ArchivosExportItem?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                headerCard
                entriesSection
            }
            .padding(.horizontal, 18).padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
            .alert(prompt?.title ?? "Archivo", isPresented: promptBinding) { promptActions } message: { Text(prompt?.message ?? "") }
        }
        .navigationTitle("Archivos").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { reload() }
        .alert("Error", isPresented: errorBinding) { Button("Cerrar", role: .cancel) { errorText = nil } } message: { Text(errorText ?? "No se pudo completar la operación.") }
        .sheet(item: $exported) { item in ArchivosShareSheet(items: [item.url]) }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: container.isGame ? "gamecontroller.fill" : "folder.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(container.isGame ? Tokens.accentHi : Tokens.warning).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(container.displayName).font(Typography.cardTitle).foregroundStyle(Tokens.textPrimary).lineLimit(1)
                    Text(container.bundleID).font(Typography.mono).foregroundStyle(Tokens.textTertiary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 6)
                StatusPill(text: "\(entries.count) ítems", kind: .muted)
            }
            HStack(spacing: 8) {
                Text(path.isEmpty ? "/ (raíz del contenedor)" : "/" + path).font(.system(size: 10, design: .monospaced)).foregroundStyle(Tokens.textSecondary).lineLimit(1).truncationMode(.head)
                Spacer(minLength: 4)
                if !path.isEmpty {
                    Button { goUp() } label: {
                        Label("Subir", systemImage: "chevron.left").font(Typography.captionStrong).foregroundStyle(Tokens.accentHi)
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(Tokens.accentSoft, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button { folderText = ""; prompt = .newFolder } label: {
                        Image(systemName: "folder.badge.plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.textPrimary).frame(width: 38, height: 34)
                            .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Tokens.stroke, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Nueva carpeta")
                }
            }
        }
        .padding(13)
        .glassCardBackground(cornerRadius: 14)
    }

    @ViewBuilder
    private var entriesSection: some View {
        if isLoading {
            HStack(spacing: 10) {
                ProgressView().tint(Tokens.accentHi)
                Text("Leyendo la carpeta…").font(Typography.caption).foregroundStyle(Tokens.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(14)
            .glassCardBackground(cornerRadius: 14)
        } else if entries.isEmpty {
            EmptyState(systemImage: "folder", title: "Carpeta vacía", message: path.isEmpty ? "El contenedor no expone archivos legibles." : "No hay nada dentro de /\(path).")
                .glassCardBackground()
        } else {
            LazyVStack(spacing: 6) {
                ForEach(entries) { entry in
                    entryRow(entry)
                }
            }
        }
    }

    @ViewBuilder
    private func entryRow(_ entry: FsEntry) -> some View {
        if entry.isDirectory {
            Button { open(entry) } label: { entryLabel(entry) }
                .buttonStyle(.plain)
                .contextMenu { entryMenu(entry) }
        } else {
            NavigationLink {
                InspectorArchivoView(container: container, entry: entry)
            } label: { entryLabel(entry) }
            .buttonStyle(.plain)
            .contextMenu { entryMenu(entry) }
        }
    }

    private func entryLabel(_ entry: FsEntry) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon(for: entry)).font(.system(size: 15, weight: .medium)).foregroundStyle(entry.isDirectory ? Tokens.warning : Tokens.textSecondary).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(Typography.rowTitle).foregroundStyle(Tokens.textPrimary).lineLimit(1).truncationMode(.middle)
                HStack(spacing: 6) {
                    Text(entry.isDirectory ? "Carpeta" : Formatting.bytes(entry.size))
                    if let date = entry.modified {
                        Text("·")
                        Text(Formatting.shortDate(date))
                    }
                    Text("·")
                    Text(entry.permissions).font(.system(size: 10, design: .monospaced))
                }
                .font(Typography.caption).foregroundStyle(Tokens.textTertiary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if !entry.isDirectory {
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .glassCardBackground(cornerRadius: 12)
    }

    private func icon(for entry: FsEntry) -> String {
        if entry.isDirectory { return "folder.fill" }
        let ext = (entry.name as NSString).pathExtension.lowercased()
        return FileKind.from(extension: ext).systemImage
    }

    @ViewBuilder
    private func entryMenu(_ entry: FsEntry) -> some View {
        Button { exportEntry(entry) } label: { Label("Compartir", systemImage: "square.and.arrow.up") }
        Button { renameText = entry.name; prompt = .rename(entry) } label: { Label("Renombrar", systemImage: "pencil") }
        Button { octalText = entry.permissions == "—" ? "0644" : entry.permissions; prompt = .permissions(entry) } label: { Label("Permisos", systemImage: "lock.shield") }
        Button { copyPath(entry) } label: { Label("Copiar ruta", systemImage: "doc.on.doc") }
        Divider()
        Button(role: .destructive) { prompt = .delete(entry) } label: { Label("Borrar", systemImage: "trash") }
    }

    private var promptBinding: Binding<Bool> {
        Binding(get: { prompt != nil }, set: { if !$0 { prompt = nil } })
    }
    private var errorBinding: Binding<Bool> {
        Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })
    }

    @ViewBuilder
    private var promptActions: some View {
        switch prompt {
        case .some(.rename(let entry)):
            TextField("Nuevo nombre", text: $renameText)
            Button("Cancelar", role: .cancel) { prompt = nil }
            Button("Renombrar") { rename(entry) }
        case .some(.permissions(let entry)):
            TextField("Modo octal (p. ej. 0644)", text: $octalText)
            Button("Cancelar", role: .cancel) { prompt = nil }
            Button("Aplicar") { applyPermissions(entry) }
        case .some(.delete(let entry)):
            Button("Cancelar", role: .cancel) { prompt = nil }
            Button("Borrar", role: .destructive) { delete(entry) }
        case .some(.newFolder):
            TextField("Nombre de la carpeta", text: $folderText)
            Button("Cancelar", role: .cancel) { prompt = nil }
            Button("Crear") { createFolder() }
        case .none:
            EmptyView()
        }
    }

    private func reload() {
        guard !isLoading else { return }
        isLoading = true
        Task {
            do {
                entries = try engine.listDirectory(container: container, relativePath: path)
                isLoading = false
            } catch {
                entries = []
                isLoading = false
                presentFailure(error)
            }
        }
    }

    private func open(_ entry: FsEntry) {
        path = path.isEmpty ? entry.name : path + "/" + entry.name; reload()
    }
    private func goUp() {
        guard !path.isEmpty else { return }
        var components = path.components(separatedBy: "/")
        components.removeLast()
        path = components.joined(separator: "/"); reload()
    }

    private func run(_ action: () throws -> Void, message: String, kind: LogKind = .success) {
        do {
            try action()
            state.showToast(message, style: kind == .success ? .success : .info)
            state.appendLog(message, kind: kind)
            reload()
        } catch { presentFailure(error) }
    }

    private func exportEntry(_ entry: FsEntry) {
        do {
            exported = ArchivosExportItem(url: try engine.exportCopy(entry))
            state.appendLog("Copia exportada · \(entry.name)", kind: .info)
        } catch { presentFailure(error) }
    }

    private func rename(_ entry: FsEntry) {
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        run({ try engine.rename(entry, to: name) }, message: "Renombrado · \(name)")
    }

    private func applyPermissions(_ entry: FsEntry) {
        let octal = octalText.trimmingCharacters(in: .whitespacesAndNewlines)
        run({ try engine.changePermissions(entry, octal: octal) }, message: "Permisos \(octal) aplicados")
    }

    private func delete(_ entry: FsEntry) {
        run({ try engine.delete(entry) }, message: "Borrado · \(entry.name)", kind: .warning)
    }

    private func createFolder() {
        let name = folderText.trimmingCharacters(in: .whitespacesAndNewlines)
        run({ try engine.createFolder(in: container, relativePath: path, name: name) }, message: "Carpeta creada · \(name)")
    }

    private func copyPath(_ entry: FsEntry) {
        UIPasteboard.general.string = entry.path
        state.showToast("Ruta copiada", style: .success)
        state.appendLog("Ruta copiada · \(entry.name)", kind: .info)
    }

    private func presentFailure(_ error: Error) {
        engine.noteError(error)
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            errorText = message
        }
    }
}

// MARK: - Tipos de apoyo

/// Prompt del navegador de archivos (renombrar, permisos, borrar o crear).
private enum FolderPrompt {
    case rename(FsEntry)
    case permissions(FsEntry)
    case delete(FsEntry)
    case newFolder
    var title: String {
        switch self {
        case .rename(let entry): return "Renombrar «\(entry.name)»"
        case .permissions(let entry): return "Permisos de «\(entry.name)»"
        case .delete(let entry): return "¿Borrar «\(entry.name)»?"
        case .newFolder: return "Nueva carpeta"
        }
    }
    var message: String {
        switch self {
        case .rename: return "Escribe el nuevo nombre. Debe ser simple, sin barras."
        case .permissions(let entry): return "Permisos actuales: \(entry.permissions) (octal). Introduce el modo nuevo, por ejemplo 0644."
        case .delete: return "Se borrará de forma permanente dentro del contenedor. No se puede deshacer."
        case .newFolder: return "Se creará dentro de la carpeta actual."
        }
    }
}

/// Archivo copiado al directorio temporal para compartirlo con el sistema.
struct ArchivosExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

/// Hoja de compartir nativa (`UIActivityViewController`).
struct ArchivosShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
