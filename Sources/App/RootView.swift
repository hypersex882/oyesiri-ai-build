import SwiftUI

/// Raíz: login a pantalla completa o shell con pestañas.
struct RootView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if state.isLoggedIn {
                AppShell()
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(state.themeMode.colorScheme)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: state.isLoggedIn)
        .tint(Tokens.accent)
    }
}
