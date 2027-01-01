import Foundation

/// The user picks one of these before speaking; the engine never guesses.
enum Language: String, Codable, CaseIterable, Identifiable {
    case bangla = "bn"
    case english = "en"

    var id: String { rawValue }
    var title: String { self == .bangla ? "বাংলা" : "English" }
    var modelName: String { self == .bangla ? "bn" : "en-ru-uk" }
}
