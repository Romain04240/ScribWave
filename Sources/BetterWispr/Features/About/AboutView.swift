// Modified for ScribWave. See NOTICE.
import BetterWisprCore
import SwiftUI

struct AboutView: View {
    @Bindable var updater: AppUpdater
    let shortcut: DictationShortcut
    var displayedVersion: String = AboutView.version
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? L10n.tr("Development")
    private let repository = ScribWaveIdentity.repository
    @State private var showContributorAvatars = false

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    BrandMark(size: 72)
                    Text(ScribWaveIdentity.name).font(.title.weight(.semibold))
                    Text(L10n.tr("Version %@", displayedVersion))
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

            contributors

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
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }

    private var contributors: some View {
        Section {
            Text(L10n.tr("The following people contributed to BetterWispr. The links identify the work inherited by ScribWave and other contributions from BetterWispr’s history."))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle(L10n.tr("Show GitHub avatars"), isOn: $showContributorAvatars)
            Text(L10n.tr("Optional: load public profile images from GitHub during this visit. Dates reflect the contributions recorded in this version."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(ContributorCredits.all) { credit in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 12) {
                        ContributorAvatar(name: credit.name, identity: credit.publicIdentity, enabled: showContributorAvatars)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(credit.name)
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            if let identity = credit.publicIdentity {
                                Link("@" + identity.login, destination: identity.profile)
                                    .font(.caption)
                            }
                            if let date = credit.lastContribution {
                                Text(L10n.tr("Latest contribution: %@", date.formatted(date: .abbreviated, time: .omitted)))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(L10n.tr("Contribution date unavailable"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    Divider()
                    ForEach(credit.contributions) { contribution in
                        contributionRow(contribution, contributor: credit.name)
                    }
                }
                .padding(12)
                .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(.secondary.opacity(0.13))
                }
                .padding(.vertical, 3)
            }
        } header: {
            Text(L10n.tr("Contributors"))
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func contributionRow(_ contribution: ContributorCredit.Contribution, contributor: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.tr(contribution.summary))
                    .fixedSize(horizontal: false, vertical: true)
                Text(contribution.inherited ? L10n.tr("Inherited source") : L10n.tr("BetterWispr history"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            Link(contribution.reference, destination: contribution.source)
                .font(.callout.monospacedDigit())
                .accessibilityLabel(L10n.tr("Contribution %@ by %@", contribution.reference, contributor))
        }
    }
}
