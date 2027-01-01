import Foundation

/// Decides which part of an utterance's growing text still has to be typed.
struct Insertion {
    let utterance: UUID
    private var inserted = 0

    init(utterance: UUID) { self.utterance = utterance }

    /// `before` is the text already left of the cursor.
    mutating func next(from state: Bridge.State, before: String?) -> String? {
        guard state.utterance == utterance else { return nil }
        // Count scalars, not characters: Bangla vowel signs can merge with the previous character.
        let scalars = state.committed.unicodeScalars
        guard scalars.count > inserted else { return nil }
        var text = String(String.UnicodeScalarView(scalars.dropFirst(inserted)))
        let isFirst = inserted == 0
        inserted = scalars.count
        if isFirst, before?.last?.isWhitespace ?? true { text = String(text.drop { $0 == " " }) }
        return text.isEmpty ? nil : text
    }
}
