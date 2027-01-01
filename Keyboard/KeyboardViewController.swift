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
    @Published private(set) var showsGlobe = true
    @Published var showsLetters = false
    @Published var layer = Layer.base

    enum Layer { case base, shifted, symbols }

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

    func appear() {
        hasFullAccess = controller?.hasFullAccess ?? false
        showsGlobe = controller?.needsInputModeSwitchKey ?? true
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

    func toggleMic() { isListening ? stop() : start() }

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

    func type(_ text: String) { controller?.textDocumentProxy.insertText(text) }
    func typeBangla(_ key: String) {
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
    }
    func delete() { controller?.textDocumentProxy.deleteBackward() }
    func nextKeyboard() { controller?.advanceToNextInputMode() }
}
