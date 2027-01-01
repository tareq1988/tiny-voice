import Foundation

enum EnglishKeys {
    static let base = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"],
    ]
    static let shifted = base.map { $0.map { $0.uppercased() } }
    static let symbols = [
        digits,
        ["@", "#", "$", "%", "&", "-", "+", "(", ")", "/"],
        ["*", "\"", "'", ":", ";", "!", "=", "_"],
    ]
    /// Long press on the top row.
    static let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]

    /// Whether the next letter should be a capital.
    static func startsSentence(before: String?) -> Bool {
        guard let before, let last = before.last else { return true }
        if last.isNewline { return true }
        guard last == " ", let end = before.last(where: { $0 != " " }) else { return before.allSatisfy { $0 == " " } }
        return end.isNewline || ".?!।".contains(end)
    }
}
