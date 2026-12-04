import SwiftUI

/// Shell principal: contenido por pestaña, tab bar flotante, toast global y
/// presentación de hojas. No hay `NavigationStack`: la navegación es propia
/// (decisión tomada en 0.10.9 para evitar conflictos de gestos).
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
            AimView()
        case .estado:
            StatsView()
        case .skins:
            SkinsView()
        case .funciones:
            // Las pantallas internas de Funciones se muestran como capa, sin
            // NavigationStack (no hay gesto de arrastre posible).
            FuncionesHubView()
        case .cofing:
            ConfigView()
        }
    }
}
