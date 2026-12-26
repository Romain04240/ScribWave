import Foundation
import BetterWisprCore

/// Final text only. The live recording preview remains read-only.
struct DictationReview: Equatable {
    enum Action: Equatable { case automatic, copy, cancel }
    struct Decision: Equatable {
        let action: Action
        let text: String
        let wasReviewed: Bool
    }

    let original: String
    var text: String
    private(set) var expanded = false
    private(set) var wasReviewed = false
    private(set) var consumed = false

    init(text: String) {
        original = text
        self.text = text
    }

    mutating func setInteraction(active: Bool) {
        guard !consumed else { return }
        expanded = active
        wasReviewed = wasReviewed || active
    }

    mutating func finish(_ action: Action) -> Decision? {
        guard !consumed, action != .automatic || !expanded else { return nil }
        guard action == .cancel || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        consumed = true
        return Decision(action: action, text: text, wasReviewed: wasReviewed)
    }
}

/// Resolves only delivery intent. PasteFocus must still prove the initial AX anchor.
struct ReviewDeliveryPolicy: Equatable {
    let wantsPaste: Bool
    let wantsCopy: Bool
    let canAutoSend: Bool
    let mayLearnLocally: Bool

    init(decision: DictationReview.Decision?, automaticPaste: Bool, copyToClipboard: Bool,
         localReviewLearning: Bool, unchangedLanguage: Bool) {
        let automatic = decision == nil || decision?.action == .automatic
        let interacted = decision?.wasReviewed == true
        wantsPaste = automatic && automaticPaste
        wantsCopy = automatic ? copyToClipboard : decision?.action == .copy
        canAutoSend = automatic && !interacted && wantsPaste
        mayLearnLocally = wantsPaste && interacted && localReviewLearning && unchangedLanguage
    }

    /// Missing original evidence permits copy, never an attempt at a new field.
    func mayAttemptPaste(anchorAvailable: Bool) -> Bool { wantsPaste && anchorAvailable }
}

enum ReviewVocabularyPhrase {
    /// Follow the existing 100-character vocabulary bound; short, single-line personal spellings.
    static func validated(_ selected: String) -> String? {
        let spelling = selected.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        guard !spelling.isEmpty, spelling.count <= 100,
              !spelling.unicodeScalars.contains(where: CharacterSet.newlines.contains) else { return nil }
        return spelling
    }

    /// Re-reading may change facts, not just spellings. Only boost close, name-like
    /// spellings; never create a global substitution from these edits.
    static func localLearning(from original: String, to edited: String) -> [CorrectionDecision] {
        guard original.count <= 4_000, edited.count <= 4_000,
              original.split(whereSeparator: \.isWhitespace).count <= 250,
              edited.split(whereSeparator: \.isWhitespace).count <= 250 else { return [] }
        let calendarWords = Set("monday tuesday wednesday thursday friday saturday sunday lundi mardi mercredi jeudi vendredi samedi dimanche january february march april may june july august september october november december janvier février mars avril mai juin juillet août septembre octobre novembre décembre".split(separator: " ").map(String.init))
        return CorrectionLearner.corrections(from: original, to: edited).compactMap { change in
            guard let spelling = validated(change.corrected), spelling.first?.isUppercase == true,
                  !spelling.contains(where: \.isNumber), !calendarWords.contains(spelling.lowercased()) else { return nil }
            return .vocabularyOnly(spelling)
        }
    }

    static func entry(for selected: String, existing: [VocabularyEntry]) -> VocabularyEntry? {
        guard let spelling = validated(selected), existing.count < 200,
              !existing.contains(where: {
                  $0.phrase.precomposedStringWithCanonicalMapping.caseInsensitiveCompare(spelling) == .orderedSame
              }) else { return nil }
        return VocabularyEntry(phrase: spelling, replacement: "")
    }
}
