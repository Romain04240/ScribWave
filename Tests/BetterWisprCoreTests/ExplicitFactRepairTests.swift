import Testing
@testable import BetterWisprCore

@Test(arguments: [
    ("Le rendez-vous jeudi, pardon, vendredi à 10 heures.", "fr", "Le rendez-vous vendredi à 10 heures."),
    ("Meeting Thursday, sorry, Friday at 10.", "en", "Meeting Friday at 10."),
    ("Il faut 3, non, 5 ordinateurs et 2 écrans.", "fr", "Il faut 5 ordinateurs et 2 écrans."),
    ("Le rendez-vous à 9 heures, pardon, 11 heures et 2 personnes.", "fr", "Le rendez-vous à 11 heures et 2 personnes."),
    ("Meet at 9:30, sorry, 11:15 and bring 2 bags.", "en", "Meet at 11:15 and bring 2 bags."),
    ("Envoie le 3 décembre, pardon, 4 décembre.", "fr", "Envoie le 4 décembre."),
    ("I need three, sorry, five, no, six cards.", "en", "I need six cards."),
    ("On se voit jeudi et vendredi avec 3 personnes.", "fr", "On se voit jeudi et vendredi avec 3 personnes."),
    ("Tuesday, I mean, Wednesday", "en", "Tuesday, I mean, Wednesday"),
    ("Il est 3,5 et 7,25.", "fr", "Il est 3,5 et 7,25."),
    ("Meet at 5? No, at 6.", "en", "Meet at 5? No, at 6."),
    ("I asked Alex Alex about both files.", "en", "I asked Alex Alex about both files."),
    ("Part X3, sorry, 5 is not a part code.", "en", "Part X3, sorry, 5 is not a part code.")
])
func explicitlyCorrectedFactsKeepOnlyTheLastValueAndUnrelatedValuesStay(input: String, language: String, expected: String) {
    let cleaned = TranscriptCleaner.clean(input, language: language)
    #expect(ExplicitFactRepair.apply(cleaned, language: language) == expected)
}

@Test func factualEditsCannotBecomeAutomaticVocabularySubstitutions() {
    for (heard, corrected) in [("Tuesday", "Thursday"), ("vendredi", "mercredi"), ("dix", "six"), ("10:30", "11:30")] {
        #expect(CorrectionLearner.corrections(from: heard, to: corrected).isEmpty)
        #expect(CorrectionDecision.replacementAndVocabulary(heard: heard, corrected: corrected).entry() == nil)
        #expect(CorrectionDecision.replacementOnly(heard: heard, corrected: corrected).entry() == nil)
        #expect(CorrectionDecision.vocabularyOnly(corrected).entry() == nil)
    }
    #expect(!CorrectionLearner.corrections(from: "Alex", to: "Alec").isEmpty)
    #expect(CorrectionDecision.vocabularyOnly("Élodie").entry()?.phrase == "Élodie")
}
