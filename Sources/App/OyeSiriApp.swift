import SwiftUI

@main
struct OyeSiriApp: App {
    @StateObject private var state: AppState

    init() {
        // Anti-depuración lo antes posible: en Release pide al kernel que mate
        // el proceso si un depurador intenta engancharse con ptrace. En
        // DEBUG/simulador no hace nada (para no romper Xcode/previews/CI).
        SecurityGuard.installAntiDebugger()
        _state = StateObject(wrappedValue: AppState(environment: .mock))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
        }
    }
}
