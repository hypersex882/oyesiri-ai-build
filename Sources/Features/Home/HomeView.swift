import SwiftUI

/// Pestaña Funciones: marca, acceso, accesos rápidos, métricas, caché y actividad.
struct HomeView: View {
    @EnvironmentObject private var state: AppState

    private let metricColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]
    private let quickColumns = [
        GridItem(.flexible(), spacing: 9),
        GridItem(.flexible(), spacing: 9),
        GridItem(.flexible(), spacing: 9)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                brandRow
                ScreenHeader(
                    title: "Tu iPhone, en orden",
                    subtitle: "Sesión de demostración · datos de ejemplo"
                )
                accessHero
                quickActions
                metrics
                cacheCard
                activityCard
                updateRow
                footer
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Marca

    private var brandRow: some View {
        HStack(spacing: 10) {
            BrandMark(size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Wordmark(size: 18)
                Text("PROTOTIPO P0 · DATOS DE EJEMPLO")
                    .font(.system(size: 9, weight: .semibold))
                    .kerning(1.1)
                    .foregroundStyle(Tokens.textTertiary)
            }
            Spacer(minLength: 8)
            StatusPill(text: "Demo", kind: .off)
        }
    }

    // MARK: - Acceso

    private var accessHero: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                        .frame(width: 38, height: 38)
                        .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Acceso al sistema")
                            .font(Typography.cardTitle)
                            .foregroundStyle(Tokens.textPrimary)
                        Text(state.accessStatus == .ready
                             ? "Todo listo para revisar archivos y ajustes."
                             : "Sin acceso todavía. Pulsa Comprobar.")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    Spacer(minLength: 6)
                    StatusPill(
                        text: state.accessStatus.title,
                        kind: state.accessStatus == .ready ? .ok : .warn
                    )
                }

                Text("Esta demo no modifica tu sistema: archivos, ajustes y parches son simulados.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 9) {
                    PrimaryButton("Comprobar") {
                        state.checkAccess()
                    }
                    SecondaryButton("Diagnóstico") {
                        state.present(.diagnostics)
                    }
                }

                HStack(spacing: 6) {
                    metaChip(icon: "cpu", text: "Kernel \(state.device.kernel)")
                    metaChip(icon: "shield.lefthalf.filled", text: "App Group")
                    metaChip(icon: "iphone", text: state.device.systemName)
                }
            }
        }
    }

    private func metaChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .medium))
            Text(text)
                .font(.system(size: 9.5, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Tokens.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Tokens.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
    }

    // MARK: - Accesos rápidos

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Accesos rápidos")
            LazyVGrid(columns: quickColumns, spacing: 9) {
                QuickAction(icon: "folder.fill", title: "Archivos") {
                    state.select(tab: .files)
                }
                QuickAction(icon: "rectangle.stack.fill", title: "Parches") {
                    state.select(tab: .patches)
                }
                QuickAction(icon: "photo.fill", title: "Fondos") {
                    state.select(tab: .wallpapers)
                }
                QuickAction(icon: "externaldrive.badge.timemachine", title: "Backup") {
                    state.present(.backup)
                }
                QuickAction(icon: "magnifyingglass", title: "Búsqueda") {
                    state.present(.search)
                }
                QuickAction(icon: "wand.and.stars", title: "Gestalt") {
                    state.present(.gestalt)
                }
            }
        }
    }

    // MARK: - Métricas

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Estado")
            LazyVGrid(columns: metricColumns, spacing: 10) {
                MetricTile(
                    systemImage: "internaldrive",
                    title: "Almacenamiento",
                    value: Formatting.bytes(state.device.freeBytes),
                    hint: "disponibles"
                )
                MetricTile(
                    systemImage: "iphone",
                    title: "Sistema",
                    value: state.device.systemName,
                    hint: "compatible"
                )
                MetricTile(
                    systemImage: "wifi",
                    title: "Backend",
                    value: state.device.backendConnected ? "Conectado" : "Sin conexión",
                    hint: "servicio"
                )
                MetricTile(
                    systemImage: "shield.lefthalf.filled",
                    title: "App Group",
                    value: state.device.appGroupActive ? "Activo" : "Inactivo",
                    hint: "sandbox"
                )
            }
        }
    }

    // MARK: - Caché

    private var cacheCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Espacio recuperable")
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Caché y temporales")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                            Text(Formatting.bytes(state.cacheTotalBytes))
                                .font(Typography.numberLarge)
                                .foregroundStyle(Tokens.textPrimary)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "trash")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(Tokens.accentHi)
                    }

                    if state.cacheScanning || state.cacheCleaning {
                        ProgressBar(value: state.cacheCleaning ? state.cacheProgress : 0.5)
                        HStack {
                            Text(state.cacheScanning ? "Escaneando…" : "Liberando…")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                            Spacer()
                            Text(state.cacheCleaning ? Formatting.percent(state.cacheProgress) : "")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                        }
                    }

                    HStack(spacing: 9) {
                        PrimaryButton("Escanear") {
                            state.scanCache()
                        }
                        .disabled(state.cacheScanning || state.cacheCleaning)
                        SecondaryButton("Liberar") {
                            state.cleanCache()
                        }
                        .disabled(state.cacheScanning || state.cacheCleaning || state.cacheTotalBytes <= 0)
                    }

                    Text(state.cacheFreedBytes > 0
                         ? "\(Formatting.bytes(state.cacheFreedBytes)) liberados en esta demo."
                         : "Solo cachés y temporales de esta demo.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Actividad

    private var activityCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Actividad reciente")
            GlassCard(padding: 4) {
                VStack(spacing: 0) {
                    ForEach(Array(state.logs.prefix(4))) { entry in
                        activityRow(entry)
                    }
                }
            }
            Button {
                state.present(.logs)
            } label: {
                Text("Ver todo →")
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.accentHi)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Tokens.minTouch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func activityRow(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(dotColor(for: entry.kind))
                .frame(width: 6, height: 6)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.text)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(Formatting.timestamp(entry.date))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Tokens.textTertiary)
            }
            Spacer(minLength: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private func dotColor(for kind: LogKind) -> Color {
        switch kind {
        case .info: return Tokens.accent
        case .success: return Tokens.success
        case .warning: return Tokens.warning
        }
    }

    // MARK: - Actualización y pie

    @ViewBuilder
    private var updateRow: some View {
        if state.updateInfo.isUpdateAvailable {
            Button {
                state.present(.update)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Tokens.accentHi)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Actualización disponible")
                            .font(Typography.captionStrong)
                            .foregroundStyle(Tokens.textPrimary)
                        Text(state.updateInfo.latestVersion)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                }
                .padding(14)
                .glassCardBackground(cornerRadius: 15)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var footer: some View {
        Text("Prototipo OYE SIRI · datos de ejemplo. No modifica el sistema.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, 2)
    }
}

/// Acción rápida de la rejilla 3x2.
private struct QuickAction: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(Tokens.accentHi)
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(Tokens.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 84)
        .accessibilityLabel(title)
    }
}
