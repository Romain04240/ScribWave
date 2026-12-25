import AppKit
import ApplicationServices
import Testing
@testable import BetterWisprCore

@MainActor
private final class EditorFocusFixture {
    typealias Reader = PasteFocus<Int>
    var foreground = true
    var permission = true
    var secureInput = false
    var application: Int? = 1
    var system: Int?
    var systemLookups = 0
    var elements: [Int: Reader.Attributes] = [
        1: .init(pid: 41, role: kAXTextAreaRole, secure: false, focused: true, writable: true),
        2: .init(pid: 41, role: kAXTextAreaRole, secure: false, focused: true, writable: true),
        3: .init(pid: 41, role: kAXStaticTextRole, secure: false, focused: nil, writable: false),
        4: .init(pid: 41, role: kAXStaticTextRole, secure: false, focused: nil, writable: false),
        5: .init(pid: 41, role: kAXTextFieldRole, secure: true, focused: true, writable: true),
        6: .init(pid: 42, role: kAXTextAreaRole, secure: false, focused: true, writable: true),
        7: .init(pid: 41, role: kAXGroupRole, secure: false, focused: true, writable: false),
        8: .init(pid: 41, role: kAXTextFieldRole, secure: false, focused: true, writable: false),
        9: .init(pid: 41, role: kAXTextAreaRole, secure: false, focused: false, writable: true)
    ]
    var fragmentParent = 1

    var reader: Reader {
        Reader(targetPID: 41, isFrontmost: { self.foreground }, trusted: { self.permission },
               secureInput: { self.secureInput }, applicationFocus: { self.application },
               systemFocus: { self.systemLookups += 1; return self.system },
               parent: { _ in self.fragmentParent }, attributes: { self.elements[$0] }, same: { $0 == $1 })
    }

    func rejection(_ phase: Reader.Phase) -> Reader.Block? {
        if case .failure(let reason) = reader.resolve(phase) { return reason }
        return nil
    }
}

@MainActor
@Test func automaticPasteRefusesChangedOrLostFocusWithinTheSameApp() throws {
    let fixture = EditorFocusFixture()
    let recorded = try fixture.reader.resolve(.capture).get().editor
    #expect(try fixture.reader.resolve(.delivery(recorded)).get().editor == 1)
    fixture.system = 1
    fixture.application = 2
    #expect(fixture.rejection(.delivery(recorded)) == .focusChanged)
    #expect(fixture.systemLookups == 0)
    fixture.application = nil
    fixture.system = nil
    #expect(fixture.rejection(.delivery(recorded)) == .deliveryMissing)
    #expect(fixture.rejection(.capture) == .captureMissing)
    fixture.application = 1
    #expect(fixture.rejection(.delivery(nil)) == .captureMissing)
}

@MainActor
@Test func missingAppFocusCanUseOnlyTheSameFocusedSystemEditor() throws {
    let fixture = EditorFocusFixture()
    fixture.application = nil
    fixture.system = 1
    let captured = try fixture.reader.resolve(.capture).get()
    #expect(captured.source == .system)
    #expect(try fixture.reader.resolve(.delivery(captured.editor)).get().editor == 1)
    fixture.system = 2
    #expect(fixture.rejection(.delivery(captured.editor)) == .focusChanged)
    fixture.system = 6
    #expect(fixture.rejection(.delivery(captured.editor)) == .wrongOwner)
    fixture.system = 9
    #expect(fixture.rejection(.capture) == .notFocused)
}

@MainActor
@Test func recreatedWebFragmentRequiresTheOriginalFocusedEditableParent() throws {
    let fixture = EditorFocusFixture()
    fixture.application = 3
    let captured = try fixture.reader.resolve(.capture).get()
    #expect(captured.source == .fragmentParent)
    #expect(captured.editor == 1)
    fixture.application = 4
    #expect(try fixture.reader.resolve(.delivery(captured.editor)).get().editor == 1)
    fixture.fragmentParent = 2
    #expect(fixture.rejection(.delivery(captured.editor)) == .focusChanged)
    fixture.fragmentParent = 5
    #expect(fixture.rejection(.delivery(captured.editor)) == .secureField)
    fixture.fragmentParent = 9
    #expect(fixture.rejection(.delivery(captured.editor)) == .notFocused)
}

@MainActor
@Test func blockedEditorNeverFallsBackToAnotherFieldOrIssuesPaste() async throws {
    let fixture = EditorFocusFixture()
    fixture.system = 1
    let recorded = try fixture.reader.resolve(.capture).get().editor
    let cases: [(Int, PasteFocus<Int>.Block)] = [
        (2, .focusChanged), (5, .secureField), (6, .wrongOwner), (7, .nonEditable),
        (8, .nonEditable), (9, .notFocused), (10, .unreadableField)
    ]
    var posted = 0
    for (editor, reason) in cases {
        fixture.application = editor
        let result = try await FocusedAppIntegration.issuePaste(into: { "Fixture" }) {
            if let block = fixture.rejection(.delivery(recorded)) {
                #expect(block == reason)
                return block.rawValue
            }
            posted += 1
            return nil
        } verify: {
            Issue.record("Verification requires an issued shortcut")
            return .confirmed
        }
        #expect(result == .pasteNotAttempted)
    }
    #expect(posted == 0)
    fixture.application = 1
    fixture.foreground = false
    #expect(fixture.rejection(.delivery(recorded)) == .frontmost)
    fixture.foreground = true
    fixture.permission = false
    #expect(fixture.rejection(.delivery(recorded)) == .accessibility)
    fixture.permission = true
    fixture.secureInput = true
    #expect(fixture.rejection(.delivery(recorded)) == .secureInput)
    #expect(fixture.systemLookups == 0)
}

@MainActor
@Test func successiveDictationsPreserveANewerClipboardCopy() throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    pasteboard.setString("Before dictation", forType: .string)
    let original = try #require(FocusedAppIntegration.clipboardItems(pasteboard, pending: nil))
    pasteboard.clearContents()
    pasteboard.setString("First dictation", forType: .string)
    let pending = (items: original, changeCount: pasteboard.changeCount)
    #expect(FocusedAppIntegration.clipboardItems(pasteboard, pending: pending)?.first?.string(forType: .string) == "Before dictation")

    pasteboard.clearContents()
    pasteboard.setString("Copied by the user", forType: .string)
    let next = try #require(FocusedAppIntegration.clipboardItems(pasteboard, pending: pending))
    #expect(next.first?.string(forType: .string) == "Copied by the user")
}

@MainActor
@Test func clipboardSnapshotKeepsRichRepresentationsAndAnEmptyClipboard() throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    #expect(FocusedAppIntegration.clipboardItems(pasteboard, pending: nil)?.isEmpty == true)
    let item = NSPasteboardItem()
    item.setString("Hello", forType: .string)
    let rich = Data("{\\rtf1 Hello}".utf8)
    item.setData(rich, forType: .rtf)
    pasteboard.writeObjects([item])
    let snapshot = try #require(FocusedAppIntegration.clipboardItems(pasteboard, pending: nil))
    pasteboard.clearContents()
    #expect(snapshot.first?.string(forType: .string) == "Hello")
    #expect(snapshot.first?.data(forType: .rtf) == rich)
}
