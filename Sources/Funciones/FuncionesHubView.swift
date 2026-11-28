import SwiftUI

/// Pestaña «Funciones»: herramientas reales sobre el motor de JARVIS.
/// Se ha dejado solo lo útil y seguro: estado del dispositivo, diagnóstico del
/// motor, limpiador de caché y paquetes `.3106`.
struct FuncionesHubView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                statusCard
                SectionLabel(text: "SISTEMA")
                gridSystem
                SectionLabel(text: "HERRAMIENTAS")
                gridTools
                noteCard
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task {
            engine.refreshAll()
            if engine.containers.isEmpty, !engine.isLoadingContainers {
                await engine.reloadContainers()
            }
        }
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "FUNCIONES",
            title: "Funciones",
            subtitle: "El motor de JARVIS y sus herramientas."
        ) {
            Button {
                engine.refreshAll()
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

    // MARK: - Estado del motor

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                Text(engine.assessment.headline)
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(engine.assessment.supported ? Tokens.success : Tokens.danger)
                Spacer()
                StatusPill(
                    text: engine.assessment.backendLabel.uppercased(),
                    kind: engine.assessment.supported ? .ok : .bad
                )
            }
            Text(engine.assessment.reason)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Tokens.separator)
            statusRow(title: "MOTOR", value: SupportPolicy.backendDescription)
            statusRow(
                title: "APP GROUP",
                value: ExploitSupport.appGroupIdentifier ?? "sin App Group"
            )
            statusRow(title: "PARCHES", value: engine.patchSessionState)
            if ExploitSupport.backend == .kernel {
                statusRow(
                    title: "KERNEL",
                    value: state.kernelUnlocked ? "desbloqueado" : "bloqueado · pulsa DESBLOQUEAR en Aim"
                )
            }
            statusRow(
                title: "CONTENEDORES",
                value: engine.isLoadingContainers ? "buscando…" : "\(engine.containers.count) detectados"
            )
            statusRow(
                title: "PAQUETES",
                value: engine.packages.isEmpty ? "ninguno importado" : "\(engine.packages.count) importados"
            )
        }
        .padding(16)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func statusRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tokens.textPrimary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
    }

    // MARK: - Rejillas

    private var gridSystem: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink { DispositivoView() } label: {
                FuncionesTile(
                    icon: "iphone",
                    title: "Dispositivo",
                    subtitle: "Modelo, iOS y compatibilidad",
                    tint: Tokens.accentHi
                )
            }
            NavigationLink { DiagnosticoView() } label: {
                FuncionesTile(
                    icon: "stethoscope",
                    title: "Diagnóstico",
                    subtitle: "Acceso, journal y reparación",
                    tint: Tokens.warning
                )
            }
        }
        .buttonStyle(.plain)
    }

    private var gridTools: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink { LimpiadorView() } label: {
                FuncionesTile(
                    icon: "sparkles",
                    title: "Limpiador",
                    subtitle: "Caché y temporales",
                    tint: Tokens.success
                )
            }
            NavigationLink { PaquetesView() } label: {
                FuncionesTile(
                    icon: "shippingbox.fill",
                    title: "Paquetes .3106",
                    subtitle: "Importa, aplica y restaura",
                    tint: Tokens.accentHi
                )
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Nota y pie

    private var noteCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tokens.success)
            Text("Nada se escribe en el juego desde esta pestaña. La escritura solo ocurre al pulsar ACTIVAR en Aim o Holo, con preparación previa y copia de los originales.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.success.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Tokens.success.opacity(0.22), lineWidth: 1)
        )
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text("JARVIS v\(AppVersion.text)")
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textTertiary)
            Text("Motor 3106 3.2.8 · GPLv3")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}

/// Tarjeta de herramienta del hub.
struct FuncionesTile: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            Text(title)
                .font(Typography.cardTitle)
                .foregroundStyle(Tokens.textPrimary)
            Text(subtitle)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }
}
