import SwiftUI

@main
struct OyeSiriApp: App {
    @StateObject private var state = AppState(environment: .mock)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
        }
    }
}
