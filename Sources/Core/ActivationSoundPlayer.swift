import AudioToolbox
import AVFoundation
import Foundation
import UIKit

/// Confirmación sonora de activar/desactivar. Prueba varias configuraciones de
/// AVAudioSession para convivir con el micrófono; si ninguna reproduce el
/// archivo, usa un sonido de sistema como último recurso y deja el diagnóstico.
final class ActivationSoundPlayer {
    static let shared = ActivationSoundPlayer()

    private var player: AVAudioPlayer?
    private(set) var lastError: String?

    private init() {}

    @discardableResult
    func playActivate(voiceActive: Bool = false) -> String? {
        play(resource: "opcion_activada", fileExtension: "mp3", voiceActive: voiceActive)
    }

    @discardableResult
    func playDeactivate(voiceActive: Bool = false) -> String? {
        play(resource: "opcion_desactivada", fileExtension: "wav", voiceActive: voiceActive)
    }

    private func play(resource: String, fileExtension ext: String, voiceActive: Bool) -> String? {
        lastError = nil
        guard let url = bundleURL(resource: resource, ext: ext) else {
            lastError = "No se encontró Sounds/\(resource).\(ext) en el bundle"
            fallbackSystemSound()
            return lastError
        }

        let session = AVAudioSession.sharedInstance()
        struct Attempt {
            let category: AVAudioSession.Category
            let mode: AVAudioSession.Mode
            let options: AVAudioSession.CategoryOptions
            let speaker: Bool
        }
        var attempts: [Attempt] = []
        if voiceActive {
            attempts.append(
                Attempt(category: .playAndRecord, mode: .default,
                        options: [.defaultToSpeaker, .allowBluetooth], speaker: true)
            )
        }
        attempts.append(
            Attempt(category: .playback, mode: .default, options: [.mixWithOthers], speaker: false)
        )
        attempts.append(
            Attempt(category: .playback, mode: .default, options: [.duckOthers], speaker: false)
        )
        attempts.append(
            Attempt(category: .ambient, mode: .default, options: [.mixWithOthers], speaker: false)
        )

        for attempt in attempts {
            do {
                try session.setCategory(attempt.category, mode: attempt.mode, options: attempt.options)
                try session.setActive(true)
                if attempt.speaker {
                    try? session.overrideOutputAudioPort(.speaker)
                }
                let candidate = try AVAudioPlayer(contentsOf: url)
                candidate.volume = 1.0
                candidate.prepareToPlay()
                self.player = candidate
                if candidate.play() {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    return nil
                }
                lastError = "AVAudioPlayer.play() devolvió false (\(attempt.category.rawValue))"
            } catch {
                lastError = "\(attempt.category.rawValue): \(error.localizedDescription)"
            }
        }

        fallbackSystemSound()
        return lastError
    }

    private func bundleURL(resource: String, ext: String) -> URL? {
        Bundle.main.url(forResource: resource, withExtension: ext, subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: resource, withExtension: ext)
    }

    private func fallbackSystemSound() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        AudioServicesPlaySystemSound(1005)
    }
}
