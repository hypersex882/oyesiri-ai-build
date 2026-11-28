import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Transferencia Wi-Fi: sirve la carpeta compartida por HTTP para descargar
/// archivos desde el navegador del ordenador y subirlos con `curl`.
///
/// El servidor NO se detiene al salir de esta vista: sigue activo hasta pulsar
/// «Detener» o cerrar la app.
struct WiFiView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var showImporter = false
    @State private var files: [SharedFile] = []
    @State private var actionError: String?
    @State private var lastUploadCount = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                if let actionError {
                    WarningBanner(text: actionError)
                }
                statusCard
                SectionLabel(text: "INSTRUCCIONES")
                instructionsCard
                SectionLabel(text: "ARCHIVOS COMPARTIDOS")
                filesCard
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Wi-Fi")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reloadFiles()
        }
        .task {
            while !Task.isCancelled {
                engine.refreshShareCounters()
                if engine.share.uploads != lastUploadCount {
                    lastUploadCount = engine.share.uploads
                    reloadFiles()
                }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data]) { result in
            importFile(result)
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "WI-FI",
            title: engine.share.running ? "Servidor activo" : "Transferencia",
            subtitle: engine.share.running
                ? "Puerto \(engine.share.port) · mismo Wi-Fi que el ordenador."
                : "Comparte archivos con el navegador de tu ordenador."
        )
    }

    // MARK: - Estado del servidor

    private var statusCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    Text(engine.share.running ? "SERVIDOR WI-FI" : "SERVIDOR DETENIDO")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(engine.share.running ? Tokens.success : Tokens.textSecondary)
                    Spacer(minLength: 6)
                    StatusPill(
                        text: engine.share.running ? "Activo" : "Apagado",
                        kind: engine.share.running ? .ok : .off
                    )
                }

                if engine.share.running {
                    runningContent
                } else {
                    stoppedContent
                }

                if !engine.shareStatusText.isEmpty {
                    Text(engine.shareStatusText)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var runningContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("PIN DE ACCESO")
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)
                Text(engine.share.pin)
                    .font(.system(size: 44, weight: .heavy, design: .monospaced))
                    .kerning(7)
                    .foregroundStyle(Tokens.textPrimary)
                    .textSelection(.enabled)
                    .accessibilityLabel("PIN \(engine.share.pin)")
                Text("Usuario · jarvis")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
            }

            Divider().overlay(Tokens.separator)

            statusRow(title: "URL", value: engine.share.url)
            statusRow(title: "PUERTO", value: "\(engine.share.port)")

            HStack(spacing: 10) {
                MetricTile(
                    systemImage: "arrow.down.circle",
                    title: "Descargas",
                    value: "\(engine.share.downloads)",
                    hint: "archivos servidos"
                )
                MetricTile(
                    systemImage: "arrow.up.circle",
                    title: "Subidas",
                    value: "\(engine.share.uploads)",
                    hint: "archivos recibidos"
                )
            }

            HStack(spacing: 9) {
                SecondaryButton("Copiar URL", systemImage: "link") {
                    copy(engine.share.url, toast: "URL copiada")
                }
                SecondaryButton("Copiar PIN", systemImage: "number") {
                    copy(engine.share.pin, toast: "PIN copiado")
                }
            }

            dangerButton("Detener", systemImage: "stop.fill") {
                stopServer()
            }
        }
    }

    private var stoppedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Inicia el servidor y abre la dirección que aparezca en el navegador del ordenador. Los archivos viajan solo por tu red local: nada sale de la Wi-Fi.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton("Iniciar servidor", systemImage: "wifi") {
                startServer()
            }
        }
    }

    // MARK: - Instrucciones

    private var instructionsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 11) {
                instruction(1, "Conecta el iPhone y el ordenador a la misma red Wi-Fi.")
                instruction(2, "Abre \(engine.share.running ? engine.share.url : "la URL del servidor") en el navegador del ordenador.")
                instruction(3, "Introduce el usuario jarvis y el PIN de la tarjeta superior.")
                instruction(4, "Descarga los archivos que quieras desde la página del servidor.")

                Divider().overlay(Tokens.separator)

                Text("PARA ENVIAR UN ARCHIVO")
                    .font(.system(size: 9, weight: .heavy))
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)

                Text(curlExample)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Tokens.accentHi)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Tokens.input, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .textSelection(.enabled)

                Text("Sustituye «archivo» por el nombre real. Si el servidor pide credenciales, añade -u jarvis:PIN al comando.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var curlExample: String {
        let base = engine.share.running ? engine.share.url : "http://IP:PUERTO"
        return "curl -T archivo \(base)/archivo"
    }

    private func instruction(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .foregroundStyle(Tokens.accentHi)
                .frame(width: 20, height: 20)
                .background(Tokens.accentSoft, in: Circle())
            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: - Archivos compartidos

    private var filesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            GlassCard(padding: 4) {
                if files.isEmpty {
                    EmptyState(
                        systemImage: "folder",
                        title: "Sin archivos compartidos",
                        message: "Añade un archivo para descargarlo desde el ordenador."
                    )
                } else {
                    VStack(spacing: 0) {
                        ForEach(files) { file in
                            fileRow(file)
                            if file.id != files.last?.id {
                                divider
                            }
                        }
                    }
                }
            }

            SecondaryButton("Añadir archivo", systemImage: "plus") {
                showImporter = true
            }
        }
    }

    private func fileRow(_ file: SharedFile) -> some View {
        HStack(spacing: 11) {
            Image(systemName: "doc.fill")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Tokens.warning)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(Formatting.bytes(file.bytes))
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
            .padding(.leading, 45)
    }

    // MARK: - Pie

    private var footer: some View {
        VStack(spacing: 4) {
            Text("El servidor se detiene al cerrar la app o pulsar «Detener».")
            Text("No lo uses en redes públicas: la URL y el PIN son visibles para cualquiera de la red.")
        }
        .font(Typography.caption)
        .foregroundStyle(Tokens.textTertiary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    // MARK: - Acciones

    private func startServer() {
        if let error = engine.startShare() {
            actionError = error
            state.showToast("No se pudo iniciar el servidor", style: .error)
            return
        }
        actionError = nil
        state.showToast("Servidor Wi-Fi activo", style: .success)
        reloadFiles()
    }

    private func stopServer() {
        engine.stopShare()
        actionError = nil
        state.showToast("Servidor detenido", style: .info)
    }

    private func copy(_ value: String, toast: String) {
        UIPasteboard.general.string = value
        state.showToast(toast, style: .success)
    }

    // MARK: - Archivos

    private func reloadFiles() {
        let manager = FileManager.default
        let urls = (try? manager.contentsOfDirectory(
            at: engine.shareDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        files = urls.compactMap { url -> SharedFile? in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            if values?.isDirectory == true { return nil }
            return SharedFile(
                url: url,
                name: url.lastPathComponent,
                bytes: Int64(values?.fileSize ?? 0)
            )
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func importFile(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let manager = FileManager.default
                let destination = engine.shareDirectory.appendingPathComponent(url.lastPathComponent)
                try? manager.removeItem(at: destination)
                try manager.copyItem(at: url, to: destination)
                actionError = nil
                reloadFiles()
                state.showToast("Archivo añadido", style: .success)
            } catch {
                actionError = "No se pudo copiar el archivo: \(error.localizedDescription)"
                state.showToast("Error al copiar el archivo", style: .error)
            }
        case .failure(let error):
            actionError = "Selector de archivos: \(error.localizedDescription)"
        }
    }

    // MARK: - Piezas de interfaz

    private func statusRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(Tokens.textPrimary)
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .truncationMode(.middle)
                .minimumScaleFactor(0.7)
        }
    }

    private func dangerButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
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
    }

    /// Entrada del directorio compartido.
    private struct SharedFile: Identifiable {
        let url: URL
        let name: String
        let bytes: Int64

        var id: String { url.path }
    }
}
