import SwiftUI

/// Centro de copias: crea, restaura y elimina copias reales de los
/// contenedores (`Documents`, `Library/Preferences` y
/// `Library/Application Support`) con manifest guardado por el motor.
struct BackupCenterView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var mostrarNuevaCopia = false
    @State private var confirmacion: Confirmacion?
    @State private var errorRestaurar: String?

    private var totalGuardado: Int64 {
        engine.backups.reduce(Int64(0)) { $0 + $1.bytes }
    }

    private var totalArchivos: Int {
        engine.backups.reduce(0) { $0 + $1.fileCount }
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(
                    eyebrow: "ARCHIVOS Y DATOS",
                    title: "Copias",
                    subtitle: "Guarda y restaura Documents, preferencias y soporte de tus apps."
                )
                tarjetaCopias
                botonNuevaCopia
                if let errorRestaurar {
                    WarningBanner(text: "No se pudo restaurar: \(errorRestaurar)")
                }
                SectionLabel(text: "HISTORIAL")
                historial
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Copias")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            engine.reloadBackups()
        }
        .sheet(isPresented: $mostrarNuevaCopia) {
            NuevaCopiaSheet()
                .environmentObject(state)
        }
        .alert(
            confirmacion?.titulo ?? "Confirmar",
            isPresented: Binding(
                get: { confirmacion != nil },
                set: { if !$0 { confirmacion = nil } }
            ),
            presenting: confirmacion
        ) { solicitud in
            Button("Cancelar", role: .cancel) {
                confirmacion = nil
            }
            Button(solicitud.accion, role: solicitud.destructiva ? .destructive : nil) {
                confirmacion = nil
                ejecutar(solicitud)
            }
        } message: { solicitud in
            Text(solicitud.mensaje)
        }
    }

    // MARK: - Tarjeta de resumen

    private var tarjetaCopias: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("COPIAS")
                            .font(Typography.micro)
                            .kerning(1.3)
                            .foregroundStyle(Tokens.textTertiary)
                        Text("\(engine.backups.count)")
                            .font(Typography.numberLarge)
                            .foregroundStyle(Tokens.textPrimary)
                        Text(engine.backups.count == 1 ? "copia guardada" : "copias guardadas")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    Spacer(minLength: 8)
                    StatusPill(
                        text: engine.isWorkingBackup ? "TRABAJANDO" : "LISTO",
                        kind: engine.isWorkingBackup ? .warn : .ok
                    )
                }

                if engine.isWorkingBackup {
                    ProgressBar(value: engine.backupProgress)
                    Text(engine.backupStatus.isEmpty ? "Copia en curso…" : engine.backupStatus)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Divider().overlay(Tokens.separator)
                    HStack(spacing: 12) {
                        dato("TOTAL", Formatting.bytes(totalGuardado))
                        dato("ARCHIVOS", "\(totalArchivos)")
                    }
                    if !engine.backupStatus.isEmpty {
                        Text(engine.backupStatus)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func dato(_ titulo: String, _ valor: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Text(valor)
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Acción principal

    private var botonNuevaCopia: some View {
        PrimaryButton("Nueva copia", systemImage: "plus") {
            mostrarNuevaCopia = true
        }
        .disabled(engine.isWorkingBackup)
        .opacity(engine.isWorkingBackup ? 0.5 : 1)
    }

    // MARK: - Historial

    @ViewBuilder
    private var historial: some View {
        if engine.backups.isEmpty {
            EmptyState(
                systemImage: "externaldrive",
                title: "Sin copias todavía",
                message: "Crea una copia para guardar Documents, preferencias y Application Support de tus apps.",
                actionTitle: "Nueva copia",
                action: { mostrarNuevaCopia = true }
            )
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(engine.backups) { backup in
                    filaCopia(backup)
                }
            }
        }
    }

    private func filaCopia(_ backup: BackupItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(backup.name)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(Formatting.bytes(backup.bytes))
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textSecondary)
                Menu {
                    accionesMenu(backup)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .disabled(engine.isWorkingBackup)
                .accessibilityLabel("Acciones de la copia")
            }

            HStack(spacing: 10) {
                Label(Formatting.timestamp(backup.date), systemImage: "clock")
                Label("\(backup.fileCount) archivos", systemImage: "doc.on.doc")
            }
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)

            Text(backup.containers.joined(separator: " · "))
                .font(Typography.mono)
                .foregroundStyle(Tokens.textTertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCardBackground(cornerRadius: 14)
        .contextMenu {
            accionesMenu(backup)
        }
    }

    @ViewBuilder
    private func accionesMenu(_ backup: BackupItem) -> some View {
        Button {
            confirmacion = .restaurar(backup)
        } label: {
            Label("Restaurar", systemImage: "arrow.counterclockwise")
        }
        Button(role: .destructive) {
            confirmacion = .eliminar(backup)
        } label: {
            Label("Eliminar", systemImage: "trash")
        }
    }

    // MARK: - Confirmaciones y operaciones

    private func ejecutar(_ confirmacion: Confirmacion) {
        switch confirmacion {
        case .restaurar(let backup):
            restaurar(backup)
        case .eliminar(let backup):
            eliminar(backup)
        }
    }

    private func restaurar(_ backup: BackupItem) {
        errorRestaurar = nil
        state.appendLog("Restaurando copia «\(backup.name)»…", kind: .info)
        Task {
            let error = await engine.restoreBackup(backup)
            if let error {
                errorRestaurar = error
                state.showToast("Error al restaurar", style: .error)
                state.appendLog("Restaurar: \(error)", kind: .warning)
            } else {
                state.showToast("Copia restaurada", style: .success)
                state.appendLog("Copia restaurada · \(backup.name)", kind: .success)
            }
        }
    }

    private func eliminar(_ backup: BackupItem) {
        engine.deleteBackup(backup)
        state.showToast("Copia eliminada", style: .info)
        state.appendLog("Copia eliminada · \(backup.name)", kind: .info)
    }

    // MARK: - Confirmaciones

    private enum Confirmacion: Identifiable {
        case restaurar(BackupItem)
        case eliminar(BackupItem)

        var id: String {
            switch self {
            case .restaurar(let backup): return "restaurar-" + backup.id
            case .eliminar(let backup): return "eliminar-" + backup.id
            }
        }

        var titulo: String {
            switch self {
            case .restaurar: return "¿Restaurar esta copia?"
            case .eliminar: return "¿Eliminar esta copia?"
            }
        }

        var accion: String {
            switch self {
            case .restaurar: return "Restaurar"
            case .eliminar: return "Eliminar"
            }
        }

        var destructiva: Bool {
            switch self {
            case .restaurar: return false
            case .eliminar: return true
            }
        }

        var mensaje: String {
            switch self {
            case .restaurar(let backup):
                return "Se escribirá la copia «\(backup.name)» " +
                    "(\(Formatting.timestamp(backup.date)) · \(Formatting.bytes(backup.bytes))) " +
                    "sobre las apps originales. Antes de escribir, JARVIS guarda una copia automática " +
                    "del estado actual. No cierres la app durante el proceso."
            case .eliminar(let backup):
                return "Se borrará la copia «\(backup.name)» " +
                    "(\(Formatting.bytes(backup.bytes))) de este dispositivo. " +
                    "Esta acción no se puede deshacer."
            }
        }
    }
}

/// Hoja de creación de una copia: nombre libre y selección de apps.
struct NuevaCopiaSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var nombre = ""
    @State private var seleccion: Set<String> = []
    @State private var errorTexto: String?
    @State private var creando = false

    private var puedeCrear: Bool {
        !creando && !engine.isWorkingBackup && !seleccion.isEmpty
    }

    var body: some View {
        SheetShell(title: "Nueva copia", onClose: { dismiss() }) {
            GlassCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("NOMBRE DE LA COPIA")
                        .font(.system(size: 9, weight: .heavy))
                        .kerning(1.2)
                        .foregroundStyle(Tokens.textTertiary)
                    TextField("Copia \(Formatting.timestamp(Date()))", text: $nombre)
                        .font(Typography.body)
                        .foregroundStyle(Tokens.textPrimary)
                        .textInputAutocapitalization(.sentences)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(
                            Tokens.input,
                            in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                        )
                }
            }

            HStack(spacing: 8) {
                SectionLabel(text: "APPS A COPIAR")
                Text("\(seleccion.count)/\(engine.containers.count)")
                    .font(Typography.micro)
                    .foregroundStyle(Tokens.textTertiary)
            }

            if engine.containers.isEmpty {
                EmptyState(
                    systemImage: "iphone.slash",
                    title: "Sin apps detectadas",
                    message: "El motor no encontró contenedores. Revisa la firma con App Group y vuelve a buscar.",
                    actionTitle: engine.isLoadingContainers ? "Buscando…" : "Buscar apps",
                    action: {
                        guard !engine.isLoadingContainers else { return }
                        Task { await engine.reloadContainers() }
                    }
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(engine.containers) { container in
                        ToggleRow(
                            title: container.displayName,
                            subtitle: container.isGame
                                ? "Juego · \(container.bundleID)"
                                : container.bundleID,
                            isOn: enlaceSeleccion(container.bundleID)
                        )
                        if container.id != engine.containers.last?.id {
                            Divider().overlay(Tokens.separator)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .glassCardBackground(cornerRadius: 14)
            }

            if !engine.containers.isEmpty && seleccion.isEmpty {
                Text("Selecciona al menos una app para crear la copia.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
            }

            WarningBanner(
                text: "Límites: 350 MB por copia y se omiten los archivos de más de 100 MB. " +
                    "Se copian Documents, Library/Preferences y Application Support; no se tocan archivos del juego."
            )

            if engine.isWorkingBackup {
                ProgressBar(value: engine.backupProgress)
                Text(engine.backupStatus.isEmpty ? "Creando la copia…" : engine.backupStatus)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let errorTexto {
                Text(errorTexto)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }

            PrimaryButton(creando ? "Creando…" : "Crear copia", systemImage: "externaldrive.fill") {
                crear()
            }
            .disabled(!puedeCrear)
            .opacity(puedeCrear ? 1 : 0.5)
        }
    }

    private func enlaceSeleccion(_ bundleID: String) -> Binding<Bool> {
        Binding(
            get: { seleccion.contains(bundleID) },
            set: { activo in
                if activo {
                    seleccion.insert(bundleID)
                } else {
                    seleccion.remove(bundleID)
                }
            }
        )
    }

    private func crear() {
        guard puedeCrear else { return }
        creando = true
        errorTexto = nil
        Task {
            let error = await engine.createBackup(name: nombre, containerIDs: Array(seleccion))
            creando = false
            if let error {
                errorTexto = error
                state.appendLog("Copia: \(error)", kind: .warning)
            } else {
                state.showToast("Copia creada", style: .success)
                state.appendLog("Copia creada · \(engine.backups.count) en el historial", kind: .success)
                dismiss()
            }
        }
    }
}
