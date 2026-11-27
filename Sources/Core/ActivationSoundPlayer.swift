import AVFoundation
import Foundation
import UIKit

/// Reproduce los sonidos de confirmación de activar/desactivar y refuerza la
/// acción con háptica. Los audios van empaquetados en Resources/Sounds.
final class ActivationSoundPlayer {
    static let shared = ActivationSoundPlayer()

    private var player: AVAudioPlayer?

    private init() {}

    func playActivate(voiceActive: Bool = false) {
        play(resource: "opcion_activada", fileExtension: "mp3", voiceActive: voiceActive)
    }

    func playDeactivate(voiceActive: Bool = false) {
        play(resource: "opcion_desactivada", fileExtension: "wav", voiceActive: voiceActive)
    }

    private func play(resource: String, fileExtension ext: String, voiceActive: Bool) {
        guard let url = bundleURL(resource: resource, ext: ext) else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            if voiceActive {
                try session.setCategory(
                    .playAndRecord,
                    mode: .measurement,
                    options: [.defaultToSpeaker, .mixWithOthers, .allowBluetooth]
                )
            } else {
                try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            }
            try session.setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = 0.95
            player.prepareToPlay()
            self.player = player
            player.play()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    private func bundleURL(resource: String, ext: String) -> URL? {
        Bundle.main.url(forResource: resource, withExtension: ext, subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: resource, withExtension: ext)
    }
}
