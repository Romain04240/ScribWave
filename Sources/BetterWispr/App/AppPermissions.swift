// SPDX-License-Identifier: GPL-3.0-only
import AppKit
@preconcurrency import ApplicationServices
import BetterWisprCore

@MainActor
struct AppPermissions {
    enum Pane: Equatable, Sendable {
        case microphone, accessibility, protectionOverride

        fileprivate var path: String? {
            switch self {
            case .microphone: "Privacy_Microphone"
            case .accessibility: "Privacy_Accessibility"
            case .protectionOverride: nil
            }
        }
    }

    static func usesProtectionOverride(on version: OperatingSystemVersion) -> Bool {
        version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3)
    }

    let microphone: MicrophoneAuthorization
    let isAccessibilityGranted: @MainActor () -> Bool
    let promptForAccessibility: @MainActor () -> Void
    let openSettings: @MainActor (Pane) -> Void

    var pasteSettingsPane: Pane = .accessibility

    static let system = AppPermissions(
        microphone: .system,
        isAccessibilityGranted: { AXIsProcessTrusted() },
        promptForAccessibility: {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            // macOS presents this asynchronously. Read trust separately on activation.
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        },
        openSettings: { pane in
            let suffix = pane.path.map { "?\($0)" } ?? ""
            guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security" + suffix) else { return }
            NSWorkspace.shared.open(url)
        },
        pasteSettingsPane: usesProtectionOverride(on: ProcessInfo.processInfo.operatingSystemVersion)
            ? .protectionOverride : .accessibility
    )
}
