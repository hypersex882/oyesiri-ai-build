import SwiftUI

@main
struct OyeSiriApp: App {
    @StateObject private var state: AppState

    init() {
        _state = StateObject(wrappedValue: AppState(environment: .mock))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
        }
    }
}
