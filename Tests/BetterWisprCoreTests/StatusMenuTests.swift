// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import Foundation
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@MainActor
struct StatusMenuTests {
    @Test func statusButtonRoutesPrimaryAndContextClicksSeparately() {
        #expect(StatusMenuController.Interaction(eventType: .leftMouseUp) == .dashboard)
        #expect(StatusMenuController.Interaction(eventType: nil) == .dashboard)
        #expect(StatusMenuController.Interaction(eventType: .rightMouseUp) == .menu)
        #expect(StatusMenuController.Interaction(eventType: .leftMouseUp, modifiers: .control) == .menu)
    }

    @Test func nativeMenuKeepsControlsAndShowsShortcutWithoutRegisteringIt() throws {
        _ = NSApplication.shared
        let workspace = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: workspace) }
        let model = AppModel(store: LocalStore(directory: workspace), startsServices: false)
        model.settings.shortcut = .f5
        let controller = StatusMenuController(model: model) { Issue.record("Opening the dashboard is a separate action.") }
        let menu = controller.makeMenu()
        let items = menu.items.filter { !$0.isSeparatorItem }
        #expect(items.map(\.title).prefix(2) == [L10n.tr("Microphone"), L10n.tr("Model")])
        let dictate = try #require(items.first { $0.attributedTitle?.string.hasPrefix(L10n.tr("Start Dictation") + "\t") == true })
        let hint = try #require(dictate.attributedTitle)
        #expect(hint.string == L10n.tr("Start Dictation") + "\tF5")
        #expect(dictate.keyEquivalent.isEmpty)
        let layout = try #require(hint.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
        #expect(layout.tabStops.first?.alignment == .right)

        let translation = try #require(items.first { $0.title == L10n.tr("Translate next dictation") }?.submenu)
        let choice = try #require(translation.items.firstIndex { $0.title == TranslationLanguageChoices.name(for: "fr") })
        translation.performActionForItem(at: choice)
        #expect(model.nextTranslationLanguage == "fr")
        #expect(controller.makeMenu().items.contains { $0.title == L10n.tr("Translate next dictation to %@", TranslationLanguageChoices.name(for: "fr")) })
        #expect(translation.items.first?.title == L10n.tr("Say the translation language first"))

        for redundant in ["Open Dashboard", "Settings…", "Contributors", "What’s New", "Check for Updates…"] {
            #expect(!items.contains { $0.title == L10n.tr(redundant) })
        }
        #expect(items.count == 6)
        #expect(items.last?.title == L10n.tr("Quit ScribWave"))
    }

    @Test func menuExposesSilentPasteRecoveryWithoutRevealingDictationText() throws {
        _ = NSApplication.shared
        let workspace = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: workspace) }
        let model = AppModel(store: LocalStore(directory: workspace), startsServices: false)
        model.settings.soundEffects = false
        let controller = StatusMenuController(model: model) {}
        #expect(!controller.makeMenu().items.contains { $0.title == L10n.tr("Recover Dictations") })

        model.phase = .transcribing
        model.keepDictationForSilentPasteRecovery("Synthetic private text")
        #expect(!model.showsTranscriptCapsule)
        #expect(model.cardCountdown == nil)
        let recovery = try #require(controller.makeMenu().items.first { $0.title == L10n.tr("Recover Dictations") }?.submenu)
        #expect(recovery.items.map(\.title) == [L10n.tr("Copy dictation %@ from this session", "1")])
        #expect(model.pasteRecoveryCopies == ["Synthetic private text"])
        #expect(model.phase == .idle)
    }

}
