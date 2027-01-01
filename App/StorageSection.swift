import SwiftUI

/// Shows what the app keeps, counted from what is really there, and clears it.
struct StorageSection: View {
    @EnvironmentObject private var service: DictationService
    @State private var recordings = 0

    private var texts: Int { service.state.committed.isEmpty ? 0 : 1 }

    var body: some View {
        Section {
            row("Voice recordings", recordings)
            row("Dictated texts", texts)
            Button("Clear stored data", role: .destructive) {
                service.clearText()
                Self.recordingFiles().forEach { try? FileManager.default.removeItem(at: $0) }
                recordings = Self.recordingFiles().count
            }
            .disabled(texts + recordings == 0 || service.state.phase == .listening || service.state.phase == .finishing)
        } header: {
            Text("Stored on this iPhone")
        } footer: {
            Text("Your voice is never saved. Only the last dictated text is kept, until your next dictation or until the microphone turns off.")
        }
        .onAppear { recordings = Self.recordingFiles().count }
    }

    private func row(_ title: String, _ count: Int) -> some View {
        LabeledContent(title, value: count.formatted())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(count.formatted())
    }

    /// The app never records to a file. Looking proves it, rather than printing a fixed zero.
    private static func recordingFiles() -> [URL] {
        let manager = FileManager.default
        let folders = [URL(fileURLWithPath: NSHomeDirectory()),
                       manager.containerURL(forSecurityApplicationGroupIdentifier: Bridge.appGroup)].compactMap { $0 }
        let types: Set = ["wav", "caf", "m4a", "aac", "aiff", "mp3"]
        return folders.flatMap { folder in
            (manager.enumerator(at: folder, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? [])
                .filter { types.contains($0.pathExtension.lowercased()) }
        }
    }
}
