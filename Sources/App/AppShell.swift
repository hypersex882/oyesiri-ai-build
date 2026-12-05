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

            // 0.10.26: Funciones como capa propia (sin fullScreenCover ni
            // NavigationStack) para que no haya gesto de presentación que
            // arrastre la pantalla de lado a lado.
            if state.showFunciones {
                // 0.10.27: una sola barra. Si hay una pantalla interna abierta,
                // el título cambia y «Atrás» vuelve al hub; si no, cierra.
                FuncionesDetailContainer(
                    title: state.funcionesRoute?.title ?? "Funciones",
                    onClose: {
                        let goingBack = state.funcionesRoute != nil
                        if reduceMotion {
                            if goingBack { state.funcionesRoute = nil } else { state.showFunciones = false }
                        } else {
                            withAnimation(.easeOut(duration: 0.22)) {
                                if goingBack { state.funcionesRoute = nil } else { state.showFunciones = false }
                            }
                        }
                    }
                ) {
                    FuncionesHubView()
                        .environmentObject(state)
                }
                .environmentObject(state)
                .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                .zIndex(20)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.26), value: state.showFunciones)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !state.showFunciones {
                FloatingTabBar(selection: $state.selectedTab)
            }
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
        case .esp:
            // 0.10.23: la pestaña ESP ocupa el hueco de Funciones. Las
            // herramientas de mantenimiento viven ahora en Config → Herramientas.
            ESPView()
        case .cofing:
            ConfigView()
        }
    }
}
