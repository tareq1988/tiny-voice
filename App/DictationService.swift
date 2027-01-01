import AVFoundation
import SwiftUI

/// Holds the microphone session and serves the keyboard while in the background.
@MainActor
final class DictationService: ObservableObject {
    static let idleLimit: TimeInterval = 10 * 60

    @Published private(set) var state = Bridge.State()
    @Published private(set) var openedFromKeyboard = false

    private let worker = Worker()
    private var capture: AudioCapture?
    private var timer: Timer?
    private var lastUse = Date()
    private var lastCommand: UUID?
    private var commandObserver: DarwinObserver?
    private var systemObservers: [NSObjectProtocol] = []

    init() {
        lastCommand = Bridge.readCommand()?.id
        commandObserver = DarwinObserver(Bridge.commandSent) { [weak self] in
            MainActor.assumeIsolated { self?.handleCommand() }
        }
        let center = NotificationCenter.default
        systemObservers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
                MainActor.assumeIsolated { self?.endSession(error: "Stopped by a call or another app. Start again.") }
            },
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] note in
                // Later, not here: replacing an engine inside its own notification can deadlock.
                DispatchQueue.main.async { self?.restartEngine(note.object) }
            },
        ]
        publish()
    }

    func open(_ url: URL) {
        guard url.scheme == Bridge.urlScheme else { return }
        let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "lang" }?.value
        openedFromKeyboard = true
        Task { await startSession(Language(rawValue: code ?? "") ?? .bangla) }
    }

    func startSession(_ language: Language) async {
        lastUse = Date()
        guard state.phase == .off else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            state.error = "Allow the microphone in Settings › TinyVoice."
            return publish()
        }
        guard state.phase == .off else { return }
        do {
            let capture = AudioCapture { [worker] in worker.push($0) }
            #if DEBUG
            let usesMicrophone = Worker.testSamples == nil
            #else
            let usesMicrophone = true
            #endif
            if usesMicrophone {
                try capture.start()
                self.capture = capture
            }
            state = Bridge.State(phase: .ready)
            worker.preload(language)
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        } catch {
            state.error = error.localizedDescription
        }
        publish()
    }

    func endSession(error: String? = nil) {
        guard state.phase != .off else { return }
        timer?.invalidate()
        timer = nil
        capture?.stop()
        capture = nil
        worker.cancel()
        openedFromKeyboard = false
        state = Bridge.State(error: error)
        publish()
    }

    private func handleCommand() {
        guard let command = Bridge.readCommand(), command.id != lastCommand else { return }
        lastCommand = command.id
        guard abs(command.sentAt.timeIntervalSinceNow) < 5, state.phase != .off else { return }
        lastUse = Date()
        switch command.action {
        case .start: begin(command.utterance, command.language)
        case .stop: finish(command.utterance)
        }
    }

    private func begin(_ utterance: UUID, _ language: Language) {
        state = Bridge.State(phase: .listening, utterance: utterance)
        publish()
        worker.start(language) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.state.utterance == utterance else { return }
                switch result {
                case .success(let text):
                    self.state.committed += text
                case .failure(let error):
                    self.state.phase = .ready
                    self.state.error = error.localizedDescription
                }
                self.publish()
            }
        }
    }

    private func finish(_ utterance: UUID) {
        guard state.phase == .listening, state.utterance == utterance else { return }
        state.phase = .finishing
        publish()
        // The microphone delivers audio in blocks: wait for the last one so the final word is not cut.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [self] in
            worker.finish { text in
                DispatchQueue.main.async {
                    guard self.state.utterance == utterance, self.state.phase == .finishing else { return }
                    self.state.committed += text
                    self.state.phase = .ready
                    self.publish()
                }
            }
        }
    }

    private func tick() {
        if state.phase == .listening { lastUse = Date() }
        if Date().timeIntervalSince(lastUse) > Self.idleLimit { return endSession() }
        publish()
    }

    private func restartEngine(_ engine: Any?) {
        guard let capture, capture.owns(engine) else { return }
        do { try capture.startEngine() } catch { endSession(error: error.localizedDescription) }
    }

    private func publish() {
        state.heartbeat = Date()
        Bridge.write(state)
    }
}

/// Runs the recognizer on its own queue. Audio is dropped unless the user is dictating.
private final class Worker: @unchecked Sendable {
    private let queue = DispatchQueue(label: "recognizer", qos: .userInteractive)
    private let recognizer = Recognizer(modelDirectory: Bundle.main.resourceURL!)
    private var onUpdate: ((Result<String, Error>) -> Void)?

    #if DEBUG
    static let testSamples: [Float]? = {
        guard let path = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"],
              let file = try? AVAudioFile(forReading: URL(fileURLWithPath: path)),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }()
    #endif

    func preload(_ language: Language) { queue.async { try? self.recognizer.load(language) } }

    func start(_ language: Language, onUpdate: @escaping (Result<String, Error>) -> Void) {
        queue.async {
            do {
                try self.recognizer.start(language)
                #if DEBUG
                if let samples = Self.testSamples {  // UI tests speak a recorded clip instead of the microphone
                    let text = self.recognizer.push(samples)
                    if !text.isEmpty { onUpdate(.success(text)) }
                    return
                }
                #endif
                self.onUpdate = onUpdate
            } catch { onUpdate(.failure(error)) }
        }
    }

    func push(_ samples: [Float]) {
        queue.async {
            guard let onUpdate = self.onUpdate else { return }
            let text = self.recognizer.push(samples)
            if !text.isEmpty { onUpdate(.success(text)) }
        }
    }

    func finish(_ done: @escaping (String) -> Void) {
        queue.async {
            self.onUpdate = nil
            done(self.recognizer.finish())
        }
    }

    func cancel() {
        queue.async {
            self.onUpdate = nil
            self.recognizer.cancel()
        }
    }
}
