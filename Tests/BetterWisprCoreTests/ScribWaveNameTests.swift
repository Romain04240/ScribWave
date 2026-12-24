// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Testing
@testable import BetterWisprCore

@Suite("ScribWave name in dictation")
struct ScribWaveNameTests {
    @Test(arguments: [
        ("Je dicte avec ScreamWave.", "Je dicte avec ScribWave."),
        ("I dictate with ScreamWave.", "I dictate with ScribWave."),
    ])
    func exactCorrectionRequiresOptIn(source: String, expected: String) throws {
        let defaults = try JSONEncoder().encode(AppSettings())
        var legacy = try #require(JSONSerialization.jsonObject(with: defaults) as? [String: Any])
        legacy.removeValue(forKey: "correctScribWaveName")
        let legacyData = try JSONSerialization.data(withJSONObject: legacy)
        var settings = try JSONDecoder().decode(AppSettings.self, from: legacyData)
        #expect(!settings.correctScribWaveName)
        #expect(VocabularyProcessor.correctedDictation([], settings: settings, in: source).text == source)
        settings.correctScribWaveName = true
        let saved = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(AppSettings.self, from: saved).correctScribWaveName)
        let corrected = VocabularyProcessor.correctedDictation([], settings: settings, in: source)
        #expect(corrected.text == expected)
        #expect(corrected.fixes == 1)
    }

    @Test func ordinaryWordsAndAddressesStayIntact() {
        var settings = AppSettings()
        settings.correctScribWaveName = true
        let text = "scream wave Screamwave ScreamWaveform ScreamWave.com contact@ScreamWave ScreamWave@example.org /ScreamWave"
        let corrected = VocabularyProcessor.correctedDictation([], settings: settings, in: text)
        #expect(corrected.text == text)
        #expect(corrected.fixes == 0)
    }

    @Test func customEntriesTakePriorityWithoutCascading() {
        var settings = AppSettings()
        settings.correctScribWaveName = true
        let named = VocabularyEntry(phrase: "ScreamWave", replacement: "ScreamWave Studio", learned: true)
        let alias = VocabularyEntry(phrase: "sound studio", replacement: "ScreamWave")
        let text = "Visit ScreamWave and sound studio."
        #expect(VocabularyProcessor.correctedDictation([named, alias], settings: settings, in: text).text
                == "Visit ScreamWave Studio and ScreamWave.")
        settings.replaceLearnedWords = false
        #expect(VocabularyProcessor.correctedDictation([named, alias], settings: settings, in: text).text
                == "Visit ScreamWave and ScreamWave.")
        #expect(VocabularyProcessor.correctedDictation([alias], settings: settings, in: "Open sound studio.").text
                == "Open ScreamWave.")
    }

    @Test func recognitionHintIsLocalAndFollowsUserHints() {
        let personal = VocabularyEntry(phrase: "room", replacement: "Studio")
        let named = VocabularyEntry(phrase: "ScreamWave", replacement: "ScreamWave Studio")
        let duplicate = VocabularyEntry(phrase: "the dictation app", replacement: "ScribWave")
        #expect(VocabularyProcessor.dictationHints([personal], onDevice: true) == ["Studio", "ScribWave"])
        #expect(VocabularyProcessor.dictationHints([personal], onDevice: false) == ["Studio"])
        #expect(VocabularyProcessor.dictationHints([personal, named], onDevice: true) == ["Studio", "ScreamWave Studio"])
        #expect(VocabularyProcessor.dictationHints([duplicate], onDevice: true) == ["ScribWave"])
    }
}
