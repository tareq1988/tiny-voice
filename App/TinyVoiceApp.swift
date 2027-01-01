import SwiftUI

@main
struct TinyVoiceApp: App {
    @StateObject private var service = DictationService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(service)
                .onOpenURL { service.open($0) }
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var service: DictationService
    @AppStorage("language") private var language = Language.bangla
    @State private var draft = ""

    private var isOn: Bool { service.state.phase != .off }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Logo(size: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("TinyVoice").font(.title.bold()).accessibilityAddTraits(.isHeader)
                            Text("Type by voice, offline").foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                Section {
                    if isOn {
                        Label(service.openedFromKeyboard ? "Ready. Swipe back to your app and tap the mic."
                                                         : "Ready. Use the TinyVoice keyboard in any app.",
                              systemImage: "mic.fill")
                        Button("Stop listening session", role: .destructive) { service.endSession() }
                    } else {
                        Button("Start listening session") { Task { await service.startSession(language) } }
                    }
                    if let error = service.state.error { Text(error).foregroundStyle(.red) }
                } footer: {
                    Text("The microphone stays on during a session so the keyboard can use it. Sound is only transcribed while you dictate, on this iPhone, and is never saved. The session ends after 10 minutes without use.")
                }
                Section("Try it") {
                    TextField("Switch to the TinyVoice keyboard and speak", text: $draft, axis: .vertical)
                        .lineLimit(4...10)
                        .accessibilityIdentifier("draft")
                }
                Section("Set up once") {
                    Text("1. Open Settings › Apps › TinyVoice › Keyboards.")
                    Text("2. Turn on TinyVoice, then Allow Full Access. The keyboard needs it to receive text from this app.")
                    Button("Open Settings") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                }
                StorageSection()
                Section {
                    NavigationLink("About, privacy and credits") { AboutView() }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("TinyVoice")
            .toolbar(.hidden, for: .navigationBar)  // the logo row is the title
            .overlay(alignment: .top) {  // keeps scrolled text from showing behind the clock
                Color.clear.frame(height: 0).background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: .top)
            }
        }
    }
}
