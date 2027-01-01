import XCTest

/// Checks the rules directly, without the app.
final class ReplacerTests: XCTestCase {
    private func run(_ text: String, _ rules: [(String, String)]) -> String {
        Replacer(rules.map { Replacement(find: $0.0, replace: $0.1) }).apply(to: text)
    }

    func testWholeWordsOnly() {
        XCTAssertEqual(run(" আমি কর করা কর।", [("কর", "করি")]), " আমি করি করা করি।")
        XCTAssertEqual(run(" কি ক", [("ক", "খ")]), " কি খ", "a vowel sign belongs to the word")
        XCTAssertEqual(run(" cat concat cat's", [("cat", "dog")]), " dog concat dog's")
    }

    func testStoredFormsMatch() {
        let one = "\u{09B8}\u{09AE}\u{09DF}", two = "\u{09B8}\u{09AE}\u{09AF}\u{09BC}"  // সময়
        XCTAssertEqual(run(" \(one) \(two)", [(one, "ক")]), " ক ক")
        XCTAssertEqual(run(" \(one) \(two)", [(two, "ক")]), " ক ক")
        XCTAssertEqual(Array(run(one, [("খ", "ক")]).unicodeScalars), Array(one.unicodeScalars), "no match: unchanged")
    }

    func testPhrases() {
        XCTAssertEqual(run(" I use tiny voice, tiny.", [("tiny", "small"), ("tiny  voice", "TinyVoice")]), " I use TinyVoice, small.")
        XCTAssertEqual(run(" a b", [("a", "b"), ("b", "a")]), " b a", "one pass")
    }

    func testCapitals() {
        XCTAssertEqual(run(" Teh end, teh", [("teh", "the")]), " The end, the")
        XCTAssertEqual(run(" Tarek", [("Tarek", "tareq")]), " tareq")
    }

    func testSpecialCharacters() {
        XCTAssertEqual(run(" a.b axb", [("a.b", "$1\\0")]), " $1\\0 axb")
        XCTAssertEqual(run(" x", []), " x")
        XCTAssertEqual(run(" x", [(" ", "y")]), " x")
        XCTAssertEqual(Replacement.cleanFind(" হ্যাজেল্ট। "), "হ্যাজেল্ট")
    }
}
