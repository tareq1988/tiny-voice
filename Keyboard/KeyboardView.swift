import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        VStack(spacing: 10) {
            Picker("Language", selection: $model.language) {
                ForEach(Language.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .disabled(model.isListening || model.isFinishing)

            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 42)
                .accessibilityIdentifier("status")

            mic.frame(height: 68)

            HStack(spacing: 6) {
                if model.showsGlobe { key("Next keyboard", icon: "globe") { model.nextKeyboard() } }
                key(model.language == .bangla ? "।" : ".") { model.punctuate(model.language == .bangla ? "।" : ".") }
                key(",") { model.punctuate(",") }
                key("Space", width: .infinity) { model.type(" ") }
                key("?") { model.punctuate("?") }
                key("Delete", icon: "delete.left") { model.delete() }.buttonRepeatBehavior(.enabled)
                key("Return", icon: "return") { model.type("\n") }
            }
        }
        .padding(8)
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
            Button { model.toggleMic() } label: { micFace(model.isListening ? "stop.fill" : "mic.fill") }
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

    private func key(_ title: String, icon: String? = nil, width: CGFloat? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group { if let icon { Image(systemName: icon) } else { Text(title) } }
                .frame(minWidth: 42, maxWidth: width, minHeight: 44)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 7))
        }
        .foregroundStyle(.primary)
        .accessibilityLabel(title)
    }
}
