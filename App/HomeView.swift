import SwiftUI

struct HomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Replacement.key) private var replacements = Data()
    @AppStorage(WordCount.key(.bangla)) private var banglaWords = 0
    @AppStorage(WordCount.key(.english)) private var englishWords = 0
    @State private var isSetUp = Bridge.keyboardHasRun

    var body: some View {
        NavigationStack {
            Form {
                header
                if !isSetUp {
                    Section {
                        NavigationLink { SetupView() } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Set up the keyboard").font(.headline)
                                Text("Turn it on once in Settings to start dictating.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                MicrophoneSection()
                Section("Dictation") {
                    NavigationLink { ReplacementsView() } label: {
                        row("Text replacements", "arrow.left.arrow.right", Replacement.decode(replacements).count.formatted())
                    }
                    NavigationLink { WordCountView() } label: {
                        row("Words dictated", "number", (banglaWords + englishWords).formatted())
                    }
                }
                Section("Keyboard and app") {
                    NavigationLink { TryView() } label: { row("Try the keyboard", "keyboard") }
                    NavigationLink { SetupView() } label: { row("Keyboard setup", "gearshape") }
                    NavigationLink { PrivacyView() } label: { row("Privacy and stored data", "hand.raised") }
                    NavigationLink { AboutView() } label: { row("About and credits", "info.circle") }
                }
            }
            .navigationTitle("TinyVoice")
            .toolbar(.hidden, for: .navigationBar)  // the logo row is the title
            .overlay(alignment: .top) {  // keeps scrolled text from showing behind the clock
                Color.clear.frame(height: 0).background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: .top)
            }
            .onAppear { isSetUp = Bridge.keyboardHasRun }
            .onChange(of: scenePhase) { isSetUp = Bridge.keyboardHasRun }
        }
    }

    private var header: some View {
        Section {
            HStack(spacing: 14) {
                Logo(size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("TinyVoice").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text("Type by voice, offline").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
    }

    private func row(_ title: String, _ icon: String, _ value: String? = nil) -> some View {
        LabeledContent { if let value { Text(value) } } label: { Label(title, systemImage: icon) }
    }
}

private struct MicrophoneSection: View {
    @EnvironmentObject private var service: DictationService
    @AppStorage("language") private var language = Language.bangla
    @AppStorage(DictationService.idleKey) private var idleMinutes = DictationService.defaultIdleMinutes

    private var isOn: Binding<Bool> {
        Binding { service.state.phase != .off } set: { on in
            if on { Task { await service.startSession(language) } } else { service.endSession() }
        }
    }

    var body: some View {
        Section {
            Toggle(isOn: isOn) {
                Label("Microphone", systemImage: isOn.wrappedValue ? "mic.fill" : "mic.slash")
            }
            Picker(selection: $idleMinutes) {
                ForEach(DictationService.idleChoices, id: \.self) { Text(Self.duration($0)).tag($0) }
            } label: {
                Label("Turn off after", systemImage: "timer")
            }
            if let error = service.state.error { Text(error).foregroundStyle(.red) }
        } footer: {
            Text(isOn.wrappedValue
                 ? "Ready. Use the TinyVoice keyboard in any app. The microphone turns off after \(Self.duration(idleMinutes)) without use."
                 : "Turns on when you tap the mic on the keyboard. Sound is only transcribed while you dictate, and is never saved.")
        }
    }

    private static func duration(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
