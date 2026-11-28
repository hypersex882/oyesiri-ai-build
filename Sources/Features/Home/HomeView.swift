import SwiftUI
import UIKit

/// Home / Command Center: resumen del sistema, accesos rápidos y actividad.
struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showStatusCenter = false
    @State private var showHoloPJ = false
    @State private var skinSelection: [String: Int] = SkinSelectionStore.load()
    @AppStorage("jarvis.skin.texture.v1") private var selectedTextureID = ""

    private var license: RemoteLicense? { state.remoteSession?.license }
    private var licenseActive: Bool { license?.isActive ?? false }
    private var sessionActive: Bool {
        guard let session = state.remoteSession else { return false }
        return !session.isExpired
    }

    private var selectedTexture: SkinTexture? {
        SkinTextureCatalog.all.first { $0.id == selectedTextureID }
    }

    private var selectedSkinCount: Int {
        SkinCatalog.categories.filter { category in
            !SkinCatalog.selectedOption(in: category, selection: skinSelection).isDefault
        }.count
    }

    private var statusTitle: String {
        if state.securityWarning != nil { return "Revisión requerida" }
        if !sessionActive { return "Sin sesión" }
        if !licenseActive { return "Licencia expirada" }
        return "Sistema operativo"
    }

    private var statusSubtitle: String {
        if let warning = state.securityWarning { return warning }
        if !sessionActive { return "Inicia sesión para activar el panel." }
        if let license {
            return "\(license.plan.uppercased()) · vence en \(license.remainingText)"
        }
        return "Sesión verificada · licencia activa"
    }

    private var statusHealthy: Bool {
        state.securityWarning == nil && sessionActive && licenseActive
    }

    private var statusTint: Color {
        if state.securityWarning != nil { return Tokens.warning }
        if !sessionActive { return Tokens.danger }
        return AimEnterprise.green
    }

    private var selectedAimLabel: String {
        state.selectedAim == .none ? "Sin AIM seleccionado" : L10n.t(state.selectedAim.title, state.language)
    }

    private var holoLabel: String {
        state.holoEnabled ? state.selectedHoloArt.title : "Sin holograma"
    }

    private var updateAvailable: Bool {
        state.requiredUpdate != nil || state.availableUpdate != nil || state.updateInfo.isUpdateAvailable
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    statusCard
                    quickActions
                    focusCards
                    comingSoonRow
                    activityCard
                    if updateAvailable {
                        updateCard
                    }
                    footer
                }
                .padding(.horizontal, Tokens.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 108)
            }
        }
        .sheet(isPresented: $showStatusCenter) {
            StatusCenterSheet()
                .environmentObject(state)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showHoloPJ) {
            ZStack {
                SheetBackground()
                ComingSoonView(title: "Holo PJ", systemImage: "figure.stand")
                    .environmentObject(state)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .task {
            skinSelection = SkinSelectionStore.load()
        }
        .tint(Tokens.accent)
    }

    // MARK: - Header

    private var header: some View {
        ScreenHeader(
            eyebrow: "COMMAND CENTER",
            title: "JARVIS",
            subtitle: "Resumen del sistema y accesos rápidos.",
            tint: AimEnterprise.green
        ) {
            Button {
                showStatusCenter = true
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusTint)
                        .frame(width: 6, height: 6)
                        .shadow(color: statusTint.opacity(0.8), radius: 4)
                    Text(statusHealthy ? "ONLINE" : "REVISAR")
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                        .kerning(0.8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 7, weight: .bold))
                        .opacity(0.7)
                }
                .foregroundStyle(statusTint)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(statusTint.opacity(0.10), in: Capsule())
                .overlay(Capsule().strokeBorder(statusTint.opacity(0.30), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Abrir estado del sistema")
        }
    }

    // MARK: - Estado

    private var statusCard: some View {
        Button {
            showStatusCenter = true
        } label: {
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(statusTint.opacity(0.12))
                                .frame(width: 44, height: 44)
                            Image(systemName: state.securityWarning != nil ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(statusTint)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ESTADO DEL SISTEMA")
                                .font(Typography.micro)
                                .kerning(1.2)
                                .foregroundStyle(Tokens.textTertiary)
                            Text(statusTitle)
                                .font(Typography.cardTitle)
                                .foregroundStyle(Tokens.textPrimary)
                            Text(statusSubtitle)
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Tokens.textTertiary)
                    }

                    HStack(spacing: 0) {
                        statusMetric("LICENCIA", licenseActive ? "ACTIVA" : "—", ok: licenseActive)
                        divider
                        statusMetric("SESIÓN", sessionActive ? "ACTIVA" : "—", ok: sessionActive)
                        divider
                        statusMetric("VERSIÓN", AppVersion.marketing, ok: !updateAvailable)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func statusMetric(_ label: String, _ value: String, ok: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                .kerning(0.8)
                .foregroundStyle(Tokens.textTertiary)
            HStack(spacing: 4) {
                Circle()
                    .fill(ok ? Tokens.success : Tokens.warning)
                    .frame(width: 4, height: 4)
                Text(value)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Tokens.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(width: 1, height: 24)
            .padding(.horizontal, 8)
    }

    // MARK: - Accesos rápidos

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "Accesos rápidos")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                quickAction(
                    title: "Aim",
                    subtitle: selectedAimLabel,
                    icon: "viewfinder",
                    tint: AimEnterprise.green,
                    tab: .aim
                )
                quickAction(
                    title: "Holo Arma",
                    subtitle: holoLabel,
                    icon: "target",
                    tint: Tokens.accentHi,
                    tab: .holoArm
                )
                quickAction(
                    title: "Skins",
                    subtitle: "\(selectedSkinCount) cambios · \(SkinCatalog.categories.count) categorías",
                    icon: "tshirt.fill",
                    tint: AimEnterprise.teal,
                    tab: .skins
                )
                quickAction(
                    title: "Config",
                    subtitle: "Licencia · dispositivo · tema",
                    icon: "gearshape.fill",
                    tint: Tokens.textSecondary,
                    tab: .cofing
                )
            }
        }
    }

    private func quickAction(title: String, subtitle: String, icon: String, tint: Color, tab: AppTab) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                state.selectedTab = tab
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Typography.cardTitle)
                        .foregroundStyle(Tokens.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .glassCardBackground(cornerRadius: 16)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Focus cards

    private var focusCards: some View {
        HStack(spacing: 10) {
            Button {
                state.selectedTab = .aim
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "viewfinder")
                            .foregroundStyle(AimEnterprise.greenHi)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Tokens.textTertiary)
                    }
                    Text("AIM")
                        .font(Typography.micro)
                        .kerning(1.2)
                        .foregroundStyle(Tokens.textTertiary)
                    Text(selectedAimLabel)
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    LinearGradient(
                        colors: [AimEnterprise.green.opacity(0.13), Tokens.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(AimEnterprise.green.opacity(0.20), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button {
                state.selectedTab = .skins
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "tshirt.fill")
                            .foregroundStyle(AimEnterprise.teal)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Tokens.textTertiary)
                    }
                    Text("SKINS")
                        .font(Typography.micro)
                        .kerning(1.2)
                        .foregroundStyle(Tokens.textTertiary)
                    Text(selectedTexture?.title ?? (selectedSkinCount == 0 ? "Apariencia por defecto" : "\(selectedSkinCount) cambios"))
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    LinearGradient(
                        colors: [AimEnterprise.teal.opacity(0.12), Tokens.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(AimEnterprise.teal.opacity(0.20), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var comingSoonRow: some View {
        Button {
            showHoloPJ = true
        } label: {
            HStack(spacing: 11) {
                Image(systemName: "figure.stand")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Holo PJ")
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textPrimary)
                    Text("Módulo en preparación")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                }
                Spacer()
                Text("PRÓXIMAMENTE")
                    .font(.system(size: 7.5, weight: .heavy, design: .monospaced))
                    .kerning(0.7)
                    .foregroundStyle(Tokens.textTertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Tokens.surface, in: Capsule())
            }
            .padding(12)
            .glassCardBackground(cornerRadius: 14)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actividad

    private var activityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "Actividad reciente")
                Spacer()
                Button {
                    state.present(.logs)
                } label: {
                    Text("Ver todo")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                }
                .buttonStyle(.plain)
            }

            GlassCard(padding: 12) {
                VStack(spacing: 0) {
                    let entries = Array(state.logs.suffix(4).reversed())
                    if entries.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "clock")
                                .foregroundStyle(Tokens.textTertiary)
                            Text("Sin actividad todavía.")
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textTertiary)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: entry.kind.systemImage)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(logTint(entry.kind))
                                    .frame(width: 16)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.text)
                                        .font(Typography.caption)
                                        .foregroundStyle(Tokens.textSecondary)
                                        .lineLimit(2)
                                    Text(entry.date, format: .dateTime.hour().minute())
                                        .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(Tokens.textTertiary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 6)
                            if index < entries.count - 1 {
                                Rectangle()
                                    .fill(Tokens.separator)
                                    .frame(height: 0.5)
                            }
                        }
                    }
                }
            }
        }
    }

    private func logTint(_ kind: LogKind) -> Color {
        switch kind {
        case .info: return Tokens.textTertiary
        case .success: return Tokens.success
        case .warning: return Tokens.warning
        }
    }

    // MARK: - Update

    private var updateCard: some View {
        Button {
            state.present(.update)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
                    .frame(width: 34, height: 34)
                    .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.requiredUpdate != nil ? "Actualización requerida" : "Actualización disponible")
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textPrimary)
                    Text(state.availableUpdate?.latestLabel ?? state.updateInfo.latestVersion)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Tokens.textTertiary)
            }
            .padding(12)
            .glassCardBackground(cornerRadius: 14)
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 10, weight: .semibold))
            Text("JARVIS · Command Center")
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
        }
        .foregroundStyle(Tokens.textTertiary)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 4)
    }
}

// MARK: - Status Center

private struct StatusCenterSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        formatter.dateFormat = "dd MMM yyyy · HH:mm"
        return formatter
    }()

    private var license: RemoteLicense? { state.remoteSession?.license }
    private var licenseActive: Bool { license?.isActive ?? false }

    private var expiryText: String {
        guard let date = license?.expiresDate else { return "—" }
        return Self.dateFormatter.string(from: date)
    }

    private var udidText: String {
        guard let udid = state.remoteSession?.udid, !udid.isEmpty else { return "—" }
        if udid.count <= 12 { return udid }
        return String(udid.prefix(8)) + "…" + String(udid.suffix(4))
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(
                        eyebrow: "STATUS CENTER",
                        title: "Estado del sistema",
                        subtitle: "Licencia, sesión, dispositivo y seguridad.",
                        tint: AimEnterprise.green
                    ) {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Tokens.textSecondary)
                                .frame(width: 40, height: 40)
                                .background(Tokens.surface, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    statusBanner
                    licenseCard
                    sessionCard
                    deviceCard
                    securityCard
                    updateCard
                    privacyNote
                }
                .padding(.horizontal, Tokens.screenPadding)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
        }
        .tint(Tokens.accent)
    }

    private var statusBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(bannerTint.opacity(0.14))
                    .frame(width: 46, height: 46)
                Image(systemName: bannerIcon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(bannerTint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(bannerTitle)
                    .font(Typography.cardTitle)
                    .foregroundStyle(Tokens.textPrimary)
                Text(bannerSubtitle)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCardBackground(cornerRadius: 16)
    }

    private var bannerIcon: String {
        state.securityWarning != nil ? "exclamationmark.shield.fill" : "checkmark.shield.fill"
    }

    private var bannerTint: Color {
        state.securityWarning != nil ? Tokens.warning : AimEnterprise.green
    }

    private var bannerTitle: String {
        state.securityWarning != nil ? "Revisión requerida" : "Sistema protegido"
    }

    private var bannerSubtitle: String {
        if let warning = state.securityWarning { return warning }
        return "Sesión y dispositivo verificados para esta instalación."
    }

    private var licenseCard: some View {
        statusSection(title: "LICENCIA", icon: "key.horizontal.fill", tint: AimEnterprise.green) {
            infoRow("Estado", licenseActive ? "Activa" : (state.remoteSession == nil ? "Sin sesión" : "Expirada"), valueTint: licenseActive ? Tokens.success : Tokens.warning)
            infoRow("Clave", license?.keyMasked ?? "—", mono: true)
            infoRow("Plan", license?.plan ?? "—")
            infoRow("Activada", license?.activatedAt.map { Self.dateFormatter.string(from: Date(timeIntervalSince1970: $0)) } ?? "—")
            infoRow("Expira", expiryText)
            infoRow("Restante", license?.remainingText ?? "—")
        }
    }

    private var sessionCard: some View {
        statusSection(title: "SESIÓN", icon: "person.crop.circle", tint: AimEnterprise.teal) {
            infoRow("Cuenta", state.remoteSession?.name ?? "—")
            infoRow("Rol", state.remoteSession?.role.uppercased() ?? "—", mono: true)
            infoRow("UDID", udidText, mono: true)
            infoRow("Estudio", state.studioSessionAvailable ? "Conectado" : "No disponible")
            infoRow("Clave del dispositivo", state.remoteSession?.deviceKeyBound == true ? "Vinculada" : "Pendiente")
        }
    }

    private var deviceCard: some View {
        statusSection(title: "DISPOSITIVO", icon: "iphone", tint: Tokens.textSecondary) {
            infoRow("Modelo", state.device.model)
            infoRow("Sistema", state.device.systemName)
            infoRow("App", "\(AppVersion.marketing) (\(AppVersion.build))", mono: true)
            infoRow("Canal", "Estable")
        }
    }

    private var securityCard: some View {
        statusSection(title: "SEGURIDAD", icon: "lock.shield.fill", tint: AimEnterprise.green) {
            infoRow("Protección", state.securityWarning == nil ? "Sin alertas" : "Revisar", valueTint: state.securityWarning == nil ? Tokens.success : Tokens.warning)
            infoRow("Manifiesto", state.manifestChecked ? "Verificado" : "Pendiente")
            infoRow("Sesión", state.remoteSession != nil ? "Cifrada TLS" : "Sin sesión")
        }
    }

    private var updateCard: some View {
        statusSection(title: "ACTUALIZACIÓN", icon: "arrow.triangle.2.circlepath", tint: Tokens.accentHi) {
            infoRow("Instalada", "\(AppVersion.marketing) (\(AppVersion.build))", mono: true)
            infoRow("Disponible", state.availableUpdate?.latestLabel ?? state.updateInfo.latestVersion, mono: true)
            infoRow("Estado", state.requiredUpdate != nil ? "Requerida" : (state.availableUpdate != nil ? "Disponible" : "Al día"))
        }
    }

    private var privacyNote: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
                .padding(.top, 1)
            Text("La clave y el UDID se muestran enmascarados. Esta pantalla no escribe en otros dispositivos.")
                .font(Typography.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Tokens.textTertiary)
        .padding(.top, 2)
    }

    private func statusSection<Content: View>(
        title: String,
        icon: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(Typography.micro)
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)
            }
            GlassCard(padding: 12) {
                VStack(spacing: 0) {
                    content()
                }
            }
        }
    }

    private func infoRow(
        _ label: String,
        _ value: String,
        mono: Bool = false,
        valueTint: Color = Tokens.textPrimary
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.system(size: 10, weight: .heavy))
                .kerning(0.5)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(mono ? .system(size: 10.5, weight: .semibold, design: .monospaced) : .system(size: 11.5, weight: .semibold))
                .foregroundStyle(valueTint)
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 6)
    }
}
