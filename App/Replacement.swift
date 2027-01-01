import Foundation

/// A word or phrase the recognizer gets wrong, and what to type instead.
struct Replacement: Codable, Identifiable, Equatable {
    static let key = "replacements"

    var id = UUID()
    var find: String
    var replace: String

    static func decode(_ data: Data) -> [Replacement] { (try? JSONDecoder().decode([Replacement].self, from: data)) ?? [] }
    static func encode(_ list: [Replacement]) -> Data { (try? JSONEncoder().encode(list)) ?? Data() }
    static func load() -> [Replacement] { decode(UserDefaults.standard.data(forKey: key) ?? Data()) }

    /// Dictating into the field adds a full stop, which is not part of the word.
    static func cleanFind(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "।.,?!")))
    }

    /// Same text for matching: ignores case, and how letters such as য় are stored.
    static func normalized(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// Applies all replacements in one pass, so the result of one never triggers another.
struct Replacer {
    private let regex: NSRegularExpression?
    private let rules: [String: Replacement]

    init(_ list: [Replacement]) {
        let usable = list.filter { !Replacement.normalized($0.find).isEmpty }
        rules = Dictionary(usable.map { (Replacement.normalized($0.find), $0) }, uniquingKeysWith: { $1 })
        // Longest first: "tiny voice" wins over "tiny".
        let options = rules.keys.sorted { $0.count > $1.count }.map {
            $0.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "\\s+")
        }
        // Whole words only. Bangla vowel signs are marks (M), not letters.
        let inWord = "[\\p{L}\\p{M}\\p{N}\\x{200C}\\x{200D}]"
        regex = options.isEmpty ? nil : try? NSRegularExpression(
            pattern: "(?<!\(inWord))(?:\(options.joined(separator: "|")))(?!\(inWord))", options: .caseInsensitive)
    }

    func apply(to text: String) -> String {
        guard let regex else { return text }
        let source = text.precomposedStringWithCanonicalMapping
        let matches = regex.matches(in: source, range: NSRange(source.startIndex..., in: source))
        guard !matches.isEmpty else { return text }
        var result = ""
        var end = source.startIndex
        for match in matches {
            guard let range = Range(match.range, in: source) else { continue }
            let found = source[range]
            result += source[end..<range.lowerBound]
            result += rules[Replacement.normalized(String(found))].map { Self.replacement($0, for: found) } ?? String(found)
            end = range.upperBound
        }
        return result + source[end...]
    }

    /// Keeps the capital at the start of a sentence, unless the user wrote the rule with one.
    private static func replacement(_ rule: Replacement, for found: Substring) -> String {
        guard found.first?.isUppercase == true, rule.find.first?.isLowercase == true else { return rule.replace }
        return rule.replace.prefix(1).uppercased() + rule.replace.dropFirst()
    }
}
