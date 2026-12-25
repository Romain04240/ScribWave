// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Resolve the focused editor without reading its value, title, URL or selection.
@MainActor
struct PasteFocus<Element> {
    enum Block: String, Error {
        case accessibility, secureInput, frontmost, captureMissing, deliveryMissing
        case wrongOwner, secureField, unreadableField, nonEditable, focusChanged, notFocused
    }

    enum Source: String {
        case application, system, fragmentParent
    }

    struct Match {
        let editor: Element
        let source: Source
    }

    enum Phase {
        case capture
        case delivery(Element?)
    }

    struct Attributes {
        let pid: pid_t
        let role: String
        let secure: Bool
        let focused: Bool?
        let writable: Bool
    }

    let targetPID: pid_t
    let isFrontmost: () -> Bool
    let trusted: () -> Bool
    let secureInput: () -> Bool
    let applicationFocus: () -> Element?
    let systemFocus: () -> Element?
    let parent: (Element) -> Element?
    let attributes: (Element) -> Attributes?
    let same: (Element, Element) -> Bool

    func resolve(_ phase: Phase) -> Result<Match, Block> {
        guard isFrontmost() else { return .failure(.frontmost) }
        guard trusted() else { return .failure(.accessibility) }
        guard !secureInput() else { return .failure(.secureInput) }
        if case .delivery(nil) = phase { return .failure(.captureMissing) }

        // Only consult the system when the application returned no focused element.
        // A different, disabled or secure app-reported field always wins over a fallback.
        let appFocus = applicationFocus()
        guard var editor = appFocus ?? systemFocus() else {
            if case .capture = phase { return .failure(.captureMissing) }
            return .failure(.deliveryMissing)
        }
        var source: Source = appFocus == nil ? .system : .application
        guard var info = attributes(editor) else { return .failure(.unreadableField) }
        guard info.pid == targetPID else { return .failure(.wrongOwner) }
        guard !info.secure else { return .failure(.secureField) }

        // Web editors can recreate individual text fragments. Accept the direct parent
        // only when it is itself the focused, writable editor, never a generic container.
        if info.role == kAXStaticTextRole {
            guard let owner = parent(editor), let ownerInfo = attributes(owner) else {
                return .failure(.nonEditable)
            }
            guard ownerInfo.pid == targetPID else { return .failure(.wrongOwner) }
            guard !ownerInfo.secure else { return .failure(.secureField) }
            editor = owner
            info = ownerInfo
            source = .fragmentParent
        }
        guard [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(info.role),
              info.writable else { return .failure(.nonEditable) }
        guard info.focused != false, source == .application || info.focused == true else {
            return .failure(.notFocused)
        }
        if case .delivery(let original?) = phase, !same(original, editor) {
            return .failure(.focusChanged)
        }
        guard isFrontmost() else { return .failure(.frontmost) }
        guard !secureInput() else { return .failure(.secureInput) }
        return .success(Match(editor: editor, source: source))
    }
}

extension PasteFocus where Element == AXUIElement {
    struct LookupStatus {
        let source: Source
        let result: AXError
        let shape: String
        let milliseconds: UInt64
    }

    /// The optional capture diagnostic records the outcome of the existing AX call.
    private static func focusedEditor(
        _ root: AXUIElement, source: Source, report: ((LookupStatus) -> Void)?
    ) -> AXUIElement? {
        guard let report else { return root.element(kAXFocusedUIElementAttribute) }

        let start = DispatchTime.now()
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(root, kAXFocusedUIElementAttribute as CFString, &value)
        let milliseconds = (DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
        let isElement = value.map { CFGetTypeID($0) == AXUIElementGetTypeID() } ?? false
        let shape = status != .success ? "error" : isElement ? "element" : value == nil ? "empty" : "wrongType"
        report(LookupStatus(source: source, result: status, shape: shape, milliseconds: milliseconds))
        guard status == .success, isElement, let value else { return nil }
        return (value as! AXUIElement)
    }

    init(target: NSRunningApplication, reportCapture: ((LookupStatus) -> Void)? = nil) {
        let pid = target.processIdentifier
        self.init(targetPID: pid, isFrontmost: {
            pid != ProcessInfo.processInfo.processIdentifier && !target.isTerminated
                && NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
        }, trusted: { AXIsProcessTrusted() }, secureInput: { IsSecureEventInputEnabled() }, applicationFocus: {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.1)
            return Self.focusedEditor(app, source: .application, report: reportCapture)
        }, systemFocus: {
            Self.focusedEditor(AXUIElementCreateSystemWide(), source: .system, report: reportCapture)
        }, parent: { $0.element(kAXParentAttribute) }, attributes: { field in
            var owner: pid_t = 0
            guard AXUIElementGetPid(field, &owner) == .success else { return nil }
            guard owner == pid else {
                return Attributes(pid: owner, role: "", secure: false, focused: nil, writable: false)
            }
            AXUIElementSetMessagingTimeout(field, 0.1)
            guard let role = field.string(kAXRoleAttribute) else { return nil }
            var subrole: CFTypeRef?
            let status = AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &subrole)
            guard status == .success || status == .attributeUnsupported || status == .noValue else { return nil }
            let secure = subrole as? String == kAXSecureTextFieldSubrole
            let writable = !secure && field.bool(kAXEnabledAttribute) != false
                && (field.canWriteText(kAXSelectedTextAttribute) || field.canWriteText(kAXValueAttribute))
            return Attributes(pid: owner, role: role, secure: secure,
                              focused: field.bool(kAXFocusedAttribute), writable: writable)
        }, same: { CFEqual($0, $1) })
    }
}

private extension AXUIElement {
    func canWriteText(_ attribute: String) -> Bool {
        var writable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(self, attribute as CFString, &writable) == .success && writable.boolValue
    }
}
