import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    static let height: CGFloat = 264

    private var isBusy: Bool { model.isListening || model.isFinishing }

    var body: some View {
        VStack(spacing: 8) {
            if model.showsLetters { letters } else { voice; bottomRow }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
    }

    @ViewBuilder private var voice: some View {
        HStack(spacing: 4) {
            Link(destination: Bridge.settingsURL) {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 36)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("TinyVoice settings")
            Picker("Language", selection: $model.language) {
                ForEach(Language.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        .disabled(isBusy)

        Text(message)
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("status")

        HStack(spacing: 10) {
            sideKeys(model.language == .bangla ? BanglaKeys.left : [["'", "\"", "@"], ["(", ")", "/"]])
            mic
            sideKeys(model.language == .bangla ? BanglaKeys.right : [["!", ":", ";"], ["-", "&"]], endsWithDelete: true)
        }
    }

    private func sideKeys(_ rows: [[String]], endsWithDelete: Bool = false) -> some View {
        VStack(spacing: 6) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(row, id: \.self) { characterKey($0, height: 44) }
                    if endsWithDelete, row == rows.last {
                        key("Delete", icon: "delete.left", width: .infinity, minWidth: 0) { model.delete() }
                            .buttonRepeatBehavior(.enabled)
                    }
                }
            }
        }
    }

    private var letters: some View {
        let isBangla = model.language == .bangla
        let rows = switch model.layer {
        case .base: isBangla ? BanglaKeys.base : EnglishKeys.base
        case .shifted, .locked: isBangla ? BanglaKeys.shifted : EnglishKeys.shifted
        case .symbols: isBangla ? BanglaKeys.symbols : EnglishKeys.symbols
        }
        let digits = isBangla ? BanglaKeys.digits : EnglishKeys.digits
        let shiftIcon = switch model.layer {
        case .locked: "capslock.fill"
        case .shifted: "shift.fill"
        default: "shift"
        }
        let stop = isBangla ? "।" : "."
        return VStack(spacing: 9) {
            HStack(spacing: 5) {
                ForEach(Array(rows[0].enumerated()), id: \.element) { column, text in
                    letterKey(text, digit: model.layer != .symbols && column < 10 ? digits[column] : nil)
                }
            }
            HStack(spacing: 5) { ForEach(rows[1], id: \.self) { letterKey($0) } }
                .padding(.horizontal, rows[1].count == 9 ? 20 : 0)
            HStack(spacing: 5) {
                if model.layer != .symbols {
                    key("Shift", icon: shiftIcon, height: Self.letterHeight) { model.tapShift() }
                }
                ForEach(rows[2], id: \.self) { letterKey($0) }
                key("Delete", icon: "delete.left", minWidth: 58, height: Self.letterHeight) { model.delete() }.buttonRepeatBehavior(.enabled)
            }
            HStack(spacing: 5) {
                key(model.layer == .symbols ? lettersTitle : isBangla ? "১২৩" : "123", height: Self.letterHeight) {
                    model.layer = model.layer == .symbols ? .base : .symbols
                    model.updateShift()
                }
                if model.showsGlobe { key("Next keyboard", icon: "globe", height: Self.letterHeight) { model.nextKeyboard() } }
                key("Voice", icon: "mic.fill", height: Self.letterHeight) { model.toggleLetters() }
                key(",", height: Self.letterHeight) { model.punctuate(",") }
                key("Space", face: isBangla ? "স্পেস" : "space", width: .infinity, height: Self.letterHeight) { model.type(" ") }
                key(stop, height: Self.letterHeight) { model.punctuate(Character(stop)) }
                key("?", height: Self.letterHeight) { model.punctuate("?") }
                key("Return", icon: "return", height: Self.letterHeight) { model.type("\n") }
            }
        }
    }

    private static let letterHeight: CGFloat = 54

    private func letterKey(_ text: String, digit: String? = nil) -> some View {
        LetterKey(text: text, digit: digit, height: Self.letterHeight) {
            if $0 == "!" { model.punctuate("!") } else { model.typeLetter($0) }
        }
    }

    private func characterKey(_ text: String, height: CGFloat) -> some View {
        key(text, width: .infinity, minWidth: 0, height: height) {
            if text == "!" { model.punctuate("!") }
            else { model.typeLetter(text) }
        }
        .font(.title3)
    }

    private var lettersTitle: String { model.language == .bangla ? "কখগ" : "ABC" }

    private var bottomRow: some View {
        HStack(spacing: 5) {
            if model.showsGlobe { key("Next keyboard", icon: "globe") { model.nextKeyboard() } }
            key(lettersTitle) { model.toggleLetters() }.disabled(isBusy)
            key("Space", width: .infinity) { model.type(" ") }
            key(model.language == .bangla ? "।" : ".") { model.punctuate(model.language == .bangla ? "।" : ".") }
            key(",") { model.punctuate(",") }
            key("?") { model.punctuate("?") }
            key("Return", icon: "return") { model.type("\n") }
        }
    }

    private var message: String {
        if !model.hasFullAccess { return "Turn on Allow Full Access for TinyVoice in Settings." }
        if !model.isAlive { return model.state.error ?? "Tap the mic to start, then swipe back here." }
        if model.isListening { return "Listening in \(model.language.title)…" }
        if model.isFinishing { return "Finishing…" }
        return model.state.error ?? "Tap the mic and speak \(model.language.title)."
    }

    @ViewBuilder private var mic: some View {
        if model.isAlive {
            Button { model.releaseMic() } label: { micFace(model.isListening ? "stop.fill" : "mic.fill") }
                .simultaneousGesture(DragGesture(minimumDistance: 0)
                    .onChanged { _ in model.pressMic() }
                    .onEnded { _ in model.endMicPress() })
                .disabled(model.isFinishing || !model.hasFullAccess)
                .accessibilityLabel(model.isListening ? "Stop dictation" : "Start dictation")
        } else {
            // Only the app may use the microphone, so the first tap opens it.
            Link(destination: Bridge.sessionURL(model.language)) { micFace("mic.badge.plus") }
                .disabled(!model.hasFullAccess)
                .accessibilityLabel("Open TinyVoice to start")
        }
    }

    private func micFace(_ icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 26, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 68, height: 68)
            .background(model.isListening ? Color.red : Color.accentColor, in: Circle())
    }

    private func key(_ title: String, icon: String? = nil, face: String? = nil, width: CGFloat? = nil, minWidth: CGFloat = 42,
                     height: CGFloat = 44, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group { if let icon { Image(systemName: icon) } else { Text(face ?? title) } }
                .lineLimit(1)
                .frame(minWidth: minWidth, maxWidth: width, minHeight: height, maxHeight: height)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 7))
        }
        .foregroundStyle(.primary)
        .accessibilityLabel(title)
    }
}

/// A letter with an optional digit on long press.
private struct LetterKey: View {
    let text: String
    let digit: String?
    let height: CGFloat
    let type: (String) -> Void
    @GestureState private var isPressed = false

    var body: some View {
        Text(text)
            .font(.title2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
            .background(Color(isPressed ? .systemGray3 : .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 7))
            .overlay(alignment: .topTrailing) {
                if let digit { Text(digit).font(.caption2).foregroundStyle(.secondary).padding(.trailing, 4).padding(.top, 1) }
            }
            .contentShape(Rectangle())
            .gesture(LongPressGesture(minimumDuration: digit == nil ? .infinity : 0.35)
                .onEnded { _ in if let digit { type(digit) } }
                .exclusively(before: TapGesture().onEnded { type(text) }))
            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($isPressed) { _, pressed, _ in pressed = true })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { type(text) }
    }
}
