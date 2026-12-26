// Modified for ScribWave. See NOTICE.
import AppKit
import ApplicationServices
import Carbon.HIToolbox
import OSLog

public enum OutputResult: Sendable, Equatable {
    case copied
    case copiedForManualPaste
    case pasteNotAttempted
    case pasteUnconfirmed
    /// The caret reached the expected insertion end, but the document count disagreed.
    case pasteUnconfirmedCountMismatch
    case pasted(into: String)
    /// The new text was observed, with an inconsistent document-wide count.
    case pastedAtBoundary(into: String)
}

@MainActor
public protocol TextOutputIntegration {
    func deliver(_ text: String, to target: NSRunningApplication?) async throws -> OutputResult
}

@MainActor
public struct ClipboardIntegration: TextOutputIntegration {
    static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    public init() {}
    public func deliver(_ text: String, to target: NSRunningApplication?) async throws -> OutputResult {
        try Self.write(text, to: .general)
        return .copied
    }

    static func write(_ text: String, to pasteboard: NSPasteboard, temporary: Bool = false) throws {
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string),
              !temporary || item.setData(Data(), forType: transientType) else { throw OutputError.clipboard }
        pasteboard.clearContents()
        guard pasteboard.writeObjects([item]) else { throw OutputError.clipboard }
    }
}

/// Selection coordinates only; never reads the original field text.
public struct ReviewPasteSelection: Equatable, Sendable {
    public let location: Int
    public let length: Int

    public init?(location: Int, length: Int) {
        guard location >= 0, length >= 0, location <= Int.max - length else { return nil }
        self.location = location
        self.length = length
    }

    fileprivate init?(_ range: CFRange?) {
        guard let range else { return nil }
        self.init(location: range.location, length: range.length)
    }
}

/// Retains the exact editor, window and caret at the start of dictation.
@MainActor
public struct ReviewPasteAnchor {
    fileprivate let pid: pid_t
    fileprivate let editor: AXUIElement
    fileprivate let window: AXUIElement
    fileprivate let selection: ReviewPasteSelection

    fileprivate func matches(_ target: NSRunningApplication, field: AXUIElement, requireSelection: Bool) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.1)
        guard target.processIdentifier == pid, CFEqual(editor, field),
              let fieldWindow = field.element(kAXWindowAttribute), CFEqual(window, fieldWindow),
              let focusedWindow = app.element(kAXFocusedWindowAttribute),
              CFEqual(window, focusedWindow) else { return false }
        return !requireSelection || ReviewPasteSelection(field.selectedTextRange) == selection
    }
}

@MainActor
public struct FocusedAppIntegration: TextOutputIntegration {
    private static var pendingRestore: (items: [NSPasteboardItem], changeCount: Int)?
    private static let screenSharing = "com.apple.ScreenSharing"
    public let keepsCopy: Bool
    private let expectedFocus: AXUIElement?
    private let requiresExactCount: Bool
    private let reviewAnchor: ReviewPasteAnchor?
    public init(keepsCopy: Bool, expectedFocus: AXUIElement? = nil, requiresExactCount: Bool = true,
                reviewAnchor: ReviewPasteAnchor? = nil) {
        self.requiresExactCount = requiresExactCount
        self.keepsCopy = keepsCopy
        self.expectedFocus = expectedFocus
        self.reviewAnchor = reviewAnchor
    }
    private static let logger = Logger(subsystem: ScribWaveIdentity.bundleIdentifier, category: "PasteDelivery")

    /// Optional, strict capture for delayed review: same focused nonsensitive field, never an activation.
    public static func captureReviewAnchor(in target: NSRunningApplication?, focused field: AXUIElement?) -> ReviewPasteAnchor? {
        guard let target, let field,
              case .success(let confirmed) = PasteFocus(target: target).resolve(.delivery(field)),
              let window = confirmed.editor.element(kAXWindowAttribute),
              let selection = ReviewPasteSelection(confirmed.editor.selectedTextRange) else { return nil }
        let anchor = ReviewPasteAnchor(pid: target.processIdentifier, editor: confirmed.editor, window: window, selection: selection)
        return anchor.matches(target, field: confirmed.editor, requireSelection: true) ? anchor : nil
    }

    public func deliver(_ text: String, to target: NSRunningApplication?) async throws -> OutputResult {
        try Task.checkCancellation()
        guard let target else { return try await manualPasteFallback(text, reason: "targetMissing") }
        let focus = PasteFocus(target: target)
        let field: AXUIElement
        switch focus.resolve(.delivery(expectedFocus)) {
        case .failure(let block):
            return try await manualPasteFallback(text, reason: block.rawValue)
        case .success(let match):
            field = match.editor
            Self.logger.notice("Paste delivery: source=\(match.source.rawValue, privacy: .public)")
        }
        func focusBlock(requireSelection: Bool = false) -> String? {
            if case .failure(let block) = focus.resolve(.delivery(field)) { return block.rawValue }
            if let reviewAnchor, !reviewAnchor.matches(target, field: field, requireSelection: requireSelection) {
                return "reviewContextChanged"
            }
            return nil
        }
        let selection = field.selectedTextRange
        if let reviewAnchor, ReviewPasteSelection(selection) != reviewAnchor.selection {
            return Self.notAttempted("reviewSelectionChanged")
        }
        let previousCharacterCount = Self.characterCount(field)
        let pasteboard = NSPasteboard.general
        let originalChange = pasteboard.changeCount
        guard let previousItems = keepsCopy ? [] : Self.clipboardItems(pasteboard, pending: Self.pendingRestore),
              pasteboard.changeCount == originalChange else { return Self.notAttempted("clipboardSnapshot") }
        if let reason = focusBlock(requireSelection: true) { return Self.notAttempted(reason) }
        guard pasteboard.changeCount == originalChange else { return Self.notAttempted("clipboardChangedBeforeStaging") }
        let isScreenSharing = target.bundleIdentifier == Self.screenSharing
        do {
            _ = try stageClipboard(text, on: pasteboard, isScreenSharing: isScreenSharing)
        } catch {
            Self.logger.notice("Paste command skipped: clipboardWrite")
            throw error
        }
        let ourChange = pasteboard.changeCount
        Self.pendingRestore = keepsCopy ? nil : (previousItems, ourChange)
        defer {
            if let pending = Self.pendingRestore, pending.changeCount == ourChange {
                Self.pendingRestore = nil
                Self.restoreClipboard(pasteboard, items: pending.items, ifUnchanged: ourChange)
            }
        }
        let stillCurrent = {
            if let reason = focusBlock() {
                Self.logger.notice("Paste context lost: reason=\(reason, privacy: .public)")
                return false
            }
            return !Task.isCancelled && pasteboard.changeCount == ourChange
        }
        if isScreenSharing, !(await Self.sendClipboard(through: target, while: stillCurrent)) {
            return Self.notAttempted("remoteClipboard")
        }
        try Task.checkCancellation()
        return try await Self.issuePaste(into: { target.localizedName ?? L10n.tr("your app") }) {
            guard let events = Self.pasteKeystroke() else { return "eventCreation" }
            if let selection {
                guard let current = field.selectedTextRange,
                      current.location == selection.location, current.length == selection.length else {
                    return "selectionChangedBeforePosting"
                }
            }
            if let reason = focusBlock(requireSelection: true) { return reason }
            try Task.checkCancellation()
            guard pasteboard.changeCount == ourChange else { return "clipboardChangedBeforePosting" }
            // Process-directed delivery keeps the command away from a newly active app.
            for event in events { event.postToPid(target.processIdentifier) }
            return nil
        } verify: {
            try await Self.waitForPaste(text, replacing: selection, previousCharacterCount: previousCharacterCount,
                                        characterCount: { Self.characterCount(field) }, requiresExactCount: requiresExactCount,
                                        stillCurrent: stillCurrent) {
                field.selectedTextRange
            } insertedText: { range in
                guard !field.isSecureField, !IsSecureEventInputEnabled() else { return nil }
                var range = range
                guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
                var value: CFTypeRef?
                guard AXUIElementCopyParameterizedAttributeValue(
                    field, kAXStringForRangeParameterizedAttribute as CFString, parameter, &value
                ) == .success else { return nil }
                return value as? String
            }
        }
    }

    /// The issue closure returns a guard reason, or nil after submitting one key sequence.
    static func issuePaste(into name: () -> String, issue: () throws -> String?,
                           verify: () async throws -> PasteEvidence) async throws -> OutputResult {
        if let reason = try issue() { return notAttempted(reason) }
        logger.notice("Paste command posted: route=process")
        let evidence = try await verify()
        logger.notice("Paste verification: evidence=\(evidence.rawValue, privacy: .public)")
        switch evidence {
        case .confirmed: return .pasted(into: name())
        case .confirmedAtBoundary: return .pastedAtBoundary(into: name())
        case .characterCountMismatch: return .pasteUnconfirmedCountMismatch
        default: return .pasteUnconfirmed
        }
    }

    private static func notAttempted(_ reason: String) -> OutputResult {
        logger.notice("Paste command skipped: reason=\(reason, privacy: .public)")
        return .pasteNotAttempted
    }

    private func manualPasteFallback(_ text: String, reason: String) async throws -> OutputResult {
        let result = Self.notAttempted(reason)
        guard keepsCopy, reviewAnchor == nil else { return result }
        _ = try await ClipboardIntegration().deliver(text, to: nil)
        return .copiedForManualPaste
    }

    enum PasteEvidence: String {
        case confirmed, confirmedAtBoundary, contextChanged, selectionUnavailable, selectionNotAtInsertionEnd, characterCountMismatch
        case insertedRangeUnavailable, insertedRangeMismatch, characterCountUnavailable
    }

    /// Confirm only the inserted range, never reading or storing the entire draft.
    static func waitForPaste(_ text: String, replacing original: CFRange?, previousCharacterCount: Int? = nil,
                             characterCount: () -> Int? = { nil }, requiresExactCount: Bool = true,
                             stillCurrent: () -> Bool,
                             selection: () -> CFRange?, insertedText: (CFRange) -> String?,
                             wait: () async throws -> Void = { try await Task.sleep(for: .milliseconds(75)) }) async throws -> PasteEvidence {
        let length = text.utf16.count
        var evidence = PasteEvidence.selectionUnavailable
        for _ in 0..<10 {
            try await wait()
            guard stillCurrent() else { return .contextChanged }
            guard let original, original.location >= 0, original.length >= 0, original.location <= Int.max - length,
                  length > 0, let caret = selection() else { continue }
            evidence = .selectionNotAtInsertionEnd
            guard caret.length == 0, caret.location == original.location + length else { continue }
            var confirmation = PasteEvidence.confirmed
            guard let before = previousCharacterCount, before >= 0,
                  let after = characterCount(), after >= 0 else {
                evidence = .characterCountUnavailable
                continue
            }
            if after - before != length - original.length {
                // The requested range must start at the old end and be covered
                // by the new count. The count may include unseen trailing content.
                guard !requiresExactCount, original.length == 0, before == original.location,
                      after >= caret.location else {
                    evidence = .characterCountMismatch
                    continue
                }
                confirmation = .confirmedAtBoundary
            }
            guard stillCurrent() else { return .contextChanged }
            guard let inserted = insertedText(CFRange(location: original.location, length: length)) else {
                evidence = .insertedRangeUnavailable
                continue
            }
            if inserted.utf16.elementsEqual(text.utf16) {
                guard stillCurrent() else { return .contextChanged }
                if confirmation == .confirmedAtBoundary {
                    evidence = .selectionNotAtInsertionEnd
                    guard let end = selection(), end.location == caret.location, end.length == 0 else { continue }
                    guard stillCurrent() else { return .contextChanged }
                }
                return confirmation
            }
            evidence = .insertedRangeMismatch
        }
        return evidence
    }

    private static func characterCount(_ field: AXUIElement?) -> Int? {
        guard let field, !field.isSecureField else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, kAXNumberOfCharactersAttribute as CFString, &value) == .success else { return nil }
        return value as? Int
    }

    static func restoreClipboard(_ pasteboard: NSPasteboard, items: [NSPasteboardItem], ifUnchanged changeCount: Int) {
        guard pasteboard.changeCount == changeCount else { return }
        pasteboard.clearContents()
        if !items.isEmpty { _ = pasteboard.writeObjects(items) }
    }

    func stageClipboard(_ text: String, on pasteboard: NSPasteboard, isScreenSharing: Bool) throws -> Bool {
        let temporary = !keepsCopy && !isScreenSharing
        try ClipboardIntegration.write(text, to: pasteboard, temporary: temporary)
        return temporary
    }

    /// Posts `keystroke` to `target` only while it is still the frontmost app with the field the dictation started in.
    public func press(_ keystroke: SendKeystroke, in target: NSRunningApplication, requiringRecordedFocus _: Bool = true) -> Bool {
        guard !Task.isCancelled, let events = Self.keystrokeEvents(for: keystroke),
              case .success = PasteFocus(target: target).resolve(.delivery(expectedFocus)) else { return false }
        for event in events { event.postToPid(target.processIdentifier) }
        return true
    }

    static let leftCommandDeviceFlag = CGEventFlags(rawValue: 0x8)

    /// The device-dependent bits a real keyboard sets alongside each modifier mask, for the left-hand key.
    static let modifierKeys: [(modifier: ShortcutModifiers, virtualKey: CGKeyCode, flags: CGEventFlags)] = [
        (.control, CGKeyCode(kVK_Control), [.maskControl, CGEventFlags(rawValue: 0x1)]),
        (.option, CGKeyCode(kVK_Option), [.maskAlternate, CGEventFlags(rawValue: 0x20)]),
        (.shift, CGKeyCode(kVK_Shift), [.maskShift, CGEventFlags(rawValue: 0x2)]),
        (.command, CGKeyCode(kVK_Command), [.maskCommand, leftCommandDeviceFlag]),
    ]

    /// A keystroke as a physical keyboard sends it: each modifier pressed as its own flags-changed event, the key, then the
    /// modifiers released. Every event carries explicit flags, so modifiers still held from the dictation shortcut can't
    /// turn a bare Return into Option- or Shift-Return. For ⌘V this produces exactly `pasteKeystroke`.
    static func keystrokeEvents(for keystroke: SendKeystroke) -> [CGEvent]? {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return nil }
        let held = modifierKeys.filter { keystroke.modifiers.contains($0.modifier) }
        var flags: CGEventFlags = []
        var events: [CGEvent] = []
        for modifier in held {
            flags.formUnion(modifier.flags)
            guard let press = CGEvent(keyboardEventSource: source, virtualKey: modifier.virtualKey, keyDown: true) else { return nil }
            press.type = .flagsChanged
            press.flags = flags
            events.append(press)
        }
        guard let keyCode = CGKeyCode(exactly: keystroke.keyCode),
              let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else { return nil }
        down.flags = flags
        up.flags = flags
        events += [down, up]
        for modifier in held.reversed() {
            flags.subtract(modifier.flags)
            guard let release = CGEvent(keyboardEventSource: source, virtualKey: modifier.virtualKey, keyDown: false) else { return nil }
            release.type = .flagsChanged
            release.flags = flags
            events.append(release)
        }
        return events
    }

    /// Presses Screen Sharing's Send Clipboard, turning Use Shared Clipboard off around it because that setting disables the item.
    static func sendClipboard(through app: NSRunningApplication, while isCurrent: () -> Bool) async -> Bool {
        guard let send = menuItem(sendClipboardKey, of: app) else { return false }
        if send.bool(kAXEnabledAttribute) == true { return isCurrent() && press(send) }
        guard let shared = menuItem(sharedClipboardKey, of: app), shared.bool(kAXEnabledAttribute) == true,
              !(shared.string(kAXMenuItemMarkCharAttribute) ?? "").isEmpty, press(shared) else { return false }
        let sent = await becomesEnabled(send) && isCurrent() && press(send)
        if (shared.string(kAXMenuItemMarkCharAttribute) ?? "").isEmpty { _ = press(shared) }
        return sent
    }

    static let sendClipboardKey = "281.title"
    static let sharedClipboardKey = "100521.title"

    /// A menu item's title in every language the app ships, from its `MainMenu.loctable`.
    static func menuTitles(_ key: String, in bundle: URL?) -> Set<String> {
        guard let url = bundle?.appendingPathComponent("Contents/Resources/MainMenu.loctable"),
              let tables = NSDictionary(contentsOf: url) as? [String: Any] else { return [] }
        return Set(tables.values.compactMap { ($0 as? [String: Any])?[key] as? String })
    }

    private static func menuItem(_ key: String, of app: NSRunningApplication) -> AXUIElement? {
        let titles = menuTitles(key, in: app.bundleURL)
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.5)
        let menus = root.element(kAXMenuBarAttribute)?.elements(kAXChildrenAttribute).flatMap { $0.elements(kAXChildrenAttribute) } ?? []
        return menus.lazy.flatMap { $0.elements(kAXChildrenAttribute) }.first { titles.contains($0.string(kAXTitleAttribute) ?? "") }
    }

    private static func press(_ item: AXUIElement) -> Bool { AXUIElementPerformAction(item, kAXPressAction as CFString) == .success }

    /// Waits for AppKit, which refreshes menu state for Accessibility about once a second and ignores presses on stale disabled items.
    private static func becomesEnabled(_ item: AXUIElement) async -> Bool {
        for _ in 0..<40 where !Task.isCancelled {
            if item.bool(kAXEnabledAttribute) == true { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }

    /// Command-V as a physical keyboard sends it, with left Command pressed and released as its own events.
    static func pasteKeystroke(vKey: CGKeyCode = commandKeyCode(typing: "v", fallback: CGKeyCode(kVK_ANSI_V))) -> [CGEvent]? {
        guard let source = CGEventSource(stateID: .combinedSessionState),
              let commandDown = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: true),
              let vDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false),
              let commandUp = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: false) else { return nil }
        commandDown.type = .flagsChanged
        commandUp.type = .flagsChanged
        let leftCommand: CGEventFlags = [.maskCommand, leftCommandDeviceFlag]
        commandDown.flags = leftCommand
        vDown.flags = leftCommand
        vUp.flags = leftCommand
        commandUp.flags = []
        return [commandDown, vDown, vUp, commandUp]
    }

    /// The key that types `character` with Command held in the current layout, so Dvorak and "QWERTY ⌘" layouts paste.
    static func commandKeyCode(typing character: String, fallback: CGKeyCode) -> CGKeyCode {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let layout = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(layout).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes in
            guard let keyboard = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return fallback }
            return keyCode(typing: character) { commandCharacter(of: $0, in: keyboard) } ?? fallback
        }
    }

    /// The first virtual key code whose translated character is `character`.
    nonisolated static func keyCode(typing character: String, translate: (CGKeyCode) -> String?) -> CGKeyCode? {
        (0..<CGKeyCode(128)).first { translate($0) == character }
    }

    private static func commandCharacter(of keyCode: CGKeyCode, in keyboard: UnsafePointer<UCKeyboardLayout>) -> String? {
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(keyboard, keyCode, UInt16(kUCKeyActionDown), UInt32((cmdKey >> 8) & 0xFF), UInt32(LMGetKbdType()),
                                    OptionBits(1 << kUCKeyTranslateNoDeadKeysBit), &deadKeyState, characters.count, &length, &characters)
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }

    public static func focusedElement(in app: NSRunningApplication?) -> AXUIElement? {
        guard let app else {
            logger.notice("Paste capture blocked: reason=targetMissing")
            return nil
        }
        var lookups: [PasteFocus<AXUIElement>.LookupStatus] = []
        let resolver = PasteFocus(target: app, reportCapture: { lookups.append($0) })
        let result = resolver.resolve(.capture)
        let foreground = resolver.isFrontmost() ? "target" : "other"
        for lookup in lookups {
            logger.notice("Paste capture AX: source=\(lookup.source.rawValue, privacy: .public) status=\(lookup.result.rawValue, privacy: .public) result=\(lookup.shape, privacy: .public) elapsedMs=\(lookup.milliseconds, privacy: .public) foregroundAfterCapture=\(foreground, privacy: .public)")
        }
        switch result {
        case .failure(let block):
            logger.notice("Paste capture blocked: reason=\(block.rawValue, privacy: .public)")
            return nil
        case .success(let match):
            logger.notice("Paste capture: source=\(match.source.rawValue, privacy: .public)")
            return match.editor
        }
    }

    static func clipboardItems(_ pasteboard: NSPasteboard, pending: (items: [NSPasteboardItem], changeCount: Int)?) -> [NSPasteboardItem]? {
        if let pending, pasteboard.changeCount == pending.changeCount { return pending.items }
        // When types or their data cannot be read, don’t clear a clipboard we can’t restore.
        guard let items = pasteboard.pasteboardItems else {
            return pasteboard.types?.isEmpty == true ? [] : nil
        }
        var copies: [NSPasteboardItem] = []
        for item in items {
            let copy = NSPasteboardItem()
            for type in item.types {
                guard let data = item.data(forType: type), copy.setData(data, forType: type) else { return nil }
            }
            copies.append(copy)
        }
        return copies
    }
}

public enum OutputError: LocalizedError {
    case clipboard
    public var errorDescription: String? { L10n.tr("Could not write to the clipboard. Your transcript is still available in ScribWave.") }
}
