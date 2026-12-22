// Sprache der Oberflaeche: Deutsch, wenn die erste Systemsprache Deutsch ist, sonst Englisch.
import Foundation

enum Language {
    static var isGerman = isGerman(Locale.preferredLanguages.first)

    /// Nur "de" und "de-...", nicht andere Sprachcodes, die mit "de" anfangen.
    private static func isGerman(_ code: String?) -> Bool { code == "de" || code?.hasPrefix("de-") == true }
}

func tr(_ german: String, _ english: String) -> String { Language.isGerman ? german : english }
