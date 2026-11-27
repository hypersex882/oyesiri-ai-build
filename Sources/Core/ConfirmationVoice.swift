import AVFoundation
import Foundation

/// Confirmación hablada de activar/desactivar. Convive con la voz y con el
/// audio de la sesión; se usa después de aplicar los parches, no antes.
final class ConfirmationVoice {
    static let shared = ConfirmationVoice()

    private let synthesizer = AVSpeechSynthesizer()
    private var generation = 0

    private init() {}

    func speak(_ text: String, voiceActive: Bool, after delay: TimeInterval = 0.7) {
        generation += 1
        let current = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.generation == current else { return }
            let session = AVAudioSession.sharedInstance()
            if voiceActive {
                try? session.setCategory(
                    .playAndRecord,
                    mode: .default,
                    options: [.defaultToSpeaker, .mixWithOthers, .allowBluetooth]
                )
            } else {
                try? session.setCategory(
                    .playback,
                    mode: .default,
                    options: [.mixWithOthers]
                )
            }
            try? session.setActive(true)
            self.synthesizer.stopSpeaking(at: .immediate)
            let voice = AVSpeechUtterance(string: text)
            voice.voice = AVSpeechSynthesisVoice(language: "es-ES")
            voice.rate = 0.48
            voice.pitchMultiplier = 0.94
            voice.volume = 1.0
            self.synthesizer.speak(voice)
        }
    }

    func stop() {
        generation += 1
        synthesizer.stopSpeaking(at: .immediate)
    }
}
