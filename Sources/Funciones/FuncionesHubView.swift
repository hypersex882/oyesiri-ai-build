import SwiftUI

/// Pestaña «Funciones»: hub de herramientas reales construidas sobre el motor
/// de JARVIS (acceso a contenedores, paquetes .3106, copias, Wi-Fi y
/// diagnóstico). Sustituye al antiguo placeholder de Holo PJ.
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
                Group {
                    SectionLabel(text: "SISTEMA")
                    gridSystem
                    SectionLabel(text: "ARCHIVOS Y DATOS")
                    gridData
                    SectionLabel(text: "MANTENIMIENTO")
                    gridMaintenance
                    SectionLabel(text: "INFORMACIÓN")
                    gridInfo
                    footer
                }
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
            subtitle: "Herramientas del dispositivo con el motor de JARVIS."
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
            statusRow(
                title: "CONTENEDORES",
                value: engine.isLoadingContainers ? "buscando…" : "\(engine.containers.count) detectados"
            )
            NavigationLink {
                DiagnosticoView()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "stethoscope")
                    Text("Abrir diagnóstico del motor")
                        .font(Typography.captionStrong)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(Tokens.accentHi)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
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
            NavigationLink { ArchivosView() } label: {
                FuncionesTile(
                    icon: "folder.fill",
                    title: "Archivos",
                    subtitle: "Navega los contenedores",
                    tint: Tokens.warning
                )
            }
        }
        .buttonStyle(.plain)
    }

    private var gridData: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink { BackupCenterView() } label: {
                FuncionesTile(
                    icon: "externaldrive.fill",
                    title: "Copias",
                    subtitle: "Guarda y restaura datos",
                    tint: Tokens.success
                )
            }
            NavigationLink { PaquetesView() } label: {
                FuncionesTile(
                    icon: "shippingbox.fill",
                    title: "Paquetes .3106",
                    subtitle: "Importa y aplica",
                    tint: Tokens.accentHi
                )
            }
        }
        .buttonStyle(.plain)
    }

    private var gridMaintenance: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink { LimpiadorView() } label: {
                FuncionesTile(
                    icon: "sparkles",
                    title: "Limpiador",
                    subtitle: "Caché y temporales",
                    tint: Tokens.success
                )
            }
            NavigationLink { WiFiView() } label: {
                FuncionesTile(
                    icon: "wifi",
                    title: "Wi-Fi",
                    subtitle: "Transfiere por navegador",
                    tint: Tokens.warning
                )
            }
        }
        .buttonStyle(.plain)
    }

    private var gridInfo: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink { RegistroView() } label: {
                FuncionesTile(
                    icon: "list.bullet.rectangle",
                    title: "Registro",
                    subtitle: "Eventos de la app",
                    tint: Tokens.textSecondary
                )
            }
            NavigationLink { CreditosView() } label: {
                FuncionesTile(
                    icon: "doc.text.fill",
                    title: "Créditos",
                    subtitle: "GPL y atribuciones",
                    tint: Tokens.textSecondary
                )
            }
        }
        .buttonStyle(.plain)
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
