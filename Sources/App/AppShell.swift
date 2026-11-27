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
        case .home:
            NavigationStack {
                HomeView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .files:
            NavigationStack {
                FilesView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .patches:
            NavigationStack {
                PatchesView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .wallpapers:
            NavigationStack {
                WallpapersView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .settings:
            NavigationStack {
                SettingsView()
                    .toolbar(.hidden, for: .navigationBar)
            }
        }
    }
}
