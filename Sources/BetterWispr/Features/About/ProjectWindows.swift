// ScribWave adds a dedicated window for release history.
import AppKit
import BetterWisprCore
import SwiftUI

enum ProjectWindow: String {
    case history = "release-history"

    var title: String {
        switch self {
        case .history: L10n.tr("What’s New")
        }
    }
}

struct ProjectWindowButton: View {
    let window: ProjectWindow
    @Environment(\.openWindow) private var openWindow

    init(_ window: ProjectWindow) {
        self.window = window
    }

    var body: some View {
        Button(window.title, action: open)
    }

    private func open() {
        openWindow(id: window.rawValue)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}

struct ProjectUpdateButton: View {
    let updater: AppUpdater
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L10n.tr("Check for Updates…")) {
            if updater.isConfigured {
                updater.checkForUpdates()
            } else {
                openWindow(id: ProjectWindow.history.rawValue)
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
        }
        .disabled(updater.isConfigured && !updater.canCheckForUpdates)
    }
}

struct ReleaseHistoryView: View {
    let updater: AppUpdater

    var body: some View {
        Form {
            Section(L10n.tr("ScribWave releases")) {
                LocalReleaseNotes(file: "ScribWaveReleases", icon: "sparkles", accent: .accentColor)
                if updater.isConfigured {
                    Button(L10n.tr("Check for Updates…"), action: updater.checkForUpdates)
                        .disabled(!updater.canCheckForUpdates)
                } else {
                    Text(L10n.tr("Update checks will be available when ScribWave has a signed GitHub release."))
                        .foregroundStyle(.secondary)
                }
            }
            Section(L10n.tr("BetterWispr release archive")) {
                LocalReleaseNotes(file: "BetterWisprReleaseArchive", icon: "archivebox", accent: .secondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 420, minHeight: 360)
    }
}

private struct LocalReleaseNotes: View {
    let file: String
    let icon: String
    let accent: Color

    var body: some View {
        let language = L10n.locale.identifier
        let url = Bundle.module.url(forResource: file, withExtension: "txt", subdirectory: "ProjectNotes/\(language)")
            ?? Bundle.module.url(forResource: file, withExtension: "txt", subdirectory: "ProjectNotes/en")
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        if let text {
            // A blank line separates release entries. Each entry starts with its heading.
            ForEach(Array(text.components(separatedBy: "\n\n").filter { !$0.isEmpty }.enumerated()), id: \.offset) { _, entry in
                let lines = entry.split(separator: "\n", maxSplits: 1)
                if let heading = lines.first {
                    releaseCard(heading: String(heading), notes: lines.dropFirst().first.map(String.init))
                }
            }
        } else {
            Text(L10n.tr("Release notes are unavailable in this build."))
                .foregroundStyle(.secondary)
        }
    }

    private func releaseCard(heading: String, notes: String?) -> some View {
        let header = heading.components(separatedBy: " · ")
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 34, height: 34)
                    .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: header.first ?? heading)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    if header.count > 1 {
                        Text(verbatim: header.dropFirst().joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let notes {
                Divider()
                Text(verbatim: notes)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .modifier(ScribWavePanel(radius: 12))
        .padding(.vertical, 3)
    }

}
