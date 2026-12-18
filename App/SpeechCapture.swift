import AVFoundation
import Speech
import SwiftUI

@MainActor
final class SpeechCapture: ObservableObject {
    enum Phase { case idle, requesting, recording, finishing }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var transcript = ""
    @Published private(set) var route: AppleSpeechPolicy.Route?
    @Published var message: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: AppleSpeechPolicy.localeIdentifier))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognition: SFSpeechRecognitionTask?
    private var timeout: Task<Void, Never>?
    private var completion: ((String) -> Void)?
    private var sessionID: UUID?
    private var hasTap = false
    private var hasSession = false

    func start(trade: Trade, deviceOnly: Bool, onResult: @escaping (String) -> Void) {
        guard phase == .idle else { return }
        let id = UUID()
        sessionID = id
        phase = .requesting
        transcript = ""
        message = nil
        completion = onResult
        Task {
            let speech = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
            guard sessionID == id else { return }
            guard speech == .authorized else {
                fail("Konuşma tanıma izni kapalı. Ayarlar’dan izin ver veya metinle devam et.")
                return
            }
            guard let recognizer, recognizer.locale.language.languageCode?.identifier == "tr" else {
                fail("Apple Speech bu cihazda Türkçeyi desteklemiyor. Metinle devam edebilirsin.")
                return
            }
            guard let selected = AppleSpeechPolicy.route(
                supportsOnDevice: recognizer.supportsOnDeviceRecognition, deviceOnly: deviceOnly
            ) else {
                fail("Bu iPhone’da yerel Türkçe tanıma kullanılamıyor. Metinle devam et veya İşletmem’de “Yalnızca iPhone’da” seçeneğini kapat.")
                return
            }
            let microphone = await AVAudioApplication.requestRecordPermission()
            guard sessionID == id else { return }
            guard microphone else {
                fail("Mikrofon izni kapalı. Ayarlar’dan izin ver veya metinle devam et.")
                return
            }
            beginRecording(id, recognizer: recognizer, route: selected, trade: trade)
        }
    }

    private func beginRecording(_ id: UUID, recognizer: SFSpeechRecognizer,
                                route: AppleSpeechPolicy.Route, trade: Trade) {
        guard recognizer.isAvailable else {
            fail("Apple Speech şu an kullanılamıyor. Tekrar dene veya metinle devam et.")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true)
            hasSession = true
            let bufferRequest = SFSpeechAudioBufferRecognitionRequest()
            bufferRequest.shouldReportPartialResults = true
            self.route = route
            bufferRequest.taskHint = .dictation
            bufferRequest.requiresOnDeviceRecognition = (route == .device)
            bufferRequest.contextualStrings = AppleSpeechPolicy.hints(for: trade)
            request = bufferRequest
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                fail("Kullanılabilir mikrofon bulunamadı.")
                return
            }
            input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tap(bufferRequest))
            hasTap = true
            engine.prepare()
            try engine.start()
            phase = .recording
            recognition = recognizer.recognitionTask(with: bufferRequest) { [weak self] result, error in
                let value = result?.bestTranscription.formattedString
                let isFinal = result?.isFinal == true
                let failed = error != nil
                Task { @MainActor in
                    guard let self, self.sessionID == id else { return }
                    if let value, !value.isEmpty { self.transcript = value }
                    if isFinal {
                        self.complete()
                    } else if failed {
                        if self.transcript.isEmpty {
                            self.fail("Apple Speech konuşmayı çözemedi. Tekrar dene veya metinle devam et.")
                        } else {
                            self.complete()
                        }
                    }
                }
            }
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(55))
                guard !Task.isCancelled, self?.sessionID == id else { return }
                self?.stop()
            }
        } catch {
            fail("Kayıt başlatılamadı. Mikrofonu kontrol et veya metinle devam et.")
        }
    }

    nonisolated private static func tap(_ request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    func stop() {
        guard phase == .recording else { return }
        phase = .finishing
        endAudio()
        timeout?.cancel()
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.complete()
        }
    }

    private func endAudio() {
        if engine.isRunning { engine.stop() }
        if hasTap { engine.inputNode.removeTap(onBus: 0); hasTap = false }
        request?.endAudio()
        request = nil
        if hasSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            hasSession = false
        }
    }

    private func complete() {
        let text = transcript
        let reply = completion
        cancel()
        if text.isEmpty { message = "Ses algılanmadı. Tekrar dene veya yazarak devam et." }
        else { reply?(text) }
    }

    private func fail(_ reason: String) {
        cancel()
        message = reason
    }

    func cancel() {
        sessionID = nil
        route = nil
        timeout?.cancel()
        endAudio()
        recognition?.cancel()
        recognition = nil
        completion = nil
        transcript = ""
        phase = .idle
    }
}
