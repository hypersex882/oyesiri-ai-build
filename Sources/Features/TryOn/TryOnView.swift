import SwiftUI

/// **Probador virtual**: elige prendas del catálogo real y míralas puestas en tu
/// avatar antes de comprarlas/equiparlas.
struct TryOnView: View {
    @EnvironmentObject private var state: AppState

    private struct TryOnSlot: Identifiable {
        let id: String
        let label: String
    }

    private let slots: [TryOnSlot] = [
        TryOnSlot(id: "top", label: "Torso"),
        TryOnSlot(id: "bottom", label: "Piernas"),
        TryOnSlot(id: "feet", label: "Zapatos"),
        TryOnSlot(id: "head", label: "Cabeza"),
    ]

    @State private var activeSlot = "top"
    @State private var items: [String: [TryOnItem]] = [:]
    @State private var selected: [String: TryOnItem] = [:]
    @State private var previewURL: URL?
    @State private var previewRevision = 0
    @State private var isLoadingCatalog = false
    @State private var isAssembling = false
    @State private var errorText: String?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                previewCard
                if let errorText { errorCard(errorText) }
                slotPicker
                selectedSummary
                SectionLabel(text: "CATÁLOGO")
                catalogList
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Tokens.bg)
        .navigationTitle("Probador")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadCatalogIfNeeded(activeSlot) }
        .onChange(of: activeSlot) { _, newValue in
            Task { await loadCatalogIfNeeded(newValue) }
        }
        .background(InteractivePopDisabled().frame(width: 0, height: 0))
    }

    // MARK: - Encabezado

    private var header: some View {
        ScreenHeader(
            eyebrow: "PROBADOR",
            title: "Probador virtual",
            subtitle: "Prueba cualquier prenda del catálogo en tu avatar."
        ) {
            Button {
                Task { await probe() }
            } label: {
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 46, height: 46)
                    .background(Tokens.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Probar selección")
        }
    }

    // MARK: - Preview

    private var previewCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .fill(Tokens.bgElevated)
            AimPreview3DView(
                aim: .none,
                tracker: nil,
                characterURL: previewURL,
                characterRevision: previewRevision,
                onLoadFailure: { _ in
                    errorText = "No se pudo cargar la prueba 3D."
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
            if isAssembling {
                ZStack {
                    Color.black.opacity(0.35)
                    VStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text("Ensamblando…")
                            .font(Typography.captionStrong)
                            .foregroundStyle(.white)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
            }
        }
        .frame(height: 380)
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    // MARK: - Selector de slot

    private var slotPicker: some View {
        HStack(spacing: 8) {
            ForEach(slots, id: \.id) { slot in
                Button {
                    activeSlot = slot.id
                } label: {
                    Text(slot.label)
                        .font(Typography.captionStrong)
                        .foregroundStyle(activeSlot == slot.id ? Tokens.textPrimary : Tokens.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            activeSlot == slot.id ? Tokens.accent.opacity(0.20) : Tokens.surface,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                activeSlot == slot.id ? Tokens.accentHi.opacity(0.55) : Tokens.stroke,
                                lineWidth: 1
                            )
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Selección

    private var selectedSummary: some View {
        HStack(spacing: 8) {
            if selected.isEmpty {
                Text("Ninguna prenda elegida")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
            } else {
                ForEach(slots.filter { selected[$0.id] != nil }, id: \.id) { slot in
                    if let item = selected[slot.id] {
                        Text("\(slot.label): \(item.name)")
                            .font(Typography.micro)
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .foregroundStyle(Tokens.accentHi)
                            .background(Tokens.accent.opacity(0.12), in: Capsule())
                    }
                }
            }
            Spacer(minLength: 0)
            Button {
                Task { await probe() }
            } label: {
                Text("Probar")
                    .font(Typography.captionStrong)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Tokens.accentGradient, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selected.isEmpty || isAssembling)
            .opacity(selected.isEmpty ? 0.45 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Catálogo

    private var catalogList: some View {
        VStack(spacing: 8) {
            if isLoadingCatalog && items[activeSlot] == nil {
                HStack(spacing: 10) {
                    ProgressView().tint(Tokens.accentHi)
                    Text("Cargando catálogo…")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(14)
            } else if let list = items[activeSlot], !list.isEmpty {
                ForEach(list) { item in
                    itemRow(item)
                }
            } else {
                Text("No hay prendas en esta categoría.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func itemRow(_ item: TryOnItem) -> some View {
        let isOn = selected[item.slot]?.id == item.id
        return Button {
            if isOn {
                selected[item.slot] = nil
            } else {
                selected[item.slot] = item
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isOn ? Tokens.success : Tokens.textTertiary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(Typography.rowTitle)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                    Text("\(item.id) · \(slotLabel(item.slot))")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(
                isOn ? Tokens.success.opacity(0.08) : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isOn ? Tokens.success.opacity(0.35) : Tokens.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func slotLabel(_ slot: String) -> String {
        switch slot {
        case "top": return "Torso"
        case "bottom": return "Piernas"
        case "feet": return "Zapatos"
        case "head": return "Cabeza"
        default: return slot.capitalized
        }
    }

    // MARK: - Acciones

    private func loadCatalogIfNeeded(_ slot: String) async {
        if items[slot] != nil { return }
        guard let session = state.remoteSession else {
            errorText = "Inicia sesión para usar el probador."
            return
        }
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }
        do {
            let list = try await TryOnService.shared.catalog(slot: slot, session: session)
            items[slot] = list
            errorText = nil
        } catch {
            errorText = "No se pudo cargar el catálogo."
        }
    }

    private func probe() async {
        guard state.ffIdentity != nil, let session = state.remoteSession else {
            errorText = "Vincula tu cuenta de Free Fire para probar prendas."
            return
        }
        guard !selected.isEmpty else { return }
        isAssembling = true
        errorText = nil
        defer { isAssembling = false }
        do {
            let clothes = selected.values.map(\.id)
            let result = try await TryOnService.shared.assemble(
                avatarId: nil,
                clothes: clothes,
                session: session
            )
            let url = try await TryOnService.shared.downloadGLB(result: result, session: session)
            previewURL = url
            previewRevision += 1
        } catch {
            errorText = "No se pudo probar esa combinación."
        }
    }

    private func errorCard(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Tokens.warning)
            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Tokens.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
