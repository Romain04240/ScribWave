// ScribWave adds dedicated windows for project credits and release history.
import AppKit
import BetterWisprCore
import SwiftUI

enum ProjectWindow: String {
    case contributors
    case history = "release-history"

    var title: String {
        switch self {
        case .contributors: L10n.tr("Contributors")
        case .history: L10n.tr("What’s New")
        }
    }
}

struct ProjectWindowButton: View {
    let window: ProjectWindow
    let detailed: Bool
    @Environment(\.openWindow) private var openWindow

    init(_ window: ProjectWindow, detailed: Bool = false) {
        self.window = window
        self.detailed = detailed
    }

    var body: some View {
        if detailed {
            Button(action: open) {
                ScribWaveActionLabel(
                    title: window.title,
                    detail: window == .contributors
                        ? L10n.tr("Meet the people who contributed to BetterWispr and ScribWave.")
                        : L10n.tr("Read ScribWave release notes and the BetterWispr archive."),
                    symbol: window == .contributors ? "person.2" : "clock.arrow.circlepath"
                )
            }
            .buttonStyle(ScribWaveActionButtonStyle())
        } else {
            Button(window.title, action: open)
        }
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

struct ContributorsView: View {
    var body: some View {
        Form {
            Section(L10n.tr("Original author")) {
                ForEach(ContributorCredits.original) { credit in creditRow(credit) }
            }
            Section {
                Text(L10n.tr("These credits recognize work on the historical BetterWispr project."))
                    .foregroundStyle(.secondary)
                ForEach(ContributorCredits.historical) { credit in creditRow(credit) }
            } header: {
                Text(L10n.tr("Historical BetterWispr contributors"))
            }
            Section(L10n.tr("ScribWave contributors")) {
                ForEach(ContributorCredits.scribWave) { credit in creditRow(credit) }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 380, minHeight: 360)
    }

    private func creditRow(_ credit: ContributorCredit) -> some View {
        Link(credit.name, destination: credit.source)
    }
}

struct ReleaseHistoryView: View {
    let updater: AppUpdater

    var body: some View {
        Form {
            Section(L10n.tr("ScribWave releases")) {
                LocalReleaseNotes(file: "ScribWaveReleases")
                if updater.isConfigured {
                    Button(L10n.tr("Check for Updates…"), action: updater.checkForUpdates)
                        .disabled(!updater.canCheckForUpdates)
                } else {
                    Text(L10n.tr("Update checks will be available when ScribWave has a signed GitHub release."))
                        .foregroundStyle(.secondary)
                }
            }
            Section(L10n.tr("BetterWispr release archive")) {
                LocalReleaseNotes(file: "BetterWisprReleaseArchive")
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 420, minHeight: 360)
    }
}

private struct LocalReleaseNotes: View {
    let file: String

    var body: some View {
        let language = L10n.locale.identifier
        let url = Bundle.module.url(forResource: file, withExtension: "txt", subdirectory: "ProjectNotes/\(language)")
            ?? Bundle.module.url(forResource: file, withExtension: "txt", subdirectory: "ProjectNotes/en")
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        if let text {
            // A blank line separates release entries. Each entry starts with its heading.
            ForEach(Array(text.components(separatedBy: "\n\n").filter { !$0.isEmpty }.enumerated()), id: \.offset) { _, entry in
                let lines = entry.split(separator: "\n", maxSplits: 1)
                VStack(alignment: .leading, spacing: 6) {
                    if let heading = lines.first {
                        Text(verbatim: String(heading))
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if lines.count > 1 {
                        Text(verbatim: String(lines[1]))
                            .textSelection(.enabled)
                    }
                }
            }
        } else {
            Text(L10n.tr("Release notes are unavailable in this build."))
                .foregroundStyle(.secondary)
        }
    }
}
