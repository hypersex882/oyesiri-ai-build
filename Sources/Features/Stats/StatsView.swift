import SwiftUI

/// Panel **Estadísticas** del jugador vinculado: identidad, rangos, social,
/// clan, mascota, cuenta y estadísticas de carrera. Todo con datos reales de
/// Free Fire (`POST /api/ff/profile` y `/api/ff/stats`).
struct StatsView: View {
    @EnvironmentObject private var state: AppState

    @State private var profile: FFProfile?
    @State private var career: [String: Any]?
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                if let errorText {
                    errorCard(errorText)
                } else if let profile {
                    content(profile)
                } else if isLoading {
                    loadingCard
                } else {
                    introCard
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Tokens.bg)
        .navigationTitle("Estadísticas")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .background(InteractivePopDisabled().frame(width: 0, height: 0))
    }

    // MARK: - Carga

    private func load() async {
        guard let uid = state.ffIdentity?.uid, let session = state.remoteSession else {
            errorText = "Vincula tu cuenta de Free Fire para ver tus estadísticas."
            return
        }
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let fetched = try await StatsService.shared.fetchProfile(
                uid: uid,
                region: state.ffRegion,
                session: session
            )
            profile = fetched
            career = await StatsService.shared.fetchCareerStats(
                uid: uid,
                region: state.ffRegion,
                session: session
            )
        } catch {
            errorText = "No se pudieron cargar las estadísticas. Inténtalo de nuevo."
        }
    }

    // MARK: - Estructura

    private var header: some View {
        ScreenHeader(
            eyebrow: "PERFIL",
            title: "Estadísticas",
            subtitle: "Rendimiento y datos reales de tu cuenta."
        ) {
            Button {
                Task { await load() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 46, height: 46)
                    .background(Tokens.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualizar")
        }
    }

    private var introCard: some View {
        Text("Vincula tu cuenta de Free Fire en Aim para ver aquí tu nivel, rangos, clan y más.")
            .font(Typography.body)
            .foregroundStyle(Tokens.textSecondary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
    }

    private var loadingCard: some View {
        HStack(spacing: 12) {
            ProgressView().tint(Tokens.accentHi)
            Text("Consultando tu perfil…")
                .font(Typography.body)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
    }

    private func errorCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Tokens.warning)
                Text("No disponible")
                    .font(Typography.cardTitle)
                    .foregroundStyle(Tokens.textPrimary)
            }
            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Reintentar") { Task { await load() } }
                .font(Typography.button)
                .foregroundStyle(Tokens.accentHi)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
    }

    @ViewBuilder
    private func content(_ p: FFProfile) -> some View {
        identityCard(p)

        SectionLabel(text: "RANGOS")
        ranksSection(p)

        SectionLabel(text: "SOCIAL")
        socialSection(p)

        if let clan = p.clan, !(clan.name ?? "").isEmpty {
            SectionLabel(text: "CLAN")
            clanSection(clan)
        }

        if let pet = p.pet, (pet.level ?? 0) > 0 {
            SectionLabel(text: "MASCOTA")
            petSection(pet)
        }

        SectionLabel(text: "CUENTA")
        accountSection(p)

        SectionLabel(text: "ESTADÍSTICAS BR")
        careerSection
    }

    // MARK: - Tarjeta de identidad

    private func identityCard(_ p: FFProfile) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Tokens.accentHi, Tokens.accentDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 62, height: 62)
                        .overlay(
                            Circle().strokeBorder(Tokens.accentHi.opacity(0.35), lineWidth: 1)
                        )
                    Text(initials(p.nickname))
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.nickname)
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    HStack(spacing: 6) {
                        Text("NIVEL \(fmt(p.level))")
                            .font(Typography.micro)
                            .kerning(1.1)
                            .foregroundStyle(Tokens.accentHi)
                        Circle().fill(Tokens.textTertiary).frame(width: 3, height: 3)
                        Text("\(fmt(p.exp)) EXP")
                            .font(Typography.micro)
                            .kerning(1.1)
                            .foregroundStyle(Tokens.textTertiary)
                    }
                    if let region = p.accountRegion, !region.isEmpty {
                        Text("REGIÓN \(region) · ID \(p.avatarId ?? "—")")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textTertiary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                chip("CUENTA \(accountAge(p.createdAt))", tint: Tokens.warning)
                if p.elitePass == true { chip("PASE ÉLITE", tint: Tokens.success) }
                if p.awakened == true { chip("DESPERTADO", tint: Tokens.accentHi) }
                if (p.primeLevel ?? 0) > 0 { chip("PRIME \(fmt(p.primeLevel))", tint: Tokens.warning) }
                Spacer(minLength: 0)
            }

            Divider().overlay(Tokens.accentHi.opacity(0.18))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                quickMetric("BR", value: p.rank ?? 0, suffix: "pts \(fmt(p.rankingPoints))", icon: "scope", tint: Tokens.accentHi)
                quickMetric("CLASH", value: p.csRank ?? 0, suffix: "pts \(fmt(p.csRankingPoints))", icon: "person.3.fill", tint: Tokens.warning)
                quickMetric("ME GUSTA", value: p.liked ?? 0, suffix: "likes", icon: "heart.fill", tint: Tokens.danger)
                quickMetric("INSIGNIAS", value: p.badgeCount ?? 0, suffix: "badges", icon: "rosette", tint: Tokens.success)
            }

            HStack(spacing: 12) {
                miniMetric(label: "ÚLTIMO ACCESO", value: shortDate(p.lastLoginAt))
                miniMetric(label: "VERSIÓN", value: p.releaseVersion ?? "—")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Tokens.accentDeep.opacity(0.42), Tokens.surface, Tokens.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(Tokens.accentHi.opacity(0.22), lineWidth: 1)
        )
        .shadow(color: Tokens.accentDeep.opacity(0.28), radius: 18, y: 10)
    }

    private func quickMetric(_ label: String, value: Int, suffix: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(Typography.micro)
                    .kerning(1.0)
                    .foregroundStyle(Tokens.textTertiary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value > 0 ? fmt(value) : "—")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(suffix)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.bgElevated.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Tokens.stroke.opacity(0.8), lineWidth: 1)
        )
    }

    private func initials(_ nickname: String) -> String {
        let parts = nickname
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
            .filter { !$0.isEmpty }
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty { return "FF" }
        return String(letters).uppercased()
    }

    // MARK: - Rangos

    private func ranksSection(_ p: FFProfile) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                rankCard(
                    title: "BATTLE ROYALE",
                    rank: p.rank ?? 0,
                    points: p.rankingPoints ?? 0,
                    icon: "scope",
                    tint: Tokens.accentHi
                )
                rankCard(
                    title: "CLASH SQUAD",
                    rank: p.csRank ?? 0,
                    points: p.csRankingPoints ?? 0,
                    icon: "person.3.fill",
                    tint: Tokens.warning
                )
            }
            card {
                statRow("Máximo BR", fmt(p.maxRank), icon: "arrow.up.right")
                statRow("Pico BR", p.peakRankPos.map { "#\($0)" } ?? "—", icon: "crown.fill")
                statRow("Máximo CS", fmt(p.csMaxRank), icon: "arrow.up.right")
                statRow("Temporada", fmt(p.seasonId), icon: "calendar")
            }
        }
    }

    private func rankCard(title: String, rank: Int, points: Int, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(Typography.micro)
                    .kerning(1.1)
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text(rank > 0 ? "#\(fmt(rank))" : "—")
                .font(Typography.numberLarge)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("\(fmt(points)) pts")
                .font(Typography.captionStrong)
                .foregroundStyle(tint)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Social

    private func socialSection(_ p: FFProfile) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                metricTile(value: fmt(p.liked), label: "ME GUSTA", icon: "heart.fill", tint: Tokens.danger)
                metricTile(value: fmt(p.badgeCount), label: "INSIGNIAS", icon: "rosette", tint: Tokens.warning)
            }
            card {
                if let social = p.social {
                    statRow("Género", pretty(social.gender), icon: "person.fill")
                    statRow("Idioma", pretty(social.language), icon: "globe")
                    statRow("Actividad", pretty(social.active), icon: "moon.stars.fill")
                    statRow("Modo preferido", pretty(social.mode), icon: "gamecontroller.fill")
                    if let signature = social.signature, !signature.isEmpty {
                        Divider().overlay(Tokens.separator)
                        Text(signature)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    statRow("Me gusta", fmt(p.liked), icon: "heart.fill")
                    statRow("Insignias", fmt(p.badgeCount), icon: "rosette")
                }
            }
        }
    }

    // MARK: - Clan

    private func clanSection(_ clan: FFClanProfile) -> some View {
        card {
            statRow("Nombre", clan.name ?? "—", icon: "shield.lefthalf.filled")
            statRow("Nivel", fmt(clan.level), icon: "chevron.up.circle.fill")
            statRow("Miembros", "\(fmt(clan.members))/\(fmt(clan.capacity))", icon: "person.3.fill")
            statRow("Capitán", clan.captainNick ?? "—", icon: "crown.fill")
            statRow("ID del clan", clan.id ?? "—", icon: "number")
        }
    }

    // MARK: - Mascota

    private func petSection(_ pet: FFPetProfile) -> some View {
        card {
            statRow("Nivel", fmt(pet.level), icon: "pawprint.fill")
            statRow("Experiencia", fmt(pet.exp), icon: "sparkles")
            statRow("Skin", fmt(pet.skinId), icon: "paintpalette.fill")
            statRow("Habilidad", fmt(pet.skillId), icon: "bolt.fill")
        }
    }

    // MARK: - Cuenta

    private func accountSection(_ p: FFProfile) -> some View {
        card {
            statRow("Crédito de conducta", fmt(p.creditScore), icon: "checkmark.seal.fill")
            statRow("Coste en diamantes", fmt(p.diamondCost), icon: "diamond.fill")
            statRow("Prendas equipadas", fmt(p.itemCount), icon: "tshirt.fill")
            statRow("Habilidades", fmt((p.skills ?? []).count), icon: "bolt.fill")
            statRow("Skins de arma", fmt((p.weaponSkins ?? []).count), icon: "scope")
            statRow("Banner", fmt(p.bannerId), icon: "flag.fill")
            statRow("Head pic", fmt(p.headPic), icon: "person.crop.circle")
            statRow("Título", fmt(p.title), icon: "textformat")
            statRow("Cuenta creada", fullDate(p.createdAt), icon: "calendar")
        }
    }

    // MARK: - Estadísticas de carrera

    @ViewBuilder
    private var careerSection: some View {
        if let career, !career.isEmpty {
            let modes = career.filter { $0.value is [String: Any] }
            if modes.isEmpty {
                careerCard("Datos de carrera", metrics: career)
            } else {
                VStack(spacing: 12) {
                    ForEach(modes.keys.sorted(), id: \.self) { key in
                        if let metrics = modes[key] as? [String: Any] {
                            careerCard(careerTitle(key), metrics: metrics)
                        }
                    }
                }
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.warning)
                Text("Las estadísticas de carrera no están incluidas en el plan actual de la API de Free Fire. El resto del perfil sí son datos reales.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tokens.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Tokens.warning.opacity(0.22), lineWidth: 1)
            )
        }
    }

    private func careerCard(_ title: String, metrics: [String: Any]) -> some View {
        card {
            Text(title.uppercased())
                .font(Typography.micro)
                .kerning(1.2)
                .foregroundStyle(Tokens.accentHi)
            ForEach(metrics.keys.sorted().prefix(10), id: \.self) { key in
                if let value = metrics[key], !(value is [String: Any]) {
                    statRow(prettyKey(key), prettyValue(value), icon: "chart.bar.fill")
                }
            }
        }
    }

    private func careerTitle(_ key: String) -> String {
        let cleaned = key.replacingOccurrences(of: "brCareer_", with: "")
        return cleaned.isEmpty ? key : cleaned.capitalized
    }

    // MARK: - Componentes

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private func statRow(_ label: String, _ value: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
                .frame(width: 18)
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func metricTile(value: String, label: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(Typography.micro)
                    .kerning(1.0)
                    .foregroundStyle(Tokens.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text(value)
                .font(Typography.numberMedium)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func miniMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(Typography.micro)
                .kerning(1.0)
                .foregroundStyle(Tokens.textTertiary)
            Text(value)
                .font(Typography.captionStrong)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chip(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(Typography.micro)
            .kerning(0.8)
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(tint.opacity(0.28), lineWidth: 1))
    }

    // MARK: - Formato

    private func fmt(_ value: Int?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.grouping(.automatic))
    }

    private func pretty(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "—" }
        return raw.replacingOccurrences(of: "_", with: " ").capitalized
    }

    private func prettyKey(_ key: String) -> String {
        key.replacingOccurrences(of: "_", with: " ").capitalized
    }

    private func prettyValue(_ value: Any) -> String {
        if let number = value as? NSNumber { return fmt(number.intValue) }
        return String(describing: value)
    }

    private func fullDate(_ unix: Int?) -> String {
        guard let unix, unix > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: TimeInterval(unix))
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private func shortDate(_ unix: Int?) -> String {
        guard let unix, unix > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: TimeInterval(unix))
        return date.formatted(date: .numeric, time: .shortened)
    }

    private func accountAge(_ unix: Int?) -> String {
        guard let unix, unix > 0 else { return "—" }
        let years = max(0, Calendar.current.dateComponents([.year], from: Date(timeIntervalSince1970: TimeInterval(unix)), to: Date()).year ?? 0)
        if years >= 1 { return "\(years) AÑO\(years == 1 ? "" : "S")" }
        let months = max(1, Calendar.current.dateComponents([.month], from: Date(timeIntervalSince1970: TimeInterval(unix)), to: Date()).month ?? 1)
        return "\(months) MES\(months == 1 ? "" : "ES")"
    }
}
