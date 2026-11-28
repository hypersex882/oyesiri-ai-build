import SwiftUI
import UniformTypeIdentifiers

// MARK: - Reemplazo manual de archivos (pantalla)
//
// Flujo real sobre el motor de JARVIS:
//   1. elegir una app del catálogo de `FuncionesEngine.containers`
//   2. navegar las carpetas de su contenedor y elegir el archivo destino
//   3. elegir el sustituto con el selector de documentos (máx. 64 MB)
//   4. decidir si se guarda copia del original y confirmar el reemplazo
//
// La escritura la hace `FileReplaceService` con copia verificada y comprobación
// SHA-256; el registro persistente permite restaurar la copia más adelante.

/// Pantalla «Reemplazo de archivos», empujada desde `FuncionesHubView`.
struct FileReplaceView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    // Paso 1: app destino.
    @State private var showAppPicker = false
    @State private var selectedContainer: ContainerItem?

    // Paso 2: navegador de carpetas del contenedor.
    @State private var relativePath = ""
    @State private var entries: [FsEntry] = []
    @State private var selectedTarget: FsEntry?
    @State private var isLoadingEntries = false
    @State private var browserError: String?
    /// Ruta absoluta que hay que seleccionar en cuanto termine de cargarse la
    /// carpeta (se usa tras un preset o tras reemplazar para refrescar la fila).
    @State private var pendingSelectionPath: String?

    // Paso 3: archivo sustituto.
    @State private var showImporter = false
    @State private var replacementData: Data?
    @State private var replacementName = ""
    @State private var replacementSHA = ""
    @State private var isImporting = false

    // Paso 4: opciones y acción.
    @State private var backupRequested = true
    @State private var presetName = ""
    @State private var isBusy = false
    @State private var actionError: String?
    @State private var successMessage: String?
    @State private var exportedURL: URL?
    @State private var pendingAction: ReplaceAction?
    @State private var showConfirmation = false

    // Registro y presets persistidos.
    @State private var records: [FileReplaceRecord] = []
    @State private var presets: [FileReplacePreset] = []

    private var supported: Bool { SupportPolicy.isSupported }

    /// Ruta relativa del archivo destino dentro del contenedor (la que usa el
    /// servicio y la que se muestra en la confirmación).
    private var targetRelativePath: String {
        guard let container = selectedContainer,
              let target = selectedTarget,
              let relative = FileReplaceService.relativePath(of: target.path, in: container.path) else {
            return ""
        }
        return relative
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                if !supported {
                    unsupportedCard
                } else if engine.containers.isEmpty && !engine.isLoadingContainers {
                    emptyContainersCard
                } else {
                    if let actionError {
                        WarningBanner(text: actionError)
                    }
                    if let successMessage {
                        successCard(successMessage)
                    }
                    SectionLabel(text: "PASO 1 · APP")
                    appSection
                    SectionLabel(text: "PASO 2 · ARCHIVO DESTINO")
                    targetSection
                    SectionLabel(text: "PASO 3 · SUSTITUTO")
                    replacementSection
                    SectionLabel(text: "PASO 4 · OPCIONES Y ACCIÓN")
                    actionSection
                    SectionLabel(text: "REGISTROS")
                    recordsSection
                    SectionLabel(text: "PRESETS")
                    presetsSection
                }
                footer
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Reemplazo de archivos")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            engine.refreshAll()
            reloadLists()
            if engine.containers.isEmpty, !engine.isLoadingContainers {
                await engine.reloadContainers()
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item, .data]) { result in
            handleImporterResult(result)
        }
        .sheet(isPresented: $showAppPicker) {
            FileReplaceAppPickerSheet(onPick: { container in
                selectContainer(container)
            })
        }
        .alert(confirmationTitle, isPresented: $showConfirmation) {
            confirmationButtons
        } message: {
            Text(confirmationMessage)
        }
    }

    // MARK: - Cabecera

    private var header: some View {
        ScreenHeader(
            eyebrow: "FUNCIONES",
            title: "Reemplazo de archivos",
            subtitle: "Elige una app, navega su contenedor y sustituye un archivo con copia verificada del original."
        ) {
            Button {
                engine.refreshAll()
                reloadLists()
                if selectedContainer != nil {
                    loadDirectory()
                }
                state.showToast("Estado actualizado")
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 46, height: 46)
                    .background(Tokens.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualizar estado")
        }
    }

    // MARK: - Estados globales

    private var unsupportedCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            WarningBanner(
                text: SupportPolicy.rejectionReason
                    ?? "Este iOS no permite acceder a los contenedores de las apps."
            )
            EmptyState(
                systemImage: "nosign",
                title: "Sin acceso a contenedores",
                message: "El reemplazo de archivos necesita el motor de acceso (kernel, motor A o motor B). En este dispositivo no está disponible, así que no se ofrecen acciones de escritura."
            )
        }
    }

    private var emptyContainersCard: some View {
        EmptyState(
            systemImage: "folder.badge.questionmark",
            title: "Sin contenedores detectados",
            message: "No se ha resuelto ningún contenedor de app. Abre la app destino una vez, revisa la firma con App Group y vuelve a buscar.",
            actionTitle: "Buscar apps",
            action: {
                Task { await engine.reloadContainers() }
            }
        )
    }

    private func successCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tokens.success)
            VStack(alignment: .leading, spacing: 3) {
                Text("Operación completada")
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textPrimary)
                Text(message)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.success.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Tokens.success.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: - Paso 1: app

    private var appSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                if let container = selectedContainer {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: container.isGame ? "gamecontroller.fill" : "iphone.gen3")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Tokens.accentHi)
                            .frame(width: 38, height: 38)
                            .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(container.displayName)
                                .font(Typography.cardTitle)
                                .foregroundStyle(Tokens.textPrimary)
                                .lineLimit(1)
                            Text(container.bundleID)
                                .font(Typography.mono)
                                .foregroundStyle(Tokens.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 6)
                        if container.isGame {
                            StatusPill(text: "Juego", kind: .warn)
                        }
                    }
                    Text(container.path)
                        .font(Typography.mono)
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    SecondaryButton("Cambiar app", systemImage: "arrow.triangle.2.circlepath") {
                        showAppPicker = true
                    }
                } else {
                    Text("Elige la app cuyo archivo quieres reemplazar.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    PrimaryButton("Elegir app", systemImage: "iphone.gen3") {
                        showAppPicker = true
                    }
                    if engine.isLoadingContainers {
                        HStack(spacing: 9) {
                            ProgressView()
                                .tint(Tokens.accentHi)
                            Text("Buscando contenedores…")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Paso 2: archivo destino

    private var targetSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                if selectedContainer == nil {
                    Text("Primero elige una app en el paso 1.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                } else {
                    browserBreadcrumb
                    if let target = selectedTarget {
                        selectedTargetCard(target)
                    } else if isLoadingEntries {
                        HStack(spacing: 9) {
                            ProgressView()
                                .tint(Tokens.accentHi)
                            Text("Leyendo la carpeta…")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                            Spacer(minLength: 0)
                        }
                    } else if let browserError {
                        WarningBanner(text: browserError)
                    } else if entries.isEmpty {
                        Text("Carpeta vacía o sin entradas legibles. Usa «Subir» para volver atrás.")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(entries.prefix(300)), id: \.id) { entry in
                                browserRow(entry)
                            }
                        }
                        if entries.count > 300 {
                            Text("Mostrando 300 de \(entries.count) entradas.")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textTertiary)
                        }
                    }
                }
            }
        }
    }

    private var browserBreadcrumb: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "internaldrive")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
                Text(selectedContainer?.displayName ?? "")
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                Text("/")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                Text(relativePath.isEmpty ? "raíz" : relativePath)
                    .font(Typography.mono)
                    .foregroundStyle(Tokens.accentHi)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            if !relativePath.isEmpty {
                Button {
                    goUp()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.up")
                            .font(.system(size: 12, weight: .semibold))
                        Text("..")
                            .font(.system(.subheadline, design: .monospaced))
                    }
                    .foregroundStyle(Tokens.textSecondary)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Subir un nivel")
            }
        }
    }

    private func browserRow(_ entry: FsEntry) -> some View {
        Button {
            if entry.isDirectory {
                openFolder(entry)
            } else {
                selectTarget(entry)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: entry.isDirectory ? "folder.fill" : "doc.text")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(entry.isDirectory ? Tokens.warning : Tokens.textSecondary)
                    .frame(width: 22)
                Text(entry.name)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 6)
                if entry.isDirectory {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                } else {
                    Text(Formatting.bytes(entry.size))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func selectedTargetCard(_ target: FsEntry) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "doc.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
                    .frame(width: 34, height: 34)
                    .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(target.name)
                        .font(Typography.rowTitle)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("\(Formatting.bytes(target.size)) · permisos \(target.permissions)")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                StatusPill(text: "Destino", kind: .accent)
            }
            Text("Relativa · \(targetRelativePath)")
                .font(Typography.mono)
                .foregroundStyle(Tokens.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Text(target.path)
                .font(Typography.mono)
                .foregroundStyle(Tokens.textTertiary)
                .lineLimit(1)
                .truncationMode(.middle)
            if let reason = FileReplaceService.protectedPathReason(for: target.path) {
                WarningBanner(text: "Ruta protegida: \(reason). No se podrá reemplazar.")
            }
            SecondaryButton("Quitar selección", systemImage: "xmark.circle") {
                selectedTarget = nil
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Tokens.accent.opacity(0.30), lineWidth: 1)
        )
    }

    // MARK: - Paso 3: sustituto

    private var replacementSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                if let data = replacementData {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: "arrowshape.replace.forward")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.success)
                            .frame(width: 34, height: 34)
                            .background(Tokens.success.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(replacementName)
                                .font(Typography.rowTitle)
                                .foregroundStyle(Tokens.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text(Formatting.bytes(Int64(data.count)))
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                        }
                        Spacer(minLength: 6)
                        StatusPill(text: "Listo", kind: .ok)
                    }
                    Text("SHA-256 · \(replacementSHA)")
                        .font(Typography.mono)
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    SecondaryButton("Elegir otro archivo", systemImage: "square.and.arrow.down") {
                        showImporter = true
                    }
                } else if isImporting {
                    HStack(spacing: 9) {
                        ProgressView()
                            .tint(Tokens.accentHi)
                        Text("Leyendo el archivo elegido…")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                        Spacer(minLength: 0)
                    }
                } else {
                    Text("Elige el archivo que ocupará el lugar del destino. Se copia una sola vez a memoria; el límite es 64 MB.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    PrimaryButton("Elegir sustituto", systemImage: "square.and.arrow.down") {
                        showImporter = true
                    }
                }
            }
        }
    }

    // MARK: - Paso 4: opciones y acción

    private var actionSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                ToggleRow(
                    title: "Guardar copia del original",
                    subtitle: "Obligatoria al reemplazar un archivo existente; permite restaurar desde el registro.",
                    isOn: $backupRequested
                )
                if selectedTarget != nil, !backupRequested {
                    WarningBanner(
                        text: "El reemplazo de un archivo existente necesita copia verificada del original. Actívala para poder reemplazar; el borrado siempre guarda copia."
                    )
                }
                if selectedTarget != nil {
                    VStack(alignment: .leading, spacing: 9) {
                        TextField("Nombre del preset (opcional)", text: $presetName)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textPrimary)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(12)
                            .background(
                                Tokens.input,
                                in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                                    .strokeBorder(Tokens.stroke, lineWidth: 1)
                            )
                        SecondaryButton("Guardar como preset", systemImage: "bookmark") {
                            savePreset()
                        }
                        .disabled(isBusy)
                    }
                }
                if let target = selectedTarget,
                   let reason = FileReplaceService.protectedPathReason(for: target.path) {
                    WarningBanner(text: "Ruta protegida: \(reason)")
                }
                PrimaryButton("Reemplazar archivo", systemImage: "arrowshape.replace.forward") {
                    requestAction(.replace)
                }
                .disabled(!canReplace)
                Button {
                    requestAction(.deleteTarget)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Borrar archivo del contenedor")
                            .font(Typography.button)
                    }
                    .foregroundStyle(Tokens.danger)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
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
                .disabled(!canDelete)
                Text("Solo se escribe al confirmar. Cierra la app destino antes de reemplazar y guarda copia del original si no estás seguro.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var canReplace: Bool {
        supported
            && selectedContainer != nil
            && selectedTarget != nil
            && replacementData != nil
            && backupRequested
            && !isBusy
            && !isImporting
    }

    private var canDelete: Bool {
        supported
            && selectedContainer != nil
            && selectedTarget != nil
            && !isBusy
    }

    // MARK: - Registros

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if records.isEmpty {
                EmptyState(
                    systemImage: "clock.arrow.circlepath",
                    title: "Sin registros",
                    message: "Cada reemplazo o borrado queda aquí con la copia del original para poder restaurarlo."
                )
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(records.prefix(40)), id: \.id) { record in
                        recordCard(record)
                    }
                }
                if records.count > 40 {
                    Text("Mostrando 40 de \(records.count) registros. «Borrar registro» limpia la lista completa.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 9) {
                SecondaryButton("Exportar actual", systemImage: "square.and.arrow.up") {
                    exportCurrent()
                }
                .disabled(selectedTarget == nil || isBusy)
                SecondaryButton("Borrar registro", systemImage: "trash") {
                    requestAction(.clearLog)
                }
                .disabled(records.isEmpty || isBusy)
            }
            if let exportedURL {
                ShareLink(item: exportedURL) {
                    HStack(spacing: 7) {
                        Image(systemName: "square.and.arrow.up.on.square")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Compartir copia exportada")
                            .font(Typography.button)
                    }
                    .foregroundStyle(Tokens.accentHi)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        Tokens.accentSoft,
                        in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func recordCard(_ record: FileReplaceRecord) -> some View {
        GlassCard(padding: 13) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: recordIcon(record.operation))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(recordTint(record.operation))
                    Text(record.operation.label)
                        .font(Typography.cardTitle)
                        .foregroundStyle(Tokens.textPrimary)
                    Spacer(minLength: 6)
                    Text(Formatting.timestamp(record.date))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }
                Text("\(record.appName) · \(record.bundleID)")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(record.targetPath)
                    .font(Typography.mono)
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 7) {
                    if record.operation != .delete {
                        Text(Formatting.bytes(record.replacementSizeBytes))
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    recordBackupPill(record)
                    Spacer(minLength: 0)
                }
                if record.backupPath != nil {
                    SecondaryButton("Restaurar", systemImage: "arrow.uturn.backward") {
                        requestAction(.restore(record))
                    }
                    .disabled(isBusy)
                }
            }
        }
    }

    @ViewBuilder
    private func recordBackupPill(_ record: FileReplaceRecord) -> some View {
        if record.backupPath != nil {
            StatusPill(text: "Con copia", kind: .ok)
        } else if record.operation == .writeNew {
            StatusPill(text: "Nuevo", kind: .muted)
        } else {
            StatusPill(text: "Sin copia", kind: .warn)
        }
    }

    private func recordIcon(_ operation: FileReplaceRecord.Operation) -> String {
        switch operation {
        case .replace: return "arrowshape.replace.forward"
        case .delete: return "trash"
        case .writeNew: return "plus.square"
        }
    }

    private func recordTint(_ operation: FileReplaceRecord.Operation) -> Color {
        switch operation {
        case .replace, .writeNew: return Tokens.accentHi
        case .delete: return Tokens.danger
        }
    }

    // MARK: - Presets

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if presets.isEmpty {
                EmptyState(
                    systemImage: "bookmark",
                    title: "Sin presets",
                    message: "Las recetas guardan app, ruta y preferencia de copia. Elige un archivo destino y usa «Guardar como preset» en el paso 4."
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(presets) { preset in
                        presetRow(preset)
                    }
                }
            }
        }
    }

    private func presetRow(_ preset: FileReplacePreset) -> some View {
        GlassCard(padding: 13) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                    Text(preset.name)
                        .font(Typography.rowTitle)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 6)
                    Button {
                        applyPreset(preset)
                    } label: {
                        presetIcon("arrow.down.circle", tint: Tokens.accentHi)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Aplicar preset")
                    Button(role: .destructive) {
                        deletePreset(preset)
                    } label: {
                        presetIcon("trash", tint: Tokens.danger)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Eliminar preset")
                }
                Text(preset.targetPath)
                    .font(Typography.mono)
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 7) {
                    Text(preset.appName)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                    if preset.backupRequested {
                        StatusPill(text: "Copia", kind: .ok)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func presetIcon(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 38, height: 38)
            .background(tint.opacity(0.12), in: Circle())
            .contentShape(Circle())
    }

    // MARK: - Pie

    private var footer: some View {
        Text("El sustituto se escribe en el contenedor de datos de la app. La copia del original vive en Documents/JARVIS/FileReplaceBackups y el registro permite restaurarla. Límite del sustituto: 64 MB.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }

    // MARK: - Carga y navegación del contenedor

    private func reloadLists() {
        records = FileReplaceService.loadLog()
        presets = FileReplaceService.loadPresets()
    }

    private func selectContainer(_ container: ContainerItem) {
        selectedContainer = container
        relativePath = ""
        entries = []
        selectedTarget = nil
        pendingSelectionPath = nil
        browserError = nil
        actionError = nil
        successMessage = nil
        exportedURL = nil
        replacementData = nil
        replacementName = ""
        replacementSHA = ""
        loadDirectory()
    }

    private func loadDirectory() {
        guard let container = selectedContainer else { return }
        let relative = relativePath
        isLoadingEntries = true
        browserError = nil
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<[FsEntry], Error> in
                do {
                    let list = try FuncionesEngine.shared.listDirectory(container: container, relativePath: relative)
                    // BAJA-12: oculta los enlaces simbólicos para que el
                    // navegador no los muestre como carpetas navegables.
                    let symlinks = FileReplaceService.symbolicLinkPaths(
                        among: list.map { $0.path },
                        containerRoot: container.path
                    )
                    return .success(list.filter { !symlinks.contains($0.path) })
                } catch {
                    return .failure(error)
                }
            }.value
            isLoadingEntries = false
            switch result {
            case .success(let list):
                entries = list
                if let pending = pendingSelectionPath {
                    pendingSelectionPath = nil
                    if let match = list.first(where: { $0.path == pending && !$0.isDirectory }) {
                        selectedTarget = match
                    }
                }
            case .failure(let error):
                entries = []
                browserError = describe(error)
            }
        }
    }

    private func goUp() {
        guard !relativePath.isEmpty else { return }
        relativePath = (relativePath as NSString).deletingLastPathComponent
        selectedTarget = nil
        loadDirectory()
    }

    private func openFolder(_ entry: FsEntry) {
        guard entry.isDirectory, let container = selectedContainer else { return }
        if FileReplaceService.isSymbolicLink(atPath: entry.path) {
            actionError = "No se puede abrir «\(entry.name)»: es un enlace simbólico y el reemplazo podría salir del contenedor."
            state.showToast("Enlace simbólico bloqueado", style: .error)
            return
        }
        guard let relative = FileReplaceService.relativePath(of: entry.path, in: container.path) else {
            actionError = "La carpeta queda fuera del contenedor de la app."
            return
        }
        relativePath = relative
        selectedTarget = nil
        actionError = nil
        loadDirectory()
    }

    private func selectTarget(_ entry: FsEntry) {
        guard !entry.isDirectory else { return }
        if FileReplaceService.isSymbolicLink(atPath: entry.path) {
            actionError = "No se puede reemplazar «\(entry.name)»: es un enlace simbólico."
            state.showToast("Enlace simbólico bloqueado", style: .error)
            return
        }
        selectedTarget = entry
        actionError = nil
        successMessage = nil
        exportedURL = nil
    }

    // MARK: - Sustituto

    private func handleImporterResult(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            importReplacement(from: url)
        case .failure(let error):
            actionError = "Selector de archivos: \(error.localizedDescription)"
            state.showToast("No se pudo abrir el selector", style: .error)
        }
    }

    private func importReplacement(from url: URL) {
        isImporting = true
        actionError = nil
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<(data: Data, name: String, digest: String), Error> in
                let accessed = url.startAccessingSecurityScopedResource()
                defer {
                    if accessed {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                do {
                    if let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize),
                       size > FileReplaceService.maximumPayloadBytes {
                        throw FileReplaceError.targetTooLarge(Int64(size))
                    }
                    let data = try Data(contentsOf: url)
                    guard data.count <= FileReplaceService.maximumPayloadBytes else {
                        throw FileReplaceError.targetTooLarge(Int64(data.count))
                    }
                    let digest = FileReplaceService.sha256Hex(data)
                    return .success((data: data, name: url.lastPathComponent, digest: digest))
                } catch {
                    return .failure(error)
                }
            }.value
            isImporting = false
            switch result {
            case .success(let payload):
                replacementData = payload.data
                replacementName = payload.name
                replacementSHA = payload.digest
                successMessage = nil
                state.showToast("Sustituto cargado", style: .success)
            case .failure(let error):
                actionError = describe(error)
                engine.noteError(error)
                state.showToast("No se pudo leer el archivo", style: .error)
            }
        }
    }

    // MARK: - Acciones

    private func requestAction(_ action: ReplaceAction) {
        pendingAction = action
        showConfirmation = true
    }

    private var confirmationTitle: String {
        switch pendingAction {
        case .some(.replace): return "¿Reemplazar el archivo?"
        case .some(.deleteTarget): return "¿Borrar el archivo?"
        case .some(.restore): return "¿Restaurar la copia del original?"
        case .some(.clearLog): return "¿Borrar el registro?"
        case .none: return "Confirmar acción"
        }
    }

    private var confirmationMessage: String {
        switch pendingAction {
        case .some(.replace):
            let app = selectedContainer?.displayName ?? "la app"
            let route = targetRelativePath.isEmpty
                ? (selectedTarget?.name ?? "el archivo")
                : targetRelativePath
            let replacementLine: String
            if let data = replacementData {
                replacementLine = "Sustituto: \(replacementName) · \(Formatting.bytes(Int64(data.count)))."
            } else {
                replacementLine = ""
            }
            let backupLine = backupRequested
                ? "Se guardará una copia verificada del original (obligatoria al reemplazar un archivo existente)."
                : "Sin copia del original no se puede reemplazar un archivo existente."
            return "Se escribirá en el contenedor de \(app).\n\nDestino: \(route)\n\(replacementLine)\n\n\(backupLine)\n\nCierra la app destino antes de continuar."
        case .some(.deleteTarget):
            let app = selectedContainer?.displayName ?? "la app"
            let route = targetRelativePath.isEmpty
                ? (selectedTarget?.name ?? "el archivo")
                : targetRelativePath
            return "Se borrará \(route) del contenedor de \(app).\n\nLa copia de seguridad es obligatoria: se guarda una copia verificada del original para poder restaurarlo después."
        case .some(.restore(let record)):
            return "Se restaurará la copia del \(Formatting.timestamp(record.date)) sobre:\n\(record.targetPath)\n\nEl archivo actual se aparta en la misma carpeta (.jarvis-pre-restore) por si acaso. Cierra la app destino antes de restaurar: si es una base de datos, se neutralizan sus sidecars SQLite (-wal/-shm)."
        case .some(.clearLog):
            return "Se borrará el registro de operaciones. Las copias guardadas en Documents/JARVIS/FileReplaceBackups no se eliminan."
        case .none:
            return ""
        }
    }

    @ViewBuilder
    private var confirmationButtons: some View {
        switch pendingAction {
        case .some(.replace):
            Button("Cancelar", role: .cancel) {
                pendingAction = nil
            }
            Button("Reemplazar", role: .destructive) {
                pendingAction = nil
                runReplace()
            }
        case .some(.deleteTarget):
            Button("Cancelar", role: .cancel) {
                pendingAction = nil
            }
            Button("Borrar", role: .destructive) {
                pendingAction = nil
                runDelete()
            }
        case .some(.restore(let record)):
            Button("Cancelar", role: .cancel) {
                pendingAction = nil
            }
            Button("Restaurar", role: .destructive) {
                pendingAction = nil
                runRestore(record)
            }
        case .some(.clearLog):
            Button("Cancelar", role: .cancel) {
                pendingAction = nil
            }
            Button("Borrar registro", role: .destructive) {
                pendingAction = nil
                FileReplaceService.clearLog()
                records = FileReplaceService.loadLog()
                if let warning = FileReplaceService.consumePersistenceWarning() {
                    actionError = warning
                    state.showToast("No se pudo borrar el registro", style: .error)
                } else {
                    state.showToast("Registro borrado", style: .info)
                }
            }
        case .none:
            Button("Cerrar", role: .cancel) {
                pendingAction = nil
            }
        }
    }

    private func runReplace() {
        guard let container = selectedContainer,
              let target = selectedTarget,
              let payload = replacementData else { return }
        isBusy = true
        actionError = nil
        successMessage = nil
        let bundleID = container.bundleID
        let appName = container.displayName
        let targetPath = target.path
        let targetName = target.name
        let saveBackup = backupRequested
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<FileReplaceRecord, Error> in
                do {
                    return .success(
                        try FileReplaceService.replace(
                            targetPath: targetPath,
                            payload: payload,
                            bundleID: bundleID,
                            appName: appName,
                            backupRequested: saveBackup
                        )
                    )
                } catch {
                    return .failure(error)
                }
            }.value
            isBusy = false
            switch result {
            case .success(let record):
                records = FileReplaceService.loadLog()
                let hashPrefix = record.replacementSHA256.map { String($0.prefix(12)) } ?? ""
                successMessage = "\(record.operation.label): \(targetName) · \(Formatting.bytes(record.replacementSizeBytes)) · SHA-256 \(hashPrefix)…"
                replacementData = nil
                replacementName = ""
                replacementSHA = ""
                exportedURL = nil
                pendingSelectionPath = record.targetPath
                loadDirectory()
                if let warning = FileReplaceService.consumePersistenceWarning() {
                    actionError = warning
                    state.showToast("Hecho, pero sin registro", style: .error)
                } else {
                    state.showToast("Archivo reemplazado y verificado", style: .success)
                }
            case .failure(let error):
                actionError = describe(error)
                engine.noteError(error)
                state.showToast("No se pudo reemplazar", style: .error)
            }
        }
    }

    private func runDelete() {
        guard let container = selectedContainer, let target = selectedTarget else { return }
        isBusy = true
        actionError = nil
        successMessage = nil
        let bundleID = container.bundleID
        let appName = container.displayName
        let targetPath = target.path
        let targetName = target.name
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<FileReplaceRecord, Error> in
                do {
                    return .success(
                        try FileReplaceService.deleteTarget(
                            targetPath: targetPath,
                            bundleID: bundleID,
                            appName: appName
                        )
                    )
                } catch {
                    return .failure(error)
                }
            }.value
            isBusy = false
            switch result {
            case .success:
                records = FileReplaceService.loadLog()
                successMessage = "Borrado: \(targetName). La copia verificada está guardada en el registro."
                selectedTarget = nil
                pendingSelectionPath = nil
                exportedURL = nil
                loadDirectory()
                if let warning = FileReplaceService.consumePersistenceWarning() {
                    actionError = warning
                    state.showToast("Hecho, pero sin registro", style: .error)
                } else {
                    state.showToast("Archivo borrado con copia", style: .success)
                }
            case .failure(let error):
                actionError = describe(error)
                engine.noteError(error)
                state.showToast("No se pudo borrar", style: .error)
            }
        }
    }

    private func runRestore(_ record: FileReplaceRecord) {
        isBusy = true
        actionError = nil
        successMessage = nil
        let targetName = (record.targetPath as NSString).lastPathComponent
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<Void, Error> in
                do {
                    try FileReplaceService.restore(record: record)
                    return .success(())
                } catch {
                    return .failure(error)
                }
            }.value
            isBusy = false
            switch result {
            case .success:
                records = FileReplaceService.loadLog()
                successMessage = "Copia restaurada: \(targetName)."
                if selectedContainer != nil {
                    pendingSelectionPath = record.targetPath
                    loadDirectory()
                }
                state.showToast("Copia restaurada y verificada", style: .success)
            case .failure(let error):
                actionError = describe(error)
                engine.noteError(error)
                state.showToast("No se pudo restaurar", style: .error)
            }
        }
    }

    private func exportCurrent() {
        guard let container = selectedContainer, let target = selectedTarget, !isBusy else { return }
        isBusy = true
        actionError = nil
        let path = target.path
        let bundleID = container.bundleID
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<URL, Error> in
                do {
                    return .success(
                        try FileReplaceService.exportTarget(targetPath: path, bundleID: bundleID)
                    )
                } catch {
                    return .failure(error)
                }
            }.value
            isBusy = false
            switch result {
            case .success(let url):
                exportedURL = url
                state.showToast("Copia exportada", style: .success)
            case .failure(let error):
                actionError = describe(error)
                engine.noteError(error)
                state.showToast("No se pudo exportar", style: .error)
            }
        }
    }

    private func savePreset() {
        guard let container = selectedContainer, let target = selectedTarget else { return }
        presets = FileReplaceService.savePreset(
            name: presetName,
            bundleID: container.bundleID,
            appName: container.displayName,
            targetPath: target.path,
            backupRequested: backupRequested
        )
        presetName = ""
        if let warning = FileReplaceService.consumePersistenceWarning() {
            actionError = warning
            state.showToast("Preset no guardado", style: .error)
        } else {
            state.showToast("Preset guardado", style: .success)
        }
    }

    private func deletePreset(_ preset: FileReplacePreset) {
        FileReplaceService.deletePreset(id: preset.id)
        presets = FileReplaceService.loadPresets()
        if let warning = FileReplaceService.consumePersistenceWarning() {
            actionError = warning
            state.showToast("Preset no eliminado del disco", style: .error)
        } else {
            state.showToast("Preset eliminado", style: .info)
        }
    }

    private func applyPreset(_ preset: FileReplacePreset) {
        guard let container = engine.containers.first(where: { $0.bundleID == preset.bundleID }) else {
            actionError = "El preset apunta a una app que ya no está en el catálogo actual."
            return
        }
        guard let fileRelative = FileReplaceService.relativePath(of: preset.targetPath, in: container.path),
              !fileRelative.isEmpty else {
            actionError = "El preset no pertenece al contenedor actual de esa app (¿se reinstaló?)."
            return
        }
        let directoryRelative = (fileRelative as NSString).deletingLastPathComponent
        selectedContainer = container
        selectedTarget = nil
        backupRequested = preset.backupRequested
        relativePath = directoryRelative
        pendingSelectionPath = container.path + "/" + fileRelative
        exportedURL = nil
        successMessage = nil
        actionError = nil
        state.showToast("Preset aplicado", style: .info)
        loadDirectory()
    }

    private func describe(_ error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription,
           !description.isEmpty {
            return description
        }
        return error.localizedDescription
    }
}

// MARK: - Confirmaciones

/// Acción pendiente de confirmar en el `.alert`.
private enum ReplaceAction: Identifiable {
    case replace
    case deleteTarget
    case restore(FileReplaceRecord)
    case clearLog

    var id: String {
        switch self {
        case .replace: return "replace"
        case .deleteTarget: return "delete"
        case .restore(let record): return "restore-\(record.id.uuidString)"
        case .clearLog: return "clear-log"
        }
    }
}

// MARK: - Selector de app

/// Hoja para elegir la app destino entre los contenedores resueltos por el
/// motor. Usa el mismo catálogo que el hub de Funciones.
private struct FileReplaceAppPickerSheet: View {
    @ObservedObject private var engine = FuncionesEngine.shared
    @Environment(\.dismiss) private var dismiss

    let onPick: (ContainerItem) -> Void

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    if engine.containers.isEmpty {
                        EmptyState(
                            systemImage: "folder.badge.questionmark",
                            title: "Sin contenedores",
                            message: "No se resolvió ningún contenedor. Abre la app destino una vez y vuelve a buscar.",
                            actionTitle: "Buscar apps",
                            action: {
                                Task { await engine.reloadContainers() }
                            }
                        )
                    } else {
                        ForEach(engine.containers) { container in
                            appRow(container)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .navigationTitle("Elegir app")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") {
                        dismiss()
                    }
                    .foregroundStyle(Tokens.textSecondary)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await engine.reloadContainers() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Buscar de nuevo")
                }
            }
        }
    }

    private func appRow(_ container: ContainerItem) -> some View {
        Button {
            onPick(container)
            dismiss()
        } label: {
            GlassCard(padding: 13) {
                HStack(alignment: .center, spacing: 11) {
                    Image(systemName: container.isGame ? "gamecontroller.fill" : "iphone.gen3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                        .frame(width: 34, height: 34)
                        .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(container.displayName)
                            .font(Typography.rowTitle)
                            .foregroundStyle(Tokens.textPrimary)
                            .lineLimit(1)
                        Text(container.bundleID)
                            .font(Typography.mono)
                            .foregroundStyle(Tokens.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
