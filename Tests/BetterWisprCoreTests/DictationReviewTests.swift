import Foundation
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

private let syntheticTranscript = Transcript(text: "Romain jeudi à 10 heures", rawText: "Romain jeudi à dix heures",
                                             duration: 2, modelName: "Fixture", language: "fr")

@Test func editedReviewWaitsForInsertAndNeverConsumesTwice() {
    var review = DictationReview(text: syntheticTranscript.text, hasOriginalTarget: true)
    review.setInteraction(active: true)
    review.text = "Romain vendredi à 11 heures"
    #expect(review.finish(.automatic) == nil)
    review.setInteraction(active: false)
    #expect(review.finish(.automatic) == nil)
    let decision = review.finish(.insert)
    #expect(decision?.action == .insert)
    #expect(decision?.text == "Romain vendredi à 11 heures")
    #expect(decision?.wasReviewed == true)
    #expect(review.finish(.automatic) == nil)
    #expect(review.finish(.copy) == nil)
    #expect(review.finish(.insert) == nil)
    #expect(review.original == syntheticTranscript.text)
}

@Test func anUntouchedPreviewCanDeliverOnceAndCancellationKeepsOriginal() {
    var automatic = DictationReview(text: "Hello")
    #expect(automatic.finish(.automatic)?.wasReviewed == false)
    #expect(automatic.finish(.cancel) == nil)
    var cancelled = DictationReview(text: "Bonjour")
    cancelled.text = "   "
    #expect(cancelled.finish(.automatic) == nil)
    #expect(cancelled.finish(.copy) == nil)
    #expect(cancelled.finish(.cancel)?.action == .cancel)
    #expect(cancelled.original == "Bonjour")
}

@Test func reviewDeliveryRespectsAutomaticPasteAndExplicitLocalLearning() {
    var review = DictationReview(text: "Original", hasOriginalTarget: true)
    var untouched = DictationReview(text: "Original")
    let denied = ReviewDeliveryPolicy(decision: untouched.finish(.automatic), automaticPaste: false, copyToClipboard: false,
                                      localReviewLearning: true, unchangedLanguage: true)
    #expect(!denied.wantsPaste)
    #expect(!denied.wantsCopy)
    #expect(!denied.mayLearnLocally)
    review.text = "Edited"
    let decision = review.finish(.insert)
    let allowed = ReviewDeliveryPolicy(decision: decision, automaticPaste: false, copyToClipboard: false,
                                       localReviewLearning: true, unchangedLanguage: true)
    #expect(allowed.wantsPaste)
    #expect(!allowed.canAutoSend)
    #expect(allowed.mayLearnLocally)
    #expect(!allowed.mayAttemptPaste(anchorAvailable: false))
    #expect(allowed.mayAttemptPaste(anchorAvailable: true))
    #expect(!ReviewDeliveryPolicy(decision: decision, automaticPaste: true, copyToClipboard: false,
                                 localReviewLearning: false, unchangedLanguage: true).mayLearnLocally)
    #expect(!ReviewDeliveryPolicy(decision: decision, automaticPaste: true, copyToClipboard: false,
                                 localReviewLearning: true, unchangedLanguage: false).mayLearnLocally)
    var copy = DictationReview(text: "Original")
    let explicitCopy = ReviewDeliveryPolicy(decision: copy.finish(.copy), automaticPaste: true, copyToClipboard: false,
                                           localReviewLearning: true, unchangedLanguage: true)
    #expect(explicitCopy.wantsCopy)
    #expect(!explicitCopy.wantsPaste)
    #expect(!explicitCopy.mayLearnLocally)
}

@Test func reviewSettingsMigrateToThreeSecondsAndExplicitLocalLearningOff() throws {
    let encoded = try JSONEncoder().encode(AppSettings())
    var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    object.removeValue(forKey: "dictationReviewDelay")
    object.removeValue(forKey: "learnReviewedCorrections")
    let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(decoded.dictationReviewDelay == 3)
    #expect(!decoded.learnReviewedCorrections)
    object["dictationReviewDelay"] = 0
    object["learnReviewedCorrections"] = true
    let immediate = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(immediate.dictationReviewDelay == 0)
    #expect(immediate.learnReviewedCorrections)
    object["dictationReviewDelay"] = -100
    let invalid = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(invalid.dictationReviewDelay == 3)
}

@Test func reviewVocabularyKeepsExactPersonalSpellingWithoutArbitraryReplacement() throws {
    let existing = [VocabularyEntry(phrase: "Élodie", replacement: "")]
    let name = try #require(ReviewVocabularyPhrase.entry(for: " Maurice Blanc ", existing: existing))
    #expect(name.phrase == "Maurice Blanc")
    #expect(name.replacement.isEmpty)
    #expect(!name.learned)
    #expect(ReviewVocabularyPhrase.entry(for: "éLODIE", existing: existing) == nil)
    #expect(ReviewVocabularyPhrase.entry(for: "E\u{301}lodie", existing: existing) == nil)
    #expect(ReviewVocabularyPhrase.entry(for: "Jean-Paul", existing: existing)?.phrase == "Jean-Paul")
    #expect(ReviewVocabularyPhrase.entry(for: "l’été", existing: existing)?.phrase == "l’été")
    #expect(ReviewVocabularyPhrase.entry(for: "a\nb", existing: existing) == nil)
    #expect(ReviewVocabularyPhrase.entry(for: "   ", existing: existing) == nil)
    #expect(ReviewVocabularyPhrase.entry(for: String(repeating: "a", count: 101), existing: existing) == nil)
    #expect(ReviewVocabularyPhrase.entry(for: "Élodie", existing: [])?.phrase == "Élodie")
    #expect(VocabularyProcessor.apply([name], to: "Another Maurice and Blanc.") == "Another Maurice and Blanc.")
}

@Test func reviewSelectionRejectsInvalidOrOverflowingRanges() {
    #expect(ReviewPasteSelection(location: 0, length: 0) != nil)
    #expect(ReviewPasteSelection(location: -1, length: 0) == nil)
    #expect(ReviewPasteSelection(location: Int.max, length: 1) == nil)
    #expect(ReviewPasteSelection(location: 3, length: 1) != ReviewPasteSelection(location: 4, length: 0))
}

@Test @MainActor func realReviewCountdownResumesWithoutEditsButStopsAfterTyping() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(store: LocalStore(directory: directory), startsServices: false)
    let task = Task { await model.awaitDictationReview(syntheticTranscript, seconds: 3, saveHistory: false, hasOriginalTarget: true) }
    for _ in 0..<100 where model.phase != .reviewing { await Task.yield() }
    try #require(model.phase == .reviewing)
    let originalDeadline = try #require(model.cardDeadline)
    model.setReviewPointer(true)
    #expect(model.reviewExpanded)
    #expect(model.cardDeadline == nil)
    model.dismissExpiredCard(at: originalDeadline.advanced(by: .seconds(1)))
    #expect(model.phase == .reviewing)
    model.setReviewEditorFocused(true)
    model.setReviewPointer(false)
    #expect(model.reviewExpanded)
    #expect(model.cardDeadline == nil)
    model.setReviewMenuTracking(true)
    model.setReviewEditorFocused(false)
    #expect(model.reviewExpanded)
    model.setReviewMenuTracking(false)
    #expect(!model.reviewExpanded)
    let resumed = try #require(model.cardDeadline)
    model.dismissExpiredCard(at: resumed.advanced(by: .milliseconds(-1)))
    #expect(model.phase == .reviewing)
    model.editDictationReview("Romain samedi")
    model.setReviewPointer(true)
    model.setReviewPointer(false)
    model.editDictationReview(syntheticTranscript.text)
    #expect(model.dictationReview?.requiresConfirmation == true)
    #expect(model.cardCountdown == nil)
    model.dismissExpiredCard(at: resumed.advanced(by: .seconds(30)))
    #expect(model.phase == .reviewing)
    model.finishDictationReview(.insert)
    model.finishDictationReview(.copy)
    let decision = await task.value
    #expect(decision.action == .insert)
    #expect(decision.text == syntheticTranscript.text)
    #expect(decision.wasReviewed)
    #expect(model.dictationReview == nil)
    #expect(model.history.isEmpty) // delivery belongs to the calling transcribe operation
}

@Test @MainActor func reviewCancellationResolvesAnAwaitingFinalTextAndDoesNotLearn() async {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(store: LocalStore(directory: directory), startsServices: false)
    model.settings.saveHistory = false
    let task = Task { await model.awaitDictationReview(syntheticTranscript, seconds: 5, saveHistory: false) }
    while model.phase != .reviewing { await Task.yield() }
    model.setReviewPointer(true)
    model.dictationReview?.text = "Un autre message"
    model.discardRecording()
    #expect(await task.value.action == .cancel)
    #expect(model.phase == .idle)
    #expect(model.history.isEmpty)
    #expect(model.pasteRecoveryCopies == [syntheticTranscript.text, "Un autre message"])
    #expect(model.vocabulary.isEmpty)
}

@Test @MainActor func changedReviewTargetOffersCopyWithoutClaimingClipboardWrite() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(store: LocalStore(directory: directory), startsServices: false)
    model.settings.soundEffects = false
    var withoutAnchor = DictationReview(text: "Original")
    withoutAnchor.text = "Edited"
    #expect(withoutAnchor.finish(.insert) == nil)
    #expect(withoutAnchor.finish(.copy)?.text == "Edited")
    model.offerCopyAfterReviewInsertionFailed("Edited")
    let failure = try #require(model.failure)
    #expect(failure.clipboardText == "Edited")
    #expect(!failure.clipboardContainsText)
    #expect(!failure.offersPasteHelp)
    #expect(model.cardDeadline == nil)
    #expect(model.showsTranscriptCapsule)
}

@Test func editedPauseCheckpointsKeepTheLiteralPrefixAndAppendOnlyNewDictation() throws {
    var first = PausedDictationDraft(prefix: nil, recognition: "Mardi à 10 heures.", endFrame: 3_200)
    #expect(first.edit == nil)
    first.text = "Vendredi à 11 heures.\n"
    let checkpoint = try #require(first.edit)
    #expect(checkpoint.endFrame == 3_200)
    #expect(checkpoint.preview(appending: LiveTranscript(confirmed: "Apporter le dossier.", hypothesis: "Puis"))
        == LiveTranscript(confirmed: "Vendredi à 11 heures.\nApporter le dossier.", hypothesis: "Puis"))

    var second = PausedDictationDraft(prefix: checkpoint, recognition: "Apporter le dossier.", endFrame: 6_400)
    #expect(second.text == "Vendredi à 11 heures.\nApporter le dossier.")
    second.text += " Et le reçu."
    let finalEdit = try #require(second.edit)
    #expect(finalEdit.endFrame == 6_400)
    #expect(finalEdit.recognized == "Mardi à 10 heures. Apporter le dossier.")
    #expect(finalEdit.appending("Merci.") == "Vendredi à 11 heures.\nApporter le dossier. Et le reçu. Merci.")
}
