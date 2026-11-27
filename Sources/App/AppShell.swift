import SwiftUI

/// Shell principal: una NavigationStack por pestaña, tab bar flotante,
/// toast global y presentación de hojas.
struct AppShell: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            AppBackground()
            tabContent
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(selection: $state.selectedTab)
        }
        .overlay(alignment: .bottom) {
            if let toast = state.toast {
                ToastPill(message: toast)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 88)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: state.toast?.id)
        .sheet(item: $state.activeSheet) { sheet in
            SheetHost(sheet: sheet)
                .environmentObject(state)
        }
        .tint(Tokens.accent)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch state.selectedTab {
        case .aim:
            NavigationStack {
                AimView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .holoArm:
            NavigationStack {
                PlaceholderTabView(
                    title: "Holo ARM",
                    subtitle: "Brazos holográficos: pronto podrás previsualizar y aplicar tus holo arms.",
                    systemImage: "shield.lefthalf.filled"
                )
                .toolbar(.hidden, for: .navigationBar)
            }
        case .holoPj:
            NavigationStack {
                PlaceholderTabView(
                    title: "Holo PJ",
                    subtitle: "Personaje completo: aquí irá el catálogo HOLO PJ.",
                    systemImage: "figure.stand"
                )
                .toolbar(.hidden, for: .navigationBar)
            }
        case .skins:
            NavigationStack {
                PlaceholderTabView(
                    title: "Skins",
                    subtitle: "Catálogo de skins y paquetes: aquí irá el contenido.",
                    systemImage: "tshirt.fill"
                )
                .toolbar(.hidden, for: .navigationBar)
            }
        case .cofing:
            NavigationStack {
                PlaceholderTabView(
                    title: "Cofing",
                    subtitle: "Configuración del producto: aquí irá el relleno de esta pestaña.",
                    systemImage: "slider.horizontal.3"
                )
                .toolbar(.hidden, for: .navigationBar)
            }
        }
    }
}
