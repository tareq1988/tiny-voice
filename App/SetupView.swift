import SwiftUI

struct SetupView: View {
    var body: some View {
        Form {
            Section {
                step(1, "Tap Open Settings below, then tap Keyboards.")
                step(2, "Turn on TinyVoice.")
                step(3, "Turn on Allow Full Access. The keyboard needs it to receive text from this app.")
                Button("Open Settings") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
            } footer: {
                Text("If Keyboards is not there, go to Settings › Apps › TinyVoice.")
            }
            Section("Then, in any app") {
                step(1, "Hold the globe key and choose TinyVoice.")
                step(2, "Tap the mic. TinyVoice opens to turn on the microphone.")
                step(3, "Swipe right along the bottom of the screen to go back, tap the mic again and speak.")
            }
        }
        .navigationTitle("Keyboard setup")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "\(number).circle.fill") }
    }
}

struct TryView: View {
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        Form {
            Section {
                TextField("Tap the mic and speak", text: $draft, axis: .vertical)
                    .lineLimit(6...10)
                    .focused($isFocused)
                    .accessibilityIdentifier("draft")
            } footer: {
                Text("If you see another keyboard, hold the globe key and choose TinyVoice.")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Try the keyboard")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isFocused = true }
    }
}
