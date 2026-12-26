import Foundation

/// A conservative local pass for an explicitly rejected fact followed immediately
/// by another fact of the same kind. No guesses, external model or global replacement.
public enum ExplicitFactRepair {
    private static let days = [
        "fr": "lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche",
        "en": "monday|tuesday|wednesday|thursday|friday|saturday|sunday"
    ]
    private static let months = [
        "fr": "janvier|février|mars|avril|mai|juin|juillet|août|septembre|octobre|novembre|décembre",
        "en": "january|february|march|april|may|june|july|august|september|october|november|december"
    ]
    private static let spoken = [
        "fr": "zéro|un|une|deux|trois|quatre|cinq|six|sept|huit|neuf|dix|onze|douze|treize|quatorze|quinze|seize|vingt",
        "en": "zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty"
    ]

    public static func apply(_ text: String, language: String?) -> String {
        guard let language = TranscriptCleaner.languageCode(of: text, language: language),
              let weekdays = days[language], let month = months[language], let words = spoken[language] else { return text }
        let cue = language == "fr"
            ? "pardon|non|je veux dire|plutôt|désolé(?:e)?"
            : "sorry|no|wait no|i mean|scratch that"
        // Require two comma-separated sides so a decimal comma, spoken apology,
        // meaningful "no", question/answer or a new sentence is not a correction.
        let separator = "[ \\t]*,[ \\t]*(?:\(cue))[ \\t]*,[ \\t]*"
        let number = "(?:[0-9]+(?:[.,][0-9]+)?|\(words))"
        let clock = language == "fr"
            ? "(?:[0-9]{1,2}:[0-9]{2}|\(number)[ \\t]*(?:h|heures?)(?:[ \\t]*[0-9]{1,2})?)"
            : "(?:[0-9]{1,2}:[0-9]{2}(?:[ \\t]*(?:am|pm))?|\(number)[ \\t]*(?:am|pm|o’clock|o'clock)|noon|midnight)"
        let date = language == "fr" ? "(?:[0-9]{1,2}[ \\t]+(?:\(month)))"
            : "(?:(?:\(month))[ \\t]+[0-9]{1,2}(?:st|nd|rd|th)?)"
        let categories = [date, clock, "(?:\(weekdays))", number]
        var result = text
        // Bound repeated repairs and keep the original intent around the paired span.
        for _ in 0..<32 {
            var replaced = false
            for value in categories {
                // Refuse the middle of a path, identifier, phone, decimal or actual timestamp.
                let pattern = "(?<![\\p{L}\\p{M}\\p{N}_:/@.-])(\(value))\(separator)(\(value))(?![\\p{L}\\p{M}\\p{N}_:/@-]|[.,][0-9])"
                guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                      let match = regex.firstMatch(in: result, range: NSRange(result.startIndex..., in: result)),
                      let whole = Range(match.range, in: result),
                      let new = Range(match.range(at: 2), in: result) else { continue }
                // Standalone lists such as “Tuesday, I mean, Wednesday” have no
                // context proving the two values fill the same slot.
                guard result[..<whole.lowerBound].contains(where: \.isLetter) else { continue }
                let replacement = String(result[new])
                result.replaceSubrange(whole, with: replacement)
                replaced = true
                break
            }
            if !replaced { break }
        }
        return result
    }
}
