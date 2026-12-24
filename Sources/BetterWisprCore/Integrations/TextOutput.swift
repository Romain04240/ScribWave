// Modified for ScribWave. See NOTICE.
import AppKit
import ApplicationServices
import Carbon.HIToolbox

public enum OutputResult: Sendable, Equatable {
    case copied
    case copiedForManualPaste
    case pasteUnconfirmed
    case pasted(into: String)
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

@MainActor
public struct FocusedAppIntegration: TextOutputIntegration {
    private static var pendingRestore: (items: [NSPasteboardItem], changeCount: Int)?
    private static let screenSharing = "com.apple.ScreenSharing"
    public let keepsCopy: Bool
    private let expectedFocus: AXUIElement?
    public init(keepsCopy: Bool, expectedFocus: AXUIElement? = nil) {
        self.keepsCopy = keepsCopy
        self.expectedFocus = expectedFocus
    }
    public func deliver(_ text: String, to target: NSRunningApplication?) async throws -> OutputResult {
        try Task.checkCancellation()
        // Never steal focus or paste into an app the user switched to while decoding.
        guard let target, !target.isTerminated,
              target.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier,
              AXIsProcessTrusted(), !IsSecureEventInputEnabled() else {
            return try await manualPasteFallback(text)
        }
        let field = Self.focusedElement(in: target)
        guard Self.focusMatches(expectedFocus, current: field), field?.isSecureField != true else {
            return try await manualPasteFallback(text)
        }
        if let field { AXUIElementSetMessagingTimeout(field, 0.1) }
        let selection = field?.selectedTextRange
        let previousCharacterCount = Self.characterCount(field)
        let pasteboard = NSPasteboard.general
        let originalChange = pasteboard.changeCount
        guard let previousItems = keepsCopy ? [] : Self.clipboardItems(pasteboard, pending: Self.pendingRestore),
              pasteboard.changeCount == originalChange else { return .pasteUnconfirmed }
        let isScreenSharing = target.bundleIdentifier == Self.screenSharing
        _ = try stageClipboard(text, on: pasteboard, isScreenSharing: isScreenSharing)
        let ourChange = pasteboard.changeCount
        Self.pendingRestore = keepsCopy ? nil : (previousItems, ourChange)
        defer {
            if let pending = Self.pendingRestore, pending.changeCount == ourChange {
                Self.pendingRestore = nil
                Self.restoreClipboard(pasteboard, items: pending.items, ifUnchanged: ourChange)
            }
        }
        let stillCurrent = {
            !Task.isCancelled && pasteboard.changeCount == ourChange
                && NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier
                && Self.focusMatches(field, current: Self.focusedElement(in: target))
        }
        if isScreenSharing, !(await Self.sendClipboard(through: target, while: stillCurrent)) { return .pasteUnconfirmed }
        try Task.checkCancellation()
        guard stillCurrent(), let events = Self.pasteKeystroke() else { return .pasteUnconfirmed }
        for event in events { event.postToPid(target.processIdentifier) }

        let verified = try await Self.waitForPaste(text, replacing: selection, previousCharacterCount: previousCharacterCount,
                                                  characterCount: { Self.characterCount(field) }, stillCurrent: stillCurrent) {
            field?.selectedTextRange
        } insertedText: { range in
            guard let field, !field.isSecureField, !IsSecureEventInputEnabled() else { return nil }
            var range = range
            guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
            var value: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(
                field, kAXStringForRangeParameterizedAttribute as CFString, parameter, &value
            ) == .success else { return nil }
            return value as? String
        }
        return verified ? .pasted(into: target.localizedName ?? L10n.tr("your app")) : .pasteUnconfirmed
    }

    private func manualPasteFallback(_ text: String) async throws -> OutputResult {
        guard keepsCopy else { return .pasteUnconfirmed }
        _ = try await ClipboardIntegration().deliver(text, to: nil)
        return .copiedForManualPaste
    }

    /// Confirm only the inserted range, never reading or storing the entire draft.
    static func waitForPaste(_ text: String, replacing original: CFRange?, previousCharacterCount: Int? = nil,
                             characterCount: () -> Int? = { nil }, stillCurrent: () -> Bool,
                             selection: () -> CFRange?, insertedText: (CFRange) -> String?,
                             wait: () async throws -> Void = { try await Task.sleep(for: .milliseconds(75)) }) async throws -> Bool {
        let length = text.utf16.count
        for _ in 0..<10 {
            try await wait()
            guard stillCurrent() else { return false }
            guard let original, original.location >= 0, original.length >= 0, original.location <= Int.max - length,
                  length > 0, let caret = selection(), caret.length == 0,
                  caret.location == original.location + length else { continue }
            if let previousCharacterCount, previousCharacterCount >= 0,
               let current = characterCount(), current >= 0,
               current - previousCharacterCount != length - original.length { continue }
            if insertedText(CFRange(location: original.location, length: length)) == text { return true }
        }
        return false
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
    public func press(_ keystroke: SendKeystroke, in target: NSRunningApplication, requiringRecordedFocus: Bool) -> Bool {
        guard !Task.isCancelled, !target.isTerminated, AXIsProcessTrusted(),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier,
              Self.sendFocusMatches(expectedFocus, current: Self.focusedElement(in: target), requiringRecorded: requiringRecordedFocus),
              let events = Self.keystrokeEvents(for: keystroke) else { return false }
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
        guard let app, AXIsProcessTrusted(), app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.1)
        return element.element(kAXFocusedUIElementAttribute)
    }

    static func focusMatches(_ expected: AXUIElement?, current: AXUIElement?) -> Bool {
        guard let expected else { return true }
        return current.map { CFEqual(expected, $0) } ?? false
    }

    /// Whether a send may fire: Send to Claude needs a recorded field to compare, while a rule also accepts an app that exposed none.
    static func sendFocusMatches(_ expected: AXUIElement?, current: AXUIElement?, requiringRecorded: Bool) -> Bool {
        (expected != nil || !requiringRecorded) && focusMatches(expected, current: current)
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
