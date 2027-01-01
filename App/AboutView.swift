import SwiftUI

struct AboutView: View {
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Logo(size: 96)
                    Text("TinyVoice").font(.title2.bold())
                    Text("Type by voice in Bangla and English, offline.").foregroundStyle(.secondary)
                    Text("Made by Tareq Hasan · Version \(version)").font(.footnote).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)

            Section {
                Link("Terms of Use", destination: Links.terms)
            }

            Section("Contact") {
                Link(Links.email, destination: Links.mail)
                Link("More apps by Tareq Hasan", destination: Links.apps)
            }

            Section("Credits") {
                credit("tinyasr", "Speech recognition engine and models, by dkaraush and Telegram Messenger. Apache License 2.0.",
                       "https://github.com/dkaraush/tinyasr")
                credit("Silero VAD", "Detects speech, by Silero Team. MIT License.", "https://github.com/snakers4/silero-vad")
                credit("YODAS v3", "Recordings the speech models were mainly trained on, by ESPnet. CC BY 3.0.",
                       "https://huggingface.co/datasets/espnet/yodas3")
            }

            Section("Licenses") {
                NavigationLink("Apache License 2.0 (tinyasr)") { LicenseView(name: "apache-2.0") }
                NavigationLink("MIT License (Silero VAD)") { LicenseView(name: "silero-mit") }
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func credit(_ name: String, _ detail: String, _ link: String) -> some View {
        Link(destination: URL(string: link)!) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

private struct LicenseView: View {
    let name: String

    var body: some View {
        ScrollView {
            Text(Bundle.main.url(forResource: name, withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Keep in step with PRIVACY.md.
struct PrivacyView: View {
    var body: some View {
        List {
            StorageSection()
            Section("Your voice") {
                Text("Speech is turned into text on this iPhone. Audio is held in memory while you dictate and is never saved or sent anywhere.")
                Text("The microphone stays on between dictations so the keyboard can use it, until you turn it off or the time you chose runs out. Sound is ignored unless you are dictating.")
            }
            Section("Your text") {
                Text("The last dictated text is kept on this iPhone to hand it to the keyboard, until your next dictation or until the microphone turns off. You can clear it above.")
                Text("The app counts how many words you dictate in each language. Only the totals are kept, on this iPhone, and you can reset them.")
                Text("Text replacements you add are kept on this iPhone until you delete them.")
                Text("What you type with the keys goes only to the app you are typing in.")
            }
            Section("Full Access") {
                Text("iOS requires Allow Full Access for the keyboard to exchange commands and text with this app. TinyVoice does not use it for anything else.")
            }
            Section("No data collection") {
                Text("TinyVoice has no accounts, ads, analytics or tracking, and does not connect to the internet.")
            }
            Section {
                Link("Privacy Policy", destination: Links.privacy)
                Link(Links.email, destination: Links.mail)
            }
        }
        .navigationTitle("Privacy and stored data")
        .navigationBarTitleDisplayMode(.inline)
    }
}
