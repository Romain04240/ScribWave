// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Testing
@testable import BetterWisprCore

@Suite("ScribWave name in dictation")
struct ScribWaveNameTests {
    @Test(arguments: [
        ("Je commence à dicter un message avec scriptwave.", "fr", "Je commence à dicter un message avec ScribWave."),
        ("Je dicte avec ScreamWave.", "fr", "Je dicte avec ScribWave."),
        ("I dictate with SCREAMWAVE.", "en", "I dictate with ScribWave."),
        ("I dictate with ScriptWave.", "en", "I dictate with ScribWave."),
    ])
    func dictationOutputCorrectsObservedNamesByDefault(source: String, language: String, expected: String) {
        let settings = AppSettings()
        #expect(settings.correctScribWaveName)
        let recognized = TranscriptCleaner.clean(source, language: language)
        let corrected = VocabularyProcessor.correctedDictation([], settings: settings, in: recognized)
        #expect(corrected.text == expected)
        #expect(corrected.fixes == 1)
    }

    @Test func legacySettingsDefaultOnAndPersistedOptOutStaysOff() throws {
        let defaults = try JSONEncoder().encode(AppSettings())
        var legacy = try #require(JSONSerialization.jsonObject(with: defaults) as? [String: Any])
        legacy.removeValue(forKey: "correctScribWaveName")
        let legacyData = try JSONSerialization.data(withJSONObject: legacy)
        var settings = try JSONDecoder().decode(AppSettings.self, from: legacyData)
        #expect(settings.correctScribWaveName)
        let text = "I dictate with ScreamWave and scriptwave."
        #expect(VocabularyProcessor.correctedDictation([], settings: settings, in: text).text
                == "I dictate with ScribWave and ScribWave.")
        settings.correctScribWaveName = false
        let saved = try JSONEncoder().encode(settings)
        let reloaded = try JSONDecoder().decode(AppSettings.self, from: saved)
        #expect(!reloaded.correctScribWaveName)
        #expect(VocabularyProcessor.correctedDictation([], settings: reloaded, in: text).text == text)
    }

    @Test func ordinaryWordsAndAddressesStayIntact() {
        let text = """
            scream wave script wave ScreamWaveform ScriptWaveform scriptwave_1 pre-scriptwave
            ScriptWave.wav ScreamWave.com contact@scriptwave ScriptWave@example.org /scriptwave
            https://example.org/search?q=scriptwave https://example.org/#ScreamWave
            """
        let corrected = VocabularyProcessor.correctedDictation([], settings: AppSettings(), in: text)
        #expect(corrected.text == text)
        #expect(corrected.fixes == 0)
    }

    @Test func customEntriesTakePriorityWithoutCascading() {
        var settings = AppSettings()
        let named = VocabularyEntry(phrase: "ScreamWave", replacement: "ScreamWave Studio", learned: true)
        let alias = VocabularyEntry(phrase: "sound studio", replacement: "scriptwave")
        let personalPhrase = VocabularyEntry(phrase: "scriptwave project", replacement: "ScriptWave project")
        let text = "Visit ScreamWave and sound studio, then open scriptwave and the scriptwave project."
        #expect(VocabularyProcessor.correctedDictation([named, alias, personalPhrase], settings: settings, in: text).text
                == "Visit ScreamWave Studio and scriptwave, then open ScribWave and the ScriptWave project.")
        settings.replaceLearnedWords = false
        #expect(VocabularyProcessor.correctedDictation([named, alias, personalPhrase], settings: settings, in: text).text
                == "Visit ScreamWave and scriptwave, then open ScribWave and the ScriptWave project.")
        let chosenName = VocabularyEntry(phrase: "ScriptWave", replacement: "")
        #expect(VocabularyProcessor.correctedDictation([chosenName], settings: settings, in: "Open scriptwave.").text
                == "Open ScriptWave.")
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
