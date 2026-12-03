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
        .onAppear { PopGestureLock.start() }
        .onChange(of: state.selectedTab) { _, _ in
            // Al cambiar de pestaña SwiftUI reconstruye contenedores: se vuelve
            // a bloquear el gesto de arrastre antes de que el usuario lo use.
            PopGestureLock.lockNow()
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch state.selectedTab {
        case .aim:
            AimView()
        case .holoArm:
            HoloArmView()
        case .funciones:
            // Única pestaña que empuja pantallas (Dispositivo, Diagnóstico…).
            NavigationStack {
                FuncionesHubView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .skins:
            SkinsView()
        case .cofing:
            ConfigView()
        }
    }
}
