import AVFoundation
import SwiftUI

/// Holds the microphone session and serves the keyboard while in the background.
@MainActor
final class DictationService: ObservableObject {
    static let idleKey = "idleMinutes"
    static let defaultIdleMinutes = 10
    static let idleChoices = [5, 10, 30, 60, 240]

    @Published private(set) var state = Bridge.State()
    /// The keyboard in another app opened this one, and the user should go back there.
    @Published private(set) var showsWayBack = false

    /// Goes up when the keyboard asks for the main page.
    @Published private(set) var homeRequests = 0

    private let worker = TranscriptionWorker()
    private var capture: AudioCapture?
    private var timer: Timer?
    private var lastUse = Date()
    /// Language of the dictation whose words are not counted yet.
    private var uncounted: Language?
    private var replacer = Replacer([])
    private var lastCommand: UUID?
    private var commandObserver: DarwinObserver?
    private var systemObservers: [NSObjectProtocol] = []

    private var idleLimit: TimeInterval {
        let minutes = UserDefaults.standard.object(forKey: Self.idleKey) == nil
            ? Self.defaultIdleMinutes : UserDefaults.standard.integer(forKey: Self.idleKey)
        return TimeInterval(minutes * 60)
    }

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
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.hideWayBack() }
            },
        ]
        publish()
    }

    func open(_ url: URL) {
        guard url.scheme == Bridge.urlScheme else { return }
        if url == Bridge.settingsURL {
            hideWayBack()
            homeRequests += 1
            return
        }
        let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "lang" }?.value
        // Already active: the tap came from the text field in this app.
        showsWayBack = UIApplication.shared.applicationState != .active
        Task {
            await startSession(Language(rawValue: code ?? "") ?? .bangla)
            if state.phase == .off { hideWayBack() }  // the main page shows what went wrong
        }
    }

    func hideWayBack() { showsWayBack = false }

    func startSession(_ language: Language) async {
        lastUse = Date()
        guard state.phase == .off else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            state.error = "Allow the microphone in Settings › TinyVoice."
            return publish()
        }
        guard state.phase == .off else { return }
        do {
            let capture = AudioCapture { [worker] in worker.push($0, end: $1) }
            #if DEBUG
            let usesMicrophone = TranscriptionWorker.testSamples == nil
            #else
            let usesMicrophone = true
            #endif
            if usesMicrophone {
                try capture.start()
                self.capture = capture
            }
            state = Bridge.State(phase: .ready)
            worker.preload(language)
            timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        } catch {
            state.error = error.localizedDescription
        }
        publish()
    }

    func endSession(error: String? = nil) {
        guard state.phase != .off else { return }
        countWords()
        timer?.invalidate()
        timer = nil
        capture?.stop()
        capture = nil
        worker.cancel()
        hideWayBack()
        state = Bridge.State(error: error)
        publish()
    }

    /// Removes the last dictated text, which is kept to hand it to the keyboard.
    func clearText() {
        guard state.phase == .ready || state.phase == .off else { return }
        state.committed = ""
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
        countWords()
        uncounted = language
        replacer = Replacer(Replacement.load())
        capture?.isListening = true
        state = Bridge.State(phase: .listening, utterance: utterance)
        publish()
        worker.start(language) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.state.utterance == utterance else { return }
                switch result {
                case .success(let text):
                    self.state.committed += self.replacer.apply(to: text)
                case .failure(let error):
                    self.capture?.isListening = false
                    self.countWords()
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
        worker.finish(at: AVAudioTime.seconds(forHostTime: mach_absolute_time())) { text in
            DispatchQueue.main.async {
                guard self.state.utterance == utterance, self.state.phase == .finishing else { return }
                self.capture?.isListening = false
                self.state.committed += self.replacer.apply(to: text)
                self.countWords()
                self.state.phase = .ready
                self.publish()
            }
        }
    }

    /// Once per dictation, when it ends for any reason.
    private func countWords() {
        guard let language = uncounted else { return }
        uncounted = nil
        WordCount.add(state.committed, language)
    }

    private func tick() {
        if state.phase == .listening { lastUse = Date() }
        if Date().timeIntervalSince(lastUse) > idleLimit { return endSession() }
        publish(notify: false)
    }

    private func restartEngine(_ engine: Any?) {
        guard let capture, capture.owns(engine) else { return }
        do { try capture.startEngine() } catch { endSession(error: error.localizedDescription) }
    }

    private func publish(notify: Bool = true) {
        state.heartbeat = Date()
        Bridge.write(state, notify: notify)
    }
}
