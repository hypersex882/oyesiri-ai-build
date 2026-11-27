import AVFoundation
import Foundation
import Speech
import UIKit

/// Reconocimiento de «activar» y «desactivar» para JARVIS.
///
/// Mantiene la sesión de audio y un keep-alive en segundo plano. Un watchdog
/// revisa que el motor y el reconocimiento sigan vivos (iOS los corta al abrir
/// juegos o tras un rato) y los reinicia sin intervención del usuario.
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
    private var watchdog: DispatchSourceTimer?
    private var observers: [NSObjectProtocol] = []

    private let bufferLock = NSLock()
    private var lastBufferAt = Date.distantPast
    private var lastResultAt = Date()
    private var lastRecoveryAt = Date.distantPast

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
        watchdog?.cancel()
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
        startWatchdog()
        startRecognition()
    }

    func stop(message: String? = nil) {
        wantsListening = false
        restartWorkItem?.cancel()
        restartWorkItem = nil
        watchdog?.cancel()
        watchdog = nil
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
                mode: .default,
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
            markBuffer()
            lastResultAt = Date()

            let input = audio.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.markBuffer()
                request.append(buffer)
            }
            audio.prepare()
            try audio.start()
            audioEngine = audio

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                guard let self else { return }
                DispatchQueue.main.async {
                    if let result {
                        self.lastResultAt = Date()
                        self.inspect(result.bestTranscription.formattedString)
                    }
                    if error != nil {
                        // El reconocimiento se corta al pasar a background o
                        // tras un tiempo; el watchdog lo vuelve a levantar.
                        self.cleanupRecognition()
                        if self.wantsListening {
                            self.scheduleRestart(after: 1.0)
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

    // MARK: - Watchdog (segundo plano)

    private func startWatchdog() {
        guard watchdog == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 2.0, repeating: 2.0, leeway: .milliseconds(300))
        timer.setEventHandler { [weak self] in self?.watchdogTick() }
        watchdog = timer
        timer.resume()
    }

    private func watchdogTick() {
        guard wantsListening else { return }
        let now = Date()

        if task == nil || audioEngine?.isRunning != true {
            if now.timeIntervalSince(lastRecoveryAt) > 2 {
                lastRecoveryAt = now
                ensureBackgroundAudio()
                scheduleRestart(after: 0.2)
            }
            return
        }

        let age = bufferAge()
        if age > 5 {
            // El micrófono dejó de entregar buffers (juego en primer plano,
            // interrupción de audio, etc.).
            if now.timeIntervalSince(lastRecoveryAt) > 4 {
                lastRecoveryAt = now
                cleanupRecognition()
                ensureBackgroundAudio()
                scheduleRestart(after: 0.2)
            }
        } else if now.timeIntervalSince(lastResultAt) > 45 {
            // Hay micrófono pero SFSpeech dejó de transcribir: renovar la tarea.
            lastRecoveryAt = now
            cleanupRecognition()
            scheduleRestart(after: 0.2)
        }
    }

    private func markBuffer() {
        bufferLock.lock()
        lastBufferAt = Date()
        bufferLock.unlock()
    }

    private func bufferAge() -> TimeInterval {
        bufferLock.lock()
        defer { bufferLock.unlock() }
        return Date().timeIntervalSince(lastBufferAt)
    }

    // MARK: - Audio en segundo plano

    private func startKeepAlive() {
        guard keepAlivePlayer == nil else { return }
        let url = Bundle.main.url(forResource: "keepalive", withExtension: "wav", subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: "keepalive", withExtension: "wav")
        guard let url, let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = 0.02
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
                self.ensureBackgroundAudio()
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
            self.cleanupRecognition()
            self.scheduleRestart(after: 0.6)
        })
    }

    private func ensureBackgroundAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playAndRecord,
            mode: .default,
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
