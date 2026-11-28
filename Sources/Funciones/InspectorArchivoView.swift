import Foundation
import SwiftUI
import UIKit

// MARK: - Inspector de archivo

/// Inspector de un archivo concreto de un contenedor: cabecera con metadatos,
/// vista previa (texto, hexadecimal o detalle) y acciones reales.
struct InspectorArchivoView: View {
    let container: ContainerItem
    let entry: FsEntry

    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var preview: FilePreview?
    @State private var mode: VistaMode = .text
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var exported: ArchivosExportItem?

    private enum VistaMode: String, CaseIterable, Identifiable {
        case text = "Texto"
        case hex = "Hex"
        case detail = "Detalle"

        var id: String { rawValue }
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                headerCard
                content
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Archivos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { load() }
        .alert("Error", isPresented: errorBinding) {
            Button("Cerrar", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "No se pudo completar la operación.")
        }
        .sheet(item: $exported) { item in
            ArchivosShareSheet(items: [item.url])
        }
    }

    // MARK: - Contenido

    @ViewBuilder
    private var content: some View {
        if isLoading && preview == nil {
            loadingCard
        } else if let preview {
            if preview.kind == .tooLarge {
                WarningBanner(text: "Vista parcial: \(preview.detail)")
            }
            modePicker
            previewCard(preview)
            actions(preview)
        } else {
            EmptyState(
                systemImage: "doc.questionmark",
                title: "Sin vista previa",
                message: "No se pudo leer este archivo del contenedor.",
                actionTitle: "Recargar",
                action: { load() }
            )
            .glassCardBackground()
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 11) {
            ProgressView()
                .tint(Tokens.accentHi)
            Text("Leyendo el archivo…")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(15)
        .glassCardBackground(cornerRadius: 14)
    }

    private var modePicker: some View {
        Picker("Representación", selection: $mode) {
            ForEach(VistaMode.allCases) { item in
                Text(item.rawValue).tag(item)
            }
        }
        .pickerStyle(.segmented)
        .tint(Tokens.accent)
    }

    // MARK: - Cabecera

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: entry.isDirectory ? "folder.fill" : "doc.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name)
                        .font(Typography.cardTitle)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    Text(container.displayName)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                statusPill
            }
            Divider().overlay(Tokens.separator)
            infoRow("RUTA", entry.path, mono: true)
            infoRow("TAMAÑO", Formatting.bytes(entry.size))
            infoRow("FECHA", entry.modified.map { Formatting.timestamp($0) } ?? "—")
            infoRow("PERMISOS", entry.permissions, mono: true)
            infoRow("LEÍDO", preview.map { Formatting.dataSize($0.data) } ?? "—")
        }
        .padding(14)
        .glassCardBackground()
    }

    private var statusPill: StatusPill {
        guard let preview else {
            return StatusPill(text: isLoading ? "Leyendo" : "Sin datos", kind: .muted)
        }
        return StatusPill(text: shortKind(preview.kind), kind: pillKind(for: preview.kind))
    }

    private func infoRow(_ title: String, _ value: String, mono: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.1)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(mono ? .system(size: 11, design: .monospaced) : Typography.captionStrong)
                .foregroundStyle(Tokens.textPrimary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }

    // MARK: - Vista previa

    private func previewCard(_ preview: FilePreview) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            previewBody(preview)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCardBackground(cornerRadius: 14)
    }

    @ViewBuilder
    private func previewBody(_ preview: FilePreview) -> some View {
        switch mode {
        case .text:
            if preview.kind == .image, let image = UIImage(data: preview.data) {
                imagePreview(image)
            } else if preview.kind == .binary {
                noteText("Archivo binario. Cambia a «Hex» para ver el volcado o a «Detalle» para los metadatos.")
            } else if preview.kind == .empty {
                noteText("El archivo está vacío.")
            } else if preview.text.isEmpty {
                noteText("Sin contenido de texto que mostrar.")
            } else {
                monospacedText(preview.text)
            }
        case .hex:
            if preview.data.isEmpty {
                noteText("No hay bytes que volcar.")
            } else {
                monospacedText(FuncionesEngine.hexDump(preview.data, limit: 8192))
            }
        case .detail:
            detailList(preview)
        }
    }

    private func imagePreview(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text("\(Int(image.size.width)) × \(Int(image.size.height)) px")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
        }
    }

    private func monospacedText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(Tokens.textPrimary)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func noteText(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tokens.textTertiary)
            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    private func detailList(_ preview: FilePreview) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            infoRow("TIPO", preview.kind.rawValue)
            infoRow("DETALLE", preview.detail)
            infoRow("BYTES LEÍDOS", Formatting.dataSize(preview.data))
            infoRow("CARACTERES", "\(preview.text.count)")
            infoRow("CONTENEDOR", container.bundleID, mono: true)
            infoRow("RUTA", entry.path, mono: true)
            infoRow("TAMAÑO", Formatting.bytes(entry.size))
            infoRow("PERMISOS", entry.permissions, mono: true)
            if let date = entry.modified {
                infoRow("FECHA", Formatting.timestamp(date))
            }
        }
    }

    // MARK: - Acciones

    private func actions(_ preview: FilePreview) -> some View {
        VStack(spacing: 10) {
            PrimaryButton("Compartir", systemImage: "square.and.arrow.up") {
                share()
            }
            if !preview.text.isEmpty {
                SecondaryButton("Copiar texto", systemImage: "doc.on.doc") {
                    copyText(preview)
                }
            }
            SecondaryButton("Recargar", systemImage: "arrow.clockwise") {
                load()
            }
        }
        .padding(.top, 2)
    }

    private func load() {
        isLoading = true
        Task {
            do {
                let result = try engine.readPreview(entry)
                preview = result
                isLoading = false
                if result.kind == .binary {
                    mode = .hex
                }
            } catch {
                preview = nil
                isLoading = false
                presentFailure(error)
            }
        }
    }

    private func share() {
        do {
            let url = try engine.exportCopy(entry)
            exported = ArchivosExportItem(url: url)
            state.appendLog("Archivo exportado · \(entry.name)", kind: .info)
        } catch {
            presentFailure(error)
        }
    }

    private func copyText(_ preview: FilePreview) {
        UIPasteboard.general.string = preview.text
        state.showToast("Texto copiado", style: .success)
        state.appendLog("Texto copiado · \(entry.name)", kind: .info)
    }

    // MARK: - Apoyo

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorText != nil },
            set: { presented in
                if !presented { errorText = nil }
            }
        )
    }

    private func presentFailure(_ error: Error) {
        engine.noteError(error)
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            errorText = message
        }
    }

    private func shortKind(_ kind: FilePreview.Kind) -> String {
        switch kind {
        case .text: return "Texto"
        case .plist: return "Plist"
        case .image: return "Imagen"
        case .binary: return "Binario"
        case .empty: return "Vacío"
        case .tooLarge: return "Grande"
        }
    }

    private func pillKind(for kind: FilePreview.Kind) -> PillKind {
        switch kind {
        case .text, .plist, .image: return .ok
        case .binary: return .accent
        case .empty: return .off
        case .tooLarge: return .warn
        }
    }
}
