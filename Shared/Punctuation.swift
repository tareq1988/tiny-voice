import Foundation

/// Tapping a mark corrects what is before the cursor: dictation always ends a
/// sentence, so "text।" followed by "," should give "text," and not "text।,".
enum Punctuation {
    private static let marks: Set<Character> = ["।", ".", ",", "?", "!"]

    /// How many characters to delete before typing `mark`.
    static func deletions(for mark: Character, before: String?) -> Int {
        guard let before else { return 0 }
        let spaces = before.reversed().prefix { $0 == " " }.count
        guard let last = before.dropLast(spaces).last, !last.isNewline else { return 0 }
        // The same mark again is deliberate, as in "...".
        return spaces + (marks.contains(last) && last != mark ? 1 : 0)
    }
}
