// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import SwiftUI
import BetterWisprCore

struct PastePermissionGuide: View {
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L10n.tr("Automatic paste across apps"), systemImage: "doc.on.clipboard")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.tr("ScribWave uses this permission to find the active text field and paste your dictation. macOS grants broader control and data access with this option. You can skip it and copy your dictations manually."))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                instruction("lock.shield", L10n.tr("Find the permission"),
                            L10n.tr("In Privacy & Security, open System & App Protection Override. Click + and choose ScribWave from Applications."))
                instruction("macwindow", L10n.tr("Choose access across apps"),
                            L10n.tr("Select Override System Protections. Choose Apps limits access to individual apps and can prompt again."))
                instruction("checkmark.shield", L10n.tr("Review and confirm"),
                            L10n.tr("Scroll through all five macOS warnings and acknowledge each one if you agree. Click Allow System & App Protection Override and authenticate with your Mac password."))
            }
            Text(L10n.tr("Already listed but paste still fails? Remove only ScribWave with −, add the current app from Applications again, and review the access choice. On macOS, a previously granted entry can stop working after an update. Restart ScribWave if needed and try in an unsent draft."))
                .font(.callout)
                .foregroundStyle(.secondary)
            Button(L10n.tr("Open Privacy & Security"), action: openSettings)
            Link(L10n.tr("View Apple’s illustrated guide"), destination: Self.appleGuideURL)
                .font(.callout)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func instruction(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 9))
    }

    private static let appleGuideURL = Locale.preferredLanguages.first?.hasPrefix("fr") == true
        ? URL(string: "https://support.apple.com/fr-fr/149699")!
        : URL(string: "https://support.apple.com/en-us/149699")!
}


/// The capsule only offers help. A separate, non-modal window keeps the steps readable
/// without covering the transcript or issuing a second paste or permission request.
struct PasteRecoveryHelpView: View {
    let usesProtectionOverride: Bool
    let openSettings: @MainActor () -> Void

    var body: some View {
        ScrollView {
            PasteRecoveryHelpContent(usesProtectionOverride: usesProtectionOverride, openSettings: openSettings)
                .padding(24)
        }
        .frame(minWidth: 420, minHeight: 420)
    }
}

/// Shared content for the dashboard article and the onboarding fallback window.
struct PasteRecoveryHelpContent: View {
    let usesProtectionOverride: Bool
    let openSettings: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(L10n.tr("Paste help"), systemImage: "lock.shield")
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.tr("First check whether the dictation is already in your target app. If it is not, click the text field and use Copy in the capsule or recovery menu, then press ⌘V."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider()
                if usesProtectionOverride {
                    PastePermissionGuide(openSettings: openSettings)
                } else {
                    Label(L10n.tr("Check Accessibility access"), systemImage: "accessibility")
                        .font(.headline)
                    Text(L10n.tr("In System Settings → Privacy & Security → Accessibility, enable ScribWave. If it isn’t listed, add the ScribWave app you opened."))
                    Text(L10n.tr("If ScribWave is already enabled and paste still fails, remove only its entry with −, add ScribWave again from Applications, and enable it. Restart the app if needed and test in an unsent draft."))
                    Text(L10n.tr("Granting Accessibility lets ScribWave control other apps. This is optional; manual copying remains available."))
                        .foregroundStyle(.secondary)
                    Button(L10n.tr("Open Accessibility Settings"), action: openSettings)
                }
                Divider()
                Text(L10n.tr("An uncertain paste does not prove a permission problem. Do not paste twice without checking the destination. ScribWave never changes these permissions for you."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
final class PastePermissionHelpWindow: NSObject, NSWindowDelegate {
    static let shared = PastePermissionHelpWindow()
    private var window: NSWindow?

    func show(usesProtectionOverride: Bool, openSettings: @escaping @MainActor () -> Void) {
        let content = NSHostingController(rootView: PasteRecoveryHelpView(
            usesProtectionOverride: usesProtectionOverride, openSettings: openSettings))
        let panel = window ?? NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 630),
                                       styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        panel.title = L10n.tr("Paste help")
        panel.minSize = NSSize(width: 440, height: 450)
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentViewController = content
        if window == nil { panel.center() }
        window = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === window { window = nil }
    }
}
