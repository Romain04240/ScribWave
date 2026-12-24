// Modified for ScribWave. See NOTICE.
import BetterWisprCore
import SwiftUI

struct AboutView: View {
    @Bindable var updater: AppUpdater
    let shortcut: DictationShortcut
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? L10n.tr("Development")
    private let repository = ScribWaveIdentity.repository

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    BrandMark(size: 72)
                    Text(ScribWaveIdentity.name).font(.title.weight(.semibold))
                    Text(L10n.tr("Version %@", String(Self.version)))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Text(L10n.tr("Dictation for your Mac. Press %@ in any app, speak, and your words appear where you’re typing. Speech runs on this Mac by default. Choosing an API connection or Codex subscription transcription sends audio to that provider.", String(shortcut.displayName)))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 480)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            Section {
                if updater.isConfigured {
                    Button(L10n.tr("Check for Updates…"), action: updater.checkForUpdates)
                        .disabled(!updater.canCheckForUpdates)
                } else {
                    Text(L10n.tr("Update checks will be available when ScribWave has a signed GitHub release."))
                        .foregroundStyle(.secondary)
                }
                ProjectWindowButton(.history)
            } header: {
                Text(L10n.tr("Updates"))
            } footer: {
                Text(L10n.tr("Update checks contact GitHub only. They never include your audio or text."))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(.secondary)
            }

            Section {
                LabeledContent {
                    Link(L10n.tr("View on GitHub"), destination: repository)
                } label: {
                    Text(L10n.tr("Source code"))
                    Text(L10n.tr("Browse the code and every release."))
                }
                LabeledContent {
                    Link(L10n.tr("Open an Issue"), destination: repository.appending(path: "issues"))
                } label: {
                    Text(L10n.tr("Feedback"))
                    Text(L10n.tr("Report a bug or suggest a feature."))
                }
            } header: {
                Text(L10n.tr("Open Source"))
            } footer: {
                Text(L10n.tr("ScribWave is a free community project. The maintained app source is licensed under GPL version 3 only."))
                    .foregroundStyle(.secondary)
            }

            Section(L10n.tr("Credits")) {
                ProjectWindowButton(.contributors)
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }
}
