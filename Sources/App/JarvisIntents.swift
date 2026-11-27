import AppIntents
import Foundation

/// Puente entre los Atajos/Siri y el AppState que está vivo en segundo plano.
final class JarvisCommandCenter {
    static let shared = JarvisCommandCenter()
    private static let pendingKey = "jarvis.pending.command"

    private weak var appState: AppState?

    private init() {}

    func attach(_ state: AppState) {
        appState = state
        guard let raw = UserDefaults.standard.string(forKey: Self.pendingKey),
              let command = VoiceCommand(rawValue: raw) else { return }
        UserDefaults.standard.removeObject(forKey: Self.pendingKey)
        DispatchQueue.main.async {
            state.performExternalCommand(command)
        }
    }

    func enqueue(_ command: VoiceCommand) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let appState = self.appState {
                appState.performExternalCommand(command)
            } else {
                UserDefaults.standard.set(command.rawValue, forKey: Self.pendingKey)
            }
        }
    }
}

@available(iOS 17.0, *)
struct ActivateJarvisIntent: AppIntent {
    static var title: LocalizedStringResource = "Activar parches en JARVIS"
    static var description = IntentDescription("Aplica los parches preparados de JARVIS sin abrir la app.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        JarvisCommandCenter.shared.enqueue(.activate)
        return .result()
    }
}

@available(iOS 17.0, *)
struct DeactivateJarvisIntent: AppIntent {
    static var title: LocalizedStringResource = "Desactivar parches en JARVIS"
    static var description = IntentDescription("Restaura el juego original de JARVIS sin abrir la app.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        JarvisCommandCenter.shared.enqueue(.deactivate)
        return .result()
    }
}

@available(iOS 17.0, *)
struct JarvisAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ActivateJarvisIntent(),
            phrases: [
                "Activar parches en \(.applicationName)",
                "Activar los parches de \(.applicationName)"
            ],
            shortTitle: "Activar parches",
            systemImageName: "bolt.fill"
        ),
        AppShortcut(
            intent: DeactivateJarvisIntent(),
            phrases: [
                "Desactivar parches en \(.applicationName)",
                "Desactivar los parches de \(.applicationName)"
            ],
            shortTitle: "Desactivar parches",
            systemImageName: "bolt.slash.fill"
        )
    }
}
