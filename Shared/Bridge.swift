import Foundation

/// How the keyboard and the app talk: small JSON files in the shared App Group
/// folder, plus system-wide (Darwin) notifications that say "look again".
enum Bridge {
    static let appGroup = "group.co.tareq.tinyvoice"
    static let urlScheme = "co.tareq.tinyvoice"
    static let stateChanged = "co.tareq.tinyvoice.state"
    static let commandSent = "co.tareq.tinyvoice.command"

    enum Phase: String, Codable { case off, ready, listening, finishing }

    /// Written by the app only.
    struct State: Codable, Equatable {
        var phase = Phase.off
        var heartbeat = Date.distantPast
        var utterance: UUID?
        var committed = ""
        var error: String?

        /// The app may have been killed without saying so; a stale heartbeat means off.
        var isAlive: Bool { phase != .off && abs(heartbeat.timeIntervalSinceNow) < 5 }

        /// Same apart from the heartbeat: nothing to redraw.
        func looksLike(_ other: State) -> Bool {
            var copy = other
            copy.heartbeat = heartbeat
            return self == copy
        }
    }

    /// Written by the keyboard only.
    struct Command: Codable {
        enum Action: String, Codable { case start, stop }
        var id = UUID()
        var action: Action
        var utterance: UUID
        var language: Language
        var sentAt = Date()
    }

    static func write(_ state: State, notify: Bool = true) { save(state, "state.json", notify ? stateChanged : nil) }
    static func readState() -> State { load("state.json") ?? State() }
    @discardableResult
    static func send(_ command: Command) -> Bool { save(command, "command.json", commandSent) }
    static func readCommand() -> Command? { load("command.json") }

    /// The keyboard is on and has Full Access: without it, it cannot write here.
    static func markKeyboardRun() { if !keyboardHasRun { save(true, "keyboard.json", nil) } }
    static var keyboardHasRun: Bool { load("keyboard.json") ?? false || readCommand() != nil }

    /// Opens the main page of the app, without turning on the microphone.
    static let settingsURL = URL(string: "\(urlScheme)://settings")!

    static func sessionURL(_ language: Language) -> URL {
        URL(string: "\(urlScheme)://session?lang=\(language.rawValue)")!
    }

    private static func url(_ name: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appendingPathComponent(name)
    }

    @discardableResult
    private static func save<T: Encodable>(_ value: T, _ name: String, _ notification: String?) -> Bool {
        guard let url = url(name), let data = try? JSONEncoder().encode(value),
              (try? data.write(to: url, options: .atomic)) != nil else { return false }
        guard let notification else { return true }
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(notification as CFString), nil, nil, true)
        return true
    }

    private static func load<T: Decodable>(_ name: String) -> T? {
        guard let url = url(name), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

/// Calls back on the main queue when the other process posts `name`.
final class DarwinObserver {
    private let handler: () -> Void

    init(_ name: String, handler: @escaping () -> Void) {
        self.handler = handler
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(),
            { _, observer, _, _, _ in
                guard let observer else { return }
                let me = Unmanaged<DarwinObserver>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async { me.handler() }
            }, name as CFString, nil, .deliverImmediately)
    }

    deinit {
        CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                                Unmanaged.passUnretained(self).toOpaque())
    }
}
