// SPDX-License-Identifier: GPL-3.0-only
import AppKit
@preconcurrency import ApplicationServices
import BetterWisprCore

@MainActor
struct AppPermissions {
    enum Pane: Equatable, Sendable {
        case microphone, accessibility

        fileprivate var path: String {
            switch self {
            case .microphone: "Privacy_Microphone"
            case .accessibility: "Privacy_Accessibility"
            }
        }
    }

    let microphone: MicrophoneAuthorization
    let isAccessibilityGranted: @MainActor () -> Bool
    let promptForAccessibility: @MainActor () -> Void
    let openSettings: @MainActor (Pane) -> Void

    static let system = AppPermissions(
        microphone: .system,
        isAccessibilityGranted: { AXIsProcessTrusted() },
        promptForAccessibility: {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            // macOS presents this asynchronously. Read trust separately on activation.
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        },
        openSettings: { pane in
            guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane.path)") else { return }
            NSWorkspace.shared.open(url)
        }
    )
}
