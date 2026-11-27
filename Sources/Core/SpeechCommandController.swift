import AVFoundation
import Foundation
import Speech
import UIKit

/// Reconocimiento de voz de «activar» y «desactivar».
///
/// Con `UIBackgroundModes: audio` mantiene una sesión de audio activa y un
/// reproductor silencioso en bucle para no ser suspendida al abrir Free Fire.
/// Si el reconocimiento se corta (límite de Apple o interrupción), se reinicia
/// solo mientras el usuario mantenga la voz activada.
final class SpeechCommandController: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var statusMessage: String?
    @Published private(set) var lastCommand: String?

    private var recognizer: SFSpeechRecognizer?
    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var keepAlivePlayer: AVAudioPlayer?
    private var restartWorkItem: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    private var lastCommandDate = Date.distantPast
    private var handler: ((VoiceCommand) -> Void)?
    private var wantsListening = false

    init() {
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
        registerAudioObservers()
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        restartWorkItem?.cancel()
        keepAlivePlayer?.stop()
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
        self.handler = handler
        wantsListening = true
        startRecognition()
    }

    func stop(message: String? = nil) {
        wantsListening = false
        restartWorkItem?.cancel()
        restartWorkItem = nil
        cleanupRecognition()
        keepAlivePlayer?.stop()
        keepAlivePlayer = nil
        isListening = false
        statusMessage = message
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Motor de reconocimiento

    private func startRecognition() {
        guard wantsListening else { return }
        guard let recognizer, recognizer.isAvailable else {
            statusMessage = "Reconocimiento de voz no disponible en este dispositivo."
            scheduleRestart(after: 3.0)
            return
        }
        cleanupRecognition()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .measurement,
                options: [.mixWithOthers, .allowBluetooth, .defaultToSpeaker]
            )
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            startKeepAlive()

            let audio = AVAudioEngine()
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
                DispatchQueue.main.async {
                    if let result {
                        self.inspect(result.bestTranscription.formattedString)
                    }
                    if error != nil {
                        // El reconocimiento continuo de iOS termina tras un rato o
                        // se corta al pasar a segundo plano. Se reinicia solo.
                        self.cleanupRecognition()
                        if self.wantsListening {
                            self.scheduleRestart(after: 1.2)
                        }
                    }
                }
            }
            isListening = true
            statusMessage = "Escuchando… di «activar» o «desactivar»"
        } catch {
            isListening = false
            statusMessage = "Micrófono no disponible. Reintentando…"
            cleanupRecognition()
            if wantsListening {
                scheduleRestart(after: 2.0)
            }
        }
    }

    private func cleanupRecognition() {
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
    }

    private func scheduleRestart(after delay: TimeInterval) {
        restartWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.wantsListening else { return }
            self.startRecognition()
        }
        restartWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    // MARK: - Audio en segundo plano

    private func startKeepAlive() {
        guard keepAlivePlayer == nil else { return }
        let url = Bundle.main.url(forResource: "keepalive", withExtension: "wav", subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: "keepalive", withExtension: "wav")
        guard let url, let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = 0.015
        player.prepareToPlay()
        player.play()
        keepAlivePlayer = player
    }

    private func registerAudioObservers() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self, self.wantsListening else { return }
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if type == .ended {
                self.scheduleRestart(after: 0.8)
            }
        })
        observers.append(center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.wantsListening else { return }
            self.ensureBackgroundAudio()
            if self.task == nil {
                self.scheduleRestart(after: 0.5)
            }
        })
        observers.append(center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.wantsListening else { return }
            self.ensureBackgroundAudio()
            if self.task == nil {
                self.scheduleRestart(after: 0.3)
            }
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.wantsListening else { return }
            self.keepAlivePlayer = nil
            self.scheduleRestart(after: 0.6)
        })
    }

    private func ensureBackgroundAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playAndRecord,
            mode: .measurement,
            options: [.mixWithOthers, .allowBluetooth, .defaultToSpeaker]
        )
        try? session.setActive(true, options: .notifyOthersOnDeactivation)
        startKeepAlive()
        if audioEngine?.isRunning != true {
            isListening = false
            if wantsListening {
                scheduleRestart(after: 0.3)
            }
        }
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
