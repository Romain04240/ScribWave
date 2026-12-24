// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import Testing
@testable import BetterWisprCore

@MainActor
@Test(arguments: [false, true], [false, true])
func dictationMarksOnlyTemporaryLocalPastes(keepsCopy: Bool, isScreenSharing: Bool) throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let integration = FocusedAppIntegration(keepsCopy: keepsCopy)
    let temporary = !keepsCopy && !isScreenSharing
    #expect(try integration.stageClipboard("ScribWave test", on: pasteboard, isScreenSharing: isScreenSharing) == temporary)
    #expect(pasteboard.string(forType: .string) == "ScribWave test")
    #expect(pasteboard.types?.contains(ClipboardIntegration.transientType) == temporary)
}

@MainActor
@Test func restoringTemporaryPastePreservesOriginalAndNewerCopies() throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let integration = FocusedAppIntegration(keepsCopy: false)
    try ClipboardIntegration.write("Original copy", to: pasteboard)
    let original = try #require(FocusedAppIntegration.clipboardItems(pasteboard, pending: nil))

    _ = try integration.stageClipboard("ScribWave test", on: pasteboard, isScreenSharing: false)
    let stagedChange = pasteboard.changeCount
    FocusedAppIntegration.restoreClipboard(pasteboard, items: original, ifUnchanged: stagedChange)
    #expect(pasteboard.string(forType: .string) == "Original copy")

    _ = try integration.stageClipboard("Second dictation", on: pasteboard, isScreenSharing: false)
    let secondChange = pasteboard.changeCount
    try ClipboardIntegration.write("New test copy", to: pasteboard)
    let newerChange = pasteboard.changeCount
    FocusedAppIntegration.restoreClipboard(pasteboard, items: original, ifUnchanged: secondChange)
    #expect(pasteboard.changeCount == newerChange)
    #expect(pasteboard.string(forType: .string) == "New test copy")
}

@MainActor
@Test func pasteConfirmationReadsOnlyTheInsertedRangeInANativeTestEditor() async throws {
    _ = NSApplication.shared
    let editor = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 100))
    editor.string = "Brouillon : texte à remplacer."
    let original = (editor.string as NSString).range(of: "texte à remplacer.")
    editor.setSelectedRange(original)
    let originalLength = editor.string.utf16.count
    let dictation = "Bonjour ScribWave 🌊."
    var readRange: CFRange?
    var issued = 0
    let result = try await FocusedAppIntegration.issuePaste(into: { "Fixture editor" }) {
        issued += 1
        editor.insertText(dictation, replacementRange: editor.selectedRange())
        return nil
    } verify: {
        try await FocusedAppIntegration.waitForPaste(
            dictation, replacing: CFRange(location: original.location, length: original.length),
            previousCharacterCount: originalLength, characterCount: { editor.string.utf16.count }, stillCurrent: { true },
            selection: { CFRange(location: editor.selectedRange().location, length: editor.selectedRange().length) },
            insertedText: { range in
                readRange = range
                let value = editor.string as NSString
                return value.substring(with: NSRange(location: range.location, length: range.length))
            },
            wait: {}
        )
    }
    #expect(result == .pasted(into: "Fixture editor"))
    #expect(issued == 1)
    #expect(readRange?.location == original.location)
    #expect(readRange?.length == dictation.utf16.count)
    #expect(editor.string == "Brouillon : " + dictation)
}

@MainActor
@Test func pasteConfirmationTimesOutWithoutEvidenceAndRejectsStaleText() async throws {
    var attempts = 0
    let timedOut = try await FocusedAppIntegration.waitForPaste(
        "ScribWave", replacing: CFRange(location: 0, length: 0), stillCurrent: { true },
        selection: { nil }, insertedText: { _ in Issue.record("No supported editor range"); return nil },
        wait: { attempts += 1 }
    )
    #expect(timedOut == .selectionUnavailable)
    #expect(attempts == 10)
    let stale = try await FocusedAppIntegration.waitForPaste(
        "ScribWave", replacing: CFRange(location: 0, length: 0),
        previousCharacterCount: 9, characterCount: { 9 }, stillCurrent: { true },
        selection: { CFRange(location: 9, length: 0) }, insertedText: { _ in "ScribWave" },
        wait: {}
    )
    #expect(stale == .characterCountMismatch)
}

@MainActor
@Test func pasteConfirmationDoesNotReadAnEditorAfterFocusOrClipboardChanges() async throws {
    let confirmed = try await FocusedAppIntegration.waitForPaste(
        "ScribWave", replacing: CFRange(location: 0, length: 0), stillCurrent: { false },
        selection: { Issue.record("The target is no longer current"); return nil },
        insertedText: { _ in Issue.record("The target is no longer current"); return nil },
        wait: {}
    )
    #expect(confirmed == .contextChanged)
}

@MainActor
@Test func expectedCaretWithUnreadableInsertedRangeDoesNotConfirmPaste() async throws {
    let evidence = try await FocusedAppIntegration.waitForPaste(
        "ScribWave", replacing: CFRange(location: 0, length: 0), stillCurrent: { true },
        selection: { CFRange(location: 9, length: 0) }, insertedText: { _ in nil },
        wait: {}
    )
    #expect(evidence == .insertedRangeUnavailable)
}

@MainActor
@Test func pasteWithoutTargetSkipsAutomaticDelivery() async throws {
    let result = try await FocusedAppIntegration(keepsCopy: false).deliver("Fixture only", to: nil)
    #expect(result == .pasteNotAttempted)
}

@MainActor
@Test func refusedAndUnverifiedPasteDoNotReissueTheShortcut() async throws {
    var guards = 0
    let refused = try await FocusedAppIntegration.issuePaste(into: { "Fixture editor" }) {
        guards += 1
        return "focus"
    } verify: {
        Issue.record("A rejected guard must skip verification")
        return .confirmed
    }
    #expect(refused == .pasteNotAttempted)
    #expect(guards == 1)

    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let fixture = "Recover this synthetic dictation"
    var issued = 0
    let unverified = try await FocusedAppIntegration.issuePaste(into: { "Fixture editor" }) {
        issued += 1
        return nil
    } verify: {
        try await FocusedAppIntegration.waitForPaste(
            fixture, replacing: CFRange(location: 0, length: 0), stillCurrent: { true },
            selection: { nil }, insertedText: { _ in nil }, wait: {}
        )
    }
    #expect(unverified == .pasteUnconfirmed)
    #expect(issued == 1)
    #expect(board.string(forType: .string) == nil)
    try ClipboardIntegration.write(fixture, to: board)
    #expect(board.string(forType: .string) == fixture)
    #expect(issued == 1)
}
