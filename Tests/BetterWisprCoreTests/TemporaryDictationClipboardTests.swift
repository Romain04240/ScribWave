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
        "ScribWave", replacing: CFRange(location: 0, length: 0),
        previousCharacterCount: 0, characterCount: { 9 }, stillCurrent: { true },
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

@MainActor
@Test func pasteBetweenTwoNativeWindowsRequiresTheOriginalEditorAndExactNewRange() async throws {
    _ = NSApplication.shared
    let first = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 100))
    let second = NSTextView(frame: first.frame)
    let windows = [first, second].map { editor in
        let window = NSWindow(contentRect: editor.frame, styleMask: [.borderless], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = editor
        return window
    }
    defer { windows.forEach { $0.close() } }
    #expect(first.window === windows[0])
    #expect(second.window === windows[1])
    let testPID = ProcessInfo.processInfo.processIdentifier
    first.string = "Début "
    second.string = "Intact"
    let start = first.string.utf16.count
    first.setSelectedRange(NSRange(location: start, length: 0))
    let dictation = "Essai 🌊"
    var current = first
    let reader = PasteFocus<NSTextView>(
        targetPID: testPID, isFrontmost: { true }, trusted: { true }, secureInput: { false },
        applicationFocus: { nil }, systemFocus: { current }, parent: { _ in nil },
        attributes: { .init(pid: testPID, role: kAXTextAreaRole, secure: false,
                            focused: $0 === current, writable: $0.isEditable) },
        same: { $0 === $1 })
    let captured = try reader.resolve(.capture).get().editor
    var posts = 0
    var reads: [NSRange] = []
    func verify(strict: Bool) async throws -> FocusedAppIntegration.PasteEvidence {
        try await FocusedAppIntegration.waitForPaste(
            dictation, replacing: CFRange(location: start, length: 0), previousCharacterCount: start,
            characterCount: { first.string.utf16.count + 8 }, requiresExactCount: strict,
            stillCurrent: { (try? reader.resolve(.delivery(captured)).get().editor) === first },
            selection: { CFRange(location: first.selectedRange().location, length: first.selectedRange().length) },
            insertedText: { range in
                let request = NSRange(location: range.location, length: range.length)
                reads.append(request)
                return (first.string as NSString).substring(with: request)
            }, wait: {})
    }
    func attempt() async throws -> OutputResult {
        try await FocusedAppIntegration.issuePaste(into: { "Fixture editor" }) {
            switch reader.resolve(.delivery(captured)) {
            case .failure(let reason): return reason.rawValue
            case .success(let match):
                posts += 1
                match.editor.insertText(dictation, replacementRange: match.editor.selectedRange())
                return nil
            }
        } verify: {
            try await verify(strict: false)
        }
    }
    current = second
    let refused = try await attempt()
    #expect(refused == .pasteNotAttempted)
    #expect(posts == 0)
    #expect(reads.isEmpty)
    #expect(first.string == "Début ")
    #expect(second.string == "Intact")
    current = first
    let accepted = try await attempt()
    #expect(accepted == .pastedAtBoundary(into: "Fixture editor"))
    let strict = try await verify(strict: true)
    #expect(strict == .characterCountMismatch)
    #expect(reads == [NSRange(location: start, length: dictation.utf16.count)])
    #expect(posts == 1)
    #expect(first.string == "Début " + dictation)
    #expect(second.string == "Intact")
}

@MainActor
@Test func pasteCountMismatchIsDistinctFromMissingProofAndSuccess() async throws {
    var posts = 0
    let result = try await FocusedAppIntegration.issuePaste(into: { "Fixture editor" }) {
        posts += 1
        return nil
    } verify: {
        .characterCountMismatch
    }
    #expect(result == .pasteUnconfirmedCountMismatch)
    #expect(posts == 1)
}

@MainActor
@Test func pasteBoundaryRejectsStaleOrUnreadableEvidence() async throws {
    typealias Evidence = FocusedAppIntegration.PasteEvidence
    let text = "🌊abc"
    let length = text.utf16.count
    func probe(before: Int? = 4, after: Int?, replacing: Int = 0, caret: Int = 9,
               value: String? = nil, expectingRead: Bool = false) async throws -> Evidence {
        try await FocusedAppIntegration.waitForPaste(
            text, replacing: CFRange(location: 4, length: replacing), previousCharacterCount: before,
            characterCount: { after }, requiresExactCount: false, stillCurrent: { true },
            selection: { CFRange(location: caret, length: 0) },
            insertedText: { range in
                #expect(expectingRead)
                #expect(range.location == 4 && range.length == length)
                return value
            }, wait: {})
    }
    #expect(try await probe(after: 10, value: text, expectingRead: true) == .confirmedAtBoundary)
    #expect(try await probe(after: 10, value: "🌊xyz", expectingRead: true) == .insertedRangeMismatch)
    #expect(try await probe(after: 10, expectingRead: true) == .insertedRangeUnavailable)
    #expect(try await probe(after: 10, caret: 8) == .selectionNotAtInsertionEnd)
    #expect(try await probe(after: nil) == .characterCountUnavailable)
    #expect(try await probe(before: nil, after: 9) == .characterCountUnavailable)
    #expect(try await probe(after: 26, value: text, expectingRead: true) == .confirmedAtBoundary)
    #expect(try await probe(after: 8) == .characterCountMismatch)
    #expect(try await probe(before: 5, after: 9) == .characterCountMismatch)
    #expect(try await probe(before: 5, after: 10, replacing: 1) == .characterCountMismatch)
    #expect(try await probe(before: 9, after: 9) == .characterCountMismatch)
}


@MainActor
@Test func pasteBoundaryChecksTheCaretAgainAndDoesNotRepeatTheShortcut() async throws {
    let text = "🌊abc"
    let initial = CFRange(location: 4, length: 0)
    var caret = CFRange(location: 9, length: 0)
    var posts = 0
    let result = try await FocusedAppIntegration.issuePaste(into: { "Fixture" }) {
        posts += 1
        return nil
    } verify: {
        try await FocusedAppIntegration.waitForPaste(
            text, replacing: initial, previousCharacterCount: 4, characterCount: { 26 },
            requiresExactCount: false, stillCurrent: { true }, selection: { caret },
            insertedText: { range in
                #expect(range.location == 4 && range.length == 5)
                caret = initial
                return text
            }, wait: {})
    }
    #expect(result == .pasteUnconfirmed)
    #expect(posts == 1)
}
