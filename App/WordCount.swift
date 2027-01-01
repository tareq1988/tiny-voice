import SwiftUI

/// How many words were dictated in each language. Only the totals are kept, never the words.
enum WordCount {
    static func key(_ language: Language) -> String { "words.\(language.rawValue)" }

    static func add(_ text: String, _ language: Language) {
        let defaults = UserDefaults.standard
        defaults.set(defaults.integer(forKey: key(language)) + words(in: text), forKey: key(language))
    }

    /// Punctuation standing alone is not a word.
    static func words(in text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).filter { $0.contains { $0.isLetter || $0.isNumber } }.count
    }
}

struct WordCountView: View {
    @AppStorage(WordCount.key(.bangla)) private var bangla = 0
    @AppStorage(WordCount.key(.english)) private var english = 0

    var body: some View {
        Form {
            Section {
                row(.bangla, bangla)
                row(.english, english)
            } footer: {
                Text("Only these totals are kept, on this iPhone. Typed words are not counted.")
            }
            Button("Reset word counts", role: .destructive) { (bangla, english) = (0, 0) }
                .disabled(bangla + english == 0)
        }
        .navigationTitle("Words dictated")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ language: Language, _ count: Int) -> some View {
        LabeledContent(language.title, value: count.formatted())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(language.title) words")
            .accessibilityValue(count.formatted())
    }
}
