import Foundation

enum BanglaKeys {
    /// The signs most often needed to repair a dictated word, left and right of the mic.
    static let left = [["া", "ি", "ী"], ["ু", "ূ", "ৃ"]]
    static let right = [["ে", "ৈ", "ো"], ["ৌ", "্"]]  // delete fills the last place

    /// Same positions as Gboard's Bangla layout (based on InScript).
    static let base = [
        ["ৌ", "ৈ", "া", "ী", "ূ", "ব", "হ", "গ", "দ", "জ", "ড"],
        ["ো", "ে", "্", "ি", "ু", "প", "র", "ক", "ত", "চ", "ট"],
        ["ং", "ম", "ন", "ল", "স", "শ", "য", "্য"],
    ]
    static let shifted = [
        ["ঔ", "ঐ", "আ", "ঈ", "ঊ", "ভ", "ঙ", "ঘ", "ধ", "ঝ", "ঢ"],
        ["ও", "এ", "অ", "ই", "উ", "ফ", "\u{09A1}\u{09BC}", "খ", "থ", "ছ", "ঠ"],
        ["ঁ", "ঃ", "ণ", "ৃ", "ৎ", "ষ", "\u{09AF}\u{09BC}", "ঞ"],
    ]
    static let symbols = [
        digits,
        ["@", "#", "৳", "%", "&", "-", "+", "(", ")", "/"],
        ["*", "\"", "'", ":", ";", "!", "=", "ঋ", "\u{09A2}\u{09BC}"],
    ]
    /// Long press on the top row, as in Gboard.
    static let digits = ["১", "২", "৩", "৪", "৫", "৬", "৭", "৮", "৯", "০"]

    private static let vowelSigns = Set("\u{09BE}\u{09BF}\u{09C0}\u{09C1}\u{09C2}\u{09C3}\u{09C7}\u{09C8}\u{09CB}\u{09CC}".unicodeScalars)

    /// A letter carries at most one vowel sign, so typing a sign after another one
    /// means "correct it". Returns the last character without its old sign, or nil
    /// when `key` should simply be typed.
    static func baseToResign(typing key: String, before: String?) -> String? {
        guard let sign = key.unicodeScalars.first, key.unicodeScalars.count == 1, vowelSigns.contains(sign),
              let last = before?.last, let old = last.unicodeScalars.last, vowelSigns.contains(old),
              last.unicodeScalars.count > 1 else { return nil }
        return String(String.UnicodeScalarView(last.unicodeScalars.dropLast()))
    }
}
