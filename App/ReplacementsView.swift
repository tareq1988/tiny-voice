import SwiftUI

struct ReplacementsView: View {
    @AppStorage(Replacement.key) private var data = Data()
    @State private var editing: Replacement?

    private var list: [Replacement] { Replacement.decode(data) }

    var body: some View {
        List {
            Section {
                ForEach(list) { item in
                    Button { editing = item } label: {
                        HStack {
                            Text(item.find).foregroundStyle(.secondary)
                            Image(systemName: "arrow.right").font(.footnote).foregroundStyle(.tertiary)
                            Text(item.replace)
                        }
                    }
                    .foregroundStyle(.primary)
                    .accessibilityLabel("\(item.find), replaced with \(item.replace)")
                }
                .onDelete { offsets in
                    var new = list
                    new.remove(atOffsets: offsets)
                    data = Replacement.encode(new)
                }
                Button("Add replacement", systemImage: "plus") { editing = Replacement(find: "", replace: "") }
            } footer: {
                Text("Used for dictated text only, in both languages, from your next dictation. Whole words must match: add other forms of a word separately. Kept on this iPhone.")
            }
        }
        .navigationTitle("Text replacements")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { item in
            ReplacementEditor(item: item) { save($0) }
        }
    }

    /// A rule for the same words replaces the old one.
    private func save(_ item: Replacement) {
        var new = list
        let words = Replacement.normalized(item.find)
        let index = new.firstIndex { $0.id == item.id } ?? new.firstIndex { Replacement.normalized($0.find) == words }
        if let index { new[index] = item } else { new.append(item) }
        new.removeAll { $0.id != item.id && Replacement.normalized($0.find) == words }
        data = Replacement.encode(new)
    }
}

private struct ReplacementEditor: View {
    @State var item: Replacement
    let save: (Replacement) -> Void
    @Environment(\.dismiss) private var dismiss

    private var cleaned: Replacement {
        Replacement(id: item.id, find: Replacement.cleanFind(item.find),
                    replace: item.replace.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("When dictation types") {
                    TextField("Wrong word or phrase", text: $item.find).accessibilityIdentifier("find")
                }
                Section("Replace it with") {
                    TextField("Correct word or phrase", text: $item.replace).accessibilityIdentifier("replace")
                }
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .navigationTitle("Replacement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(cleaned); dismiss() }
                        .disabled(cleaned.find.isEmpty || cleaned.replace.isEmpty)
                }
            }
        }
    }
}
