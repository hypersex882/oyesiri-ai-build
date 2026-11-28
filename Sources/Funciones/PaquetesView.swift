import SwiftUI
import UniformTypeIdentifiers

/// Paquetes `.3106`: importa, aplica con la copia de seguridad del motor y
/// restaura los originales de la sesiÃ³n de parches.
struct PaquetesView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var showImporter = false
    @State private var actionError: String?
    @State private var pending: PackageConfirmation?
    @State private var showConfirmation = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                if let actionError {
                    WarningBanner(text: actionError)
                }
                SectionLabel(text: "SESIÃ“N DEL MOTOR")
                sessionCard
                SectionLabel(text: "PAQUETES IMPORTADOS (\(engine.packages.count))")
                importButton
                if engine.packages.isEmpty {
                    emptyState
                } else {
                    ForEach(engine.packages) { package in
                        packageCard(package)
                    }
                }
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Paquetes")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            engine.reloadPackages()
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item, .data]) { result in
            importPackage(result)
        }
        .alert(confirmationTitle, isPresented: $showConfirmation) {
            confirmationButtons
        } message: {
            Text(confirmationMessage)
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "BIBLIOTECA",
            title: "Paquetes .3106",
            subtitle: "Importa, aplica y restaura con el motor 3106."
        ) {
            Button {
                engine.reloadPackages()
                state.showToast("Biblioteca actualizada")
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 46, height: 46)
                    .background(Tokens.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualizar paquetes")
        }
    }

    // MARK: - SesiÃ³n del motor

    private var sessionCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    Text("SesiÃ³n de parches")
                        .font(Typography.cardTitle)
                        .foregroundStyle(Tokens.textPrimary)
                    Spacer(minLength: 6)
                    StatusPill(text: sessionBadge.text, kind: sessionBadge.kind)
                }

                Text(sessionExplanation)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if engine.isWorkingPackage {
                    HStack(spacing: 9) {
                        ProgressView()
                            .tint(Tokens.accentHi)
                        Text(engine.packageStatus.isEmpty ? "Trabajandoâ€¦" : engine.packageStatus)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                } else if !engine.packageStatus.isEmpty {
                    Text(engine.packageStatus)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if showsRestore || showsDiscard {
                    VStack(spacing: 9) {
                        if showsRestore {
                            SecondaryButton("Restaurar originales", systemImage: "arrow.uturn.backward") {
                                request(.restore)
                            }
                        }
                        if showsDiscard {
                            SecondaryButton("Descartar preparaciÃ³n", systemImage: "xmark.circle") {
                                request(.discard)
                            }
                        }
                    }
                    .disabled(engine.isWorkingPackage)
                }
            }
        }
    }

    private var sessionBadge: (text: String, kind: PillKind) {
        let sessionState = engine.patchSessionState
        if sessionState.hasPrefix("Activo") { return ("Activo", .ok) }
        if sessionState.hasPrefix("Preparado") { return ("Preparado", .warn) }
        if sessionState == "Limpio" { return ("Limpio", .off) }
        // M-4: journal corrupto o sesión a medias → no se puede llamar "Limpio".
        return ("Revisar", .bad)
    }

    private var sessionExplanation: String {
        let sessionState = engine.patchSessionState
        if sessionState.hasPrefix("Activo") {
            return "Los parches estÃ¡n escritos en el contenedor del juego. Â«Restaurar originalesÂ» devuelve los archivos que el motor guardÃ³ antes de escribir."
        }
        if sessionState.hasPrefix("Preparado") {
            return "El motor preparÃ³ los archivos y guardÃ³ los originales, pero todavÃ­a no ha escrito nada en el juego."
        }
        if sessionState != "Limpio" {
            return "El motor tiene una sesión de parches pendiente (\(sessionState)). Abre Diagnóstico para restaurar, forzar la restauración o archivar el registro del motor; no se ha borrado ninguna copia."
        }
        return "No hay ninguna sesiÃ³n de parches abierta. Aplica un paquete para que el motor prepare los archivos y respalde los originales."
    }

    private var showsRestore: Bool {
        engine.patchSessionState != "Limpio"
    }

    private var showsDiscard: Bool {
        engine.patchSessionState.hasPrefix("Preparado")
    }

    // MARK: - Importar

    private var importButton: some View {
        PrimaryButton("Importar .3106", systemImage: "square.and.arrow.down") {
            showImporter = true
        }
    }

    private var emptyState: some View {
        EmptyState(
            systemImage: "shippingbox",
            title: "Sin paquetes importados",
            message: "Los paquetes .3106 son los mismos que usa la app de referencia. El motor hace una copia de los originales y verifica SHA-256 antes de escribir.",
            actionTitle: "Importar .3106",
            action: { showImporter = true }
        )
    }

    // MARK: - Tarjeta de paquete

    private func packageCard(_ package: LocalPackage) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(package.name)
                            .font(Typography.cardTitle)
                            .foregroundStyle(Tokens.textPrimary)
                            .lineLimit(2)
                        Text("\(package.ruleCount) reglas")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    Spacer(minLength: 6)
                    if package.isPasswordProtected {
                        StatusPill(text: "Con clave", kind: .warn)
                    }
                }

                Text(bundleLine(package))
                    .font(Typography.mono)
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                HStack(spacing: 7) {
                    Image(systemName: "shippingbox")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                    Text("\(Formatting.bytes(package.bytes)) Â· \(Formatting.timestamp(package.date))")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 9) {
                    PrimaryButton("Aplicar", systemImage: "play.fill") {
                        request(.apply(package))
                    }
                    deleteButton(package)
                }
                .disabled(engine.isWorkingPackage)
            }
        }
    }

    private func bundleLine(_ package: LocalPackage) -> String {
        package.bundleIDs.isEmpty ? "Sin bundle IDs declarados" : package.bundleIDs.joined(separator: " Â· ")
    }

    private func deleteButton(_ package: LocalPackage) -> some View {
        Button {
            request(.delete(package))
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .semibold))
                Text("Eliminar")
                    .font(Typography.button)
            }
            .foregroundStyle(Tokens.danger)
            .padding(.horizontal, 14)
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
    }

    // MARK: - Pie

    private var footer: some View {
        Text("Aplicar un paquete escribe en el contenedor del juego. El motor respalda los originales y verifica SHA-256; cierra el juego antes de aplicar y usa Â«Restaurar originalesÂ» para volver atrÃ¡s.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }

    // MARK: - Confirmaciones

    private enum PackageConfirmation: Identifiable {
        case apply(LocalPackage)
        case delete(LocalPackage)
        case restore
        case forceRestore([String])
        case discard

        var id: String {
            switch self {
            case .apply(let package): return "apply-\(package.id)"
            case .delete(let package): return "delete-\(package.id)"
            case .restore: return "restore"
            case .forceRestore: return "force-restore"
            case .discard: return "discard"
            }
        }
    }

    private func request(_ confirmation: PackageConfirmation) {
        pending = confirmation
        showConfirmation = true
    }

    private var confirmationTitle: String {
        switch pending {
        case .some(.apply(_)): return "Â¿Aplicar el paquete?"
        case .some(.delete(_)): return "Â¿Eliminar el paquete?"
        case .some(.restore): return "Â¿Restaurar los originales?"
        case .some(.forceRestore): return "Â¿Restaurar de todos modos?"
        case .some(.discard): return "Â¿Descartar la preparaciÃ³n?"
        case .none: return "Confirmar acciÃ³n"
        }
    }

    private var confirmationMessage: String {
        switch pending {
        case .some(.apply(let package)):
            let targets = package.bundleIDs.isEmpty
                ? "los contenedores que indique el paquete"
                : package.bundleIDs.joined(separator: ", ")
            return "Se escribirÃ¡n \(package.ruleCount) reglas en \(targets). El motor crea una copia de seguridad de los originales y verifica SHA-256 antes de escribir. Cierra el juego antes de continuar."
        case .some(.delete(let package)):
            return "Se borrarÃ¡ Â«\(package.name)Â» de la carpeta de paquetes. No cambia nada del juego."
        case .some(.restore):
            return "Se devolverÃ¡n los archivos originales guardados por la Ãºltima sesiÃ³n de parches. El juego volverÃ¡ a su estado sin parches."
        case .some(.forceRestore(let paths)):
            let preview = paths.prefix(4).joined(separator: ", ")
            return "Estos archivos del juego cambiaron despuÃ©s del parche: \(preview). Se restaurarÃ¡n los originales de todas formas y se perderÃ¡n esos cambios. El estado actual queda guardado en la carpeta de recuperaciÃ³n del motor."
        case .some(.discard):
            return "Se descartarÃ¡ la preparaciÃ³n actual y sus originales respaldados. No se ha escrito nada en el juego."
        case .none:
            return ""
        }
    }

    @ViewBuilder
    private var confirmationButtons: some View {
        switch pending {
        case .some(.apply(let package)):
            Button("Cancelar", role: .cancel) {
                pending = nil
            }
            Button("Aplicar", role: .destructive) {
                pending = nil
                runApply(package)
            }
        case .some(.delete(let package)):
            Button("Cancelar", role: .cancel) {
                pending = nil
            }
            Button("Eliminar", role: .destructive) {
                pending = nil
                runDelete(package)
            }
        case .some(.restore):
            Button("Cancelar", role: .cancel) {
                pending = nil
            }
            Button("Restaurar", role: .destructive) {
                pending = nil
                runRestore()
            }
        case .some(.forceRestore):
            Button("Cancelar", role: .cancel) {
                pending = nil
            }
            Button("Restaurar de todos modos", role: .destructive) {
                pending = nil
                runForceRestore()
            }
        case .some(.discard):
            Button("Cancelar", role: .cancel) {
                pending = nil
            }
            Button("Descartar", role: .destructive) {
                pending = nil
                runDiscard()
            }
        case .none:
            Button("Cerrar", role: .cancel) {
                pending = nil
            }
        }
    }

    // MARK: - Acciones

    private func runApply(_ package: LocalPackage) {
        Task { @MainActor in
            let error = await engine.applyPackage(package)
            // M-11: mantiene el estado de Aim coherente con lo hecho en Paquetes.
            state.refreshPatchEngineStateFromJournal()
            if let error {
                actionError = error
                state.showToast("No se pudo aplicar el paquete", style: .error)
            } else {
                actionError = nil
                state.showToast("Paquete aplicado y verificado", style: .success)
            }
        }
    }

    /// Restaurar: primero se inspecciona el estado real. Si el juego modificó
    /// los archivos parcheados, el motor falla cerrado y se pide confirmación
    /// destructiva («Restaurar de todos modos»).
    private func runRestore() {
        Task { @MainActor in
            let inspection = await engine.inspectPatchRestore()
            if let inspection, !inspection.changedTargets.isEmpty {
                // Se espera al cierre del diálogo anterior antes de presentar el
                // aviso destructivo (SwiftUI no encola dos presentaciones).
                try? await Task.sleep(nanoseconds: 350_000_000)
                pending = .forceRestore(inspection.changedTargets.map(\.displayPath))
                showConfirmation = true
                return
            }
            await performRestore(allowChangedTargets: false)
        }
    }

    /// Restauración forzada: pierde los cambios externos del juego, como en 3106.
    private func runForceRestore() {
        Task { @MainActor in
            await performRestore(allowChangedTargets: true)
        }
    }

    private func performRestore(allowChangedTargets: Bool) async {
        let error = await engine.restorePackageSession(allowChangedTargets: allowChangedTargets)
        // M-11: Aim debe ver el cambio de sesión hecho desde Paquetes.
        state.refreshPatchEngineStateFromJournal()
        if let error {
            actionError = error
            state.showToast("No se pudo restaurar", style: .error)
        } else {
            actionError = nil
            state.showToast("Originales restaurados", style: .success)
        }
    }

    private func runDelete(_ package: LocalPackage) {
        engine.deletePackage(package)
        actionError = nil
        state.showToast("Paquete eliminado", style: .info)
    }

    /// A-3: «Descartar» solo avisa de éxito si el motor lo confirmó.
    private func runDiscard() {
        Task { @MainActor in
            let error = await engine.discardPatchSession()
            state.refreshPatchEngineStateFromJournal()
            if let error {
                actionError = error
                state.showToast("No se descartó la preparación", style: .error)
            } else {
                actionError = nil
                state.showToast("Preparación descartada", style: .info)
            }
        }
    }

    private func importPackage(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            if let error = engine.importPackage(from: url) {
                actionError = error
                state.showToast("No se pudo importar el paquete", style: .error)
            } else {
                actionError = nil
                state.showToast("Paquete importado", style: .success)
            }
        case .failure(let error):
            actionError = "Selector de archivos: \(error.localizedDescription)"
        }
    }
}
