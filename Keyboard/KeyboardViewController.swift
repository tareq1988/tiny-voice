import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private let model = KeyboardModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        model.controller = self
        let host = UIHostingController(rootView: KeyboardView(model: model))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        let height = view.heightAnchor.constraint(equalToConstant: KeyboardView.height)
        height.priority = .init(999)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            height,
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.appear()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        model.findGlobe()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        model.updateShift()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        model.disappear()
    }
}

final class KeyboardModel: ObservableObject {
    weak var controller: UIInputViewController?
    @Published private(set) var state = Bridge.State()
    @Published private(set) var isAlive = false
    @Published private(set) var hasFullAccess = false
    @Published private(set) var showsGlobe = KeyboardModel.globe ?? true
    @Published var showsLetters = false
    @Published var layer = Layer.base

    enum Layer { case base, shifted, locked, symbols }

    private var lastShiftTap = Date.distantPast

    @Published var language: Language {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }

    private var insertion: Insertion?
    private var observer: DarwinObserver?
    private var timer: Timer?

    init() {
        language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .bangla
    }

    var isListening: Bool { isAlive && state.phase == .listening && state.utterance == insertion?.utterance }
    var isFinishing: Bool { isAlive && state.phase == .finishing }

    /// Whether this keyboard must offer its own globe key, nil until known.
    ///
    /// iOS 27.3 can crash in `needsInputModeSwitchKey` when the keyboard appears again: it
    /// follows a pointer to a freed object. So never ask on iPhones without a Home button,
    /// where iOS shows the globe itself, and ask only once on others.
    private static var globe: Bool? = {
        let hasHomeButton = UIScreen.main.nativeBounds.height == 1334  // iPhone SE, the last such model on iOS 17
        // An iPad also runs iPhone apps, and says "iPad" here.
        return UIDevice.current.model.hasPrefix("iPhone") && !hasHomeButton ? false : nil
    }()

    func findGlobe() {
        guard Self.globe == nil, let controller else { return }
        Self.globe = controller.needsInputModeSwitchKey
        showsGlobe = Self.globe ?? true
    }

    func appear() {
        hasFullAccess = controller?.hasFullAccess ?? false
        if hasFullAccess { Bridge.markKeyboardRun() }
        observer = DarwinObserver(Bridge.stateChanged) { [weak self] in self?.refresh() }
        // Also poll: this notices when the app was killed.
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        refresh()
    }

    /// Stop here, so text can never land in a different field than the one it was spoken for.
    func disappear() {
        if isListening { stop() }
        insertion = nil
        observer = nil
        timer?.invalidate()
        timer = nil
    }

    private var isMicPressed = false
    private var startedByPress = false

    /// Starts as soon as the finger lands: waiting for it to lift cuts off the first word.
    func pressMic() {
        guard !isMicPressed else { return }  // the finger only moved
        isMicPressed = true
        startedByPress = !isListening && !isFinishing
        if startedByPress { start() }
    }
    func endMicPress() { isMicPressed = false }

    /// The button's own action: stops, and also serves VoiceOver, which sends no touches.
    func releaseMic() {
        if startedByPress { startedByPress = false } else { isListening ? stop() : start() }
    }

    private func start() {
        let utterance = UUID()
        insertion = Insertion(utterance: utterance)
        Bridge.send(.init(action: .start, utterance: utterance, language: language))
    }

    private func stop() {
        guard let insertion else { return }
        Bridge.send(.init(action: .stop, utterance: insertion.utterance, language: language))
    }

    private func refresh() {
        let latest = Bridge.readState()
        // Assigning redraws the keyboard even when nothing changed.
        if !latest.looksLike(state) { state = latest }
        if latest.isAlive != isAlive { isAlive = latest.isAlive }
        guard let proxy = controller?.textDocumentProxy else { return }
        if let text = insertion?.next(from: state, before: proxy.documentContextBeforeInput) { proxy.insertText(text) }
    }

    func type(_ text: String) {
        controller?.textDocumentProxy.insertText(text)
        updateShift()
    }
    func toggleLetters() {
        showsLetters.toggle()
        layer = .base
        updateShift()
    }

    /// Two quick taps lock capitals. Bangla has no use for that.
    func tapShift() {
        let isDouble = language == .english && Date().timeIntervalSince(lastShiftTap) < 0.35
        lastShiftTap = Date()
        layer = isDouble ? .locked : layer == .base ? .shifted : .base
    }

    /// Capital at the start of a sentence, unless the text field asks for none (passwords, addresses).
    func updateShift() {
        guard language == .english, showsLetters, layer == .base || layer == .shifted,
              let proxy = controller?.textDocumentProxy else { return }
        let wanted = proxy.autocapitalizationType ?? .sentences
        layer = wanted != .none && EnglishKeys.startsSentence(before: proxy.documentContextBeforeInput) ? .shifted : .base
    }

    func typeLetter(_ key: String) {
        guard language == .english else { return typeBangla(key) }
        controller?.textDocumentProxy.insertText(key)
        updateShift()
    }
    private func typeBangla(_ key: String) {
        if layer == .shifted { layer = .base }  // shift lasts for one key
        guard let proxy = controller?.textDocumentProxy else { return }
        let before = proxy.documentContextBeforeInput
        guard let before, let base = BanglaKeys.baseToResign(typing: key, before: before) else { return proxy.insertText(key) }
        proxy.deleteBackward()
        // Apps differ: one delete removes either just the sign or the whole character.
        let signOnly = proxy.documentContextBeforeInput?.unicodeScalars.count == before.unicodeScalars.count - 1
        proxy.insertText(signOnly ? key : base + key)
    }
    func punctuate(_ mark: Character) {
        guard let proxy = controller?.textDocumentProxy else { return }
        for _ in 0..<Punctuation.deletions(for: mark, before: proxy.documentContextBeforeInput) { proxy.deleteBackward() }
        proxy.insertText(String(mark))
        updateShift()
    }
    func delete() {
        controller?.textDocumentProxy.deleteBackward()
        updateShift()
    }
    func nextKeyboard() { controller?.advanceToNextInputMode() }
}
