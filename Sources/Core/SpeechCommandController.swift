import AVFoundation
import Foundation
import Speech

/// Reconocimiento de voz en la app para los comandos «activar» y «desactivar».
/// Solo escucha mientras OYE SIRI está en primer plano (iOS no permite micrófono
/// continuo en segundo plano).
final class SpeechCommandController: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var statusMessage: String?
    @Published private(set) var lastCommand: String?

    private var recognizer: SFSpeechRecognizer?
    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var lastCommandDate = Date.distantPast
    private var handler: ((VoiceCommand) -> Void)?

    init() {
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    }

    // MARK: - Permisos

    func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        guard speech else { return false }
        let mic = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        return mic
    }

    // MARK: - Escucha

    func start(handler: @escaping (VoiceCommand) -> Void) {
        guard !isListening else { return }
        self.handler = handler
        guard let recognizer, recognizer.isAvailable else {
            statusMessage = "Reconocimiento de voz no disponible en este dispositivo."
            return
        }
        do {
            let audio = AVAudioEngine()
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers, .allowBluetooth])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = true
            }
            self.request = request

            let input = audio.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            audio.prepare()
            try audio.start()
            audioEngine = audio

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                guard let self else { return }
                if let result {
                    self.inspect(result.bestTranscription.formattedString)
                }
                if let error {
                    self.stop(message: "Micrófono detenido: \(error.localizedDescription)")
                }
            }
            isListening = true
            statusMessage = "Escuchando… di «activar» o «desactivar»"
        } catch {
            stop(message: "No se pudo iniciar el micrófono.")
        }
    }

    func stop(message: String? = nil) {
        audioEngine?.stop()
        if let audioEngine {
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        audioEngine = nil
        isListening = false
        if let message {
            statusMessage = message
        } else {
            statusMessage = nil
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Detección del comando

    private func inspect(_ text: String) {
        let clean = text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES"))
            .lowercased()
        let now = Date()
        guard now.timeIntervalSince(lastCommandDate) > 2.0 else { return }

        if clean.contains("desactiv") || clean.contains("disable") || clean.contains("deactivate") {
            trigger(.deactivate, label: "desactivar", at: now)
        } else if clean.contains("activ") || clean.contains("enable") || clean.contains("activate") {
            trigger(.activate, label: "activar", at: now)
        }
    }

    private func trigger(_ command: VoiceCommand, label: String, at date: Date) {
        lastCommandDate = date
        lastCommand = label
        statusMessage = "Comando reconocido: \(label)"
        handler?(command)
    }
}
