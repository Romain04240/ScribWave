// SPDX-License-Identifier: GPL-3.0-only
import BetterWisprCore
import SwiftUI

/// Every section of the dashboard has an explanation and a navigation-only shortcut.
enum HelpTopic: String, CaseIterable, Identifiable {
    case dictation, paste, overview, insights, meetings, calendar, transcribe, history, models, vocabulary, style, settings, about

    static let groups: [(String, [HelpTopic])] = [
        ("Getting started", [.dictation, .paste, .overview, .models]),
        ("Your work", [.history, .insights, .transcribe, .meetings, .calendar]),
        ("Personalize and learn", [.vocabulary, .style, .settings, .about])
    ]

    var id: String { rawValue }
    var destination: AppPage {
        switch self {
        case .dictation, .paste, .settings: .settings
        case .overview: .overview
        case .insights: .insights
        case .meetings: .meetings
        case .calendar: .calendar
        case .transcribe: .transcribe
        case .history: .history
        case .models: .models
        case .vocabulary: .vocabulary
        case .style: .style
        case .about: .about
        }
    }

    var title: String {
        switch self {
        case .dictation: L10n.tr("Dictation and shortcuts")
        case .paste: L10n.tr("Paste help")
        default: destination.title
        }
    }

    var symbol: String {
        switch self {
        case .dictation: "mic"
        case .paste: "lock.shield"
        default: destination.symbol
        }
    }

    var summary: String {
        switch self {
        case .dictation: L10n.tr("Start, finish or cancel a dictation.")
        case .paste: L10n.tr("Restore permissions or recover text safely.")
        case .overview: L10n.tr("See the current setup and recent activity.")
        case .insights: L10n.tr("Understand your local dictation statistics.")
        case .meetings: L10n.tr("Record and review meeting notes.")
        case .calendar: L10n.tr("Connect a calendar for meeting context.")
        case .transcribe: L10n.tr("Turn an existing recording into text.")
        case .history: L10n.tr("Find, copy or export earlier dictations.")
        case .models: L10n.tr("Choose a speech model and manage local downloads.")
        case .vocabulary: L10n.tr("Teach useful names, terms and corrections.")
        case .style: L10n.tr("Adapt formatting, cleanup and writing modes.")
        case .settings: L10n.tr("Manage shortcuts, microphone, appearance and permissions.")
        case .about: L10n.tr("Learn about the project, credits and license.")
        }
    }

    var instructions: [String] {
        switch self {
        case .dictation: [
            L10n.tr("Place the cursor in the destination app. Use your configured keyboard shortcut or the microphone button in the floating capsule to start dictation."),
            L10n.tr("With hold-to-talk, hold the shortcut while speaking and release it to finish. With toggle mode, use the shortcut again to finish. Escape cancels a recording."),
            L10n.tr("Configure the shortcut, microphone, and dictation behavior in Settings. If the transcription does not paste, check Paste help.")]
        case .paste: [] // The permission article is shared with the capsule fallback.
        case .overview: [L10n.tr("Home shows readiness, recent dictations and shortcuts to models and permissions. If a local model or permission is missing, its setup action takes you to the relevant control.")]
        case .insights: [L10n.tr("Insights summarizes the dictations saved in local history. Disabling history or removing older entries changes the statistics.")]
        case .meetings: [L10n.tr("Start the notetaker for a meeting you are authorized to record. Choose the appropriate audio and models, then stop the recording when finished."), L10n.tr("Review the transcript and meeting notes in Notetaker. Recording and calendar access are optional; tell other participants when required.")]
        case .calendar: [L10n.tr("Calendar is optional. Enable its permission in Settings and choose the calendars you want ScribWave to show. The calendar itself does not authorize recording.")]
        case .transcribe: [L10n.tr("Choose an existing supported audio or video file and a transcription model. Review the transcript before copying or exporting it. Local models process on your Mac; an external provider receives the audio if selected.")]
        case .history: [L10n.tr("History shows the dictations you chose to keep on this Mac. Open an entry to review, copy or export it. You can turn off history or change how long it is retained in Settings."), L10n.tr("A failed automatic paste can also be recovered from the ScribWave menu during the current session, even with history disabled.")]
        case .models: [L10n.tr("Choose a speech model compatible with your Mac and dictation language. Download a local model before using it. Local models keep audio on the Mac; a selected external provider may receive your audio."), L10n.tr("Use Models to see what is installed, switch the active model or manage its downloads.")]
        case .vocabulary: [L10n.tr("Add names, unusual words, or phrases that are often misrecognized. Use corrections for recurring mistakes; your personal entries take priority over built-in spelling hints.")]
        case .style: [L10n.tr("Use Style to configure writing modes or cleanup for supported languages and apps. Formatting and translation depend on the selected provider and compatible models. Review text before sending it.")]
        case .settings: [L10n.tr("Customize your shortcuts, microphone, appearance, history retention and optional integrations. Use the permission section to manage microphone, accessibility and calendar access; these are controlled by macOS."), L10n.tr("The optional BetterWispr import previews compatible history, vocabulary and settings before importing. It leaves the original workspace unchanged.")]
        case .about: [L10n.tr("About identifies ScribWave and acknowledges contributors. Release history lists changes. The official application is free of charge and the maintained source is under GPLv3; upstream and dependency credits remain preserved.")]
        }
    }
}

struct HelpCenterView: View {
    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Color.clear.frame(height: 0).id("help-top")
                    if let topic = model.selectedHelpTopic {
                        article(topic)
                    } else {
                        index
                    }
                }
                .frame(maxWidth: 860, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .onChange(of: model.selectedHelpTopic) { _, _ in reader.scrollTo("help-top", anchor: .top) }
        }
    }

    private var index: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 14) {
                ScribWaveIcon(symbol: "questionmark.circle", size: 46)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Using ScribWave"))
                        .font(.largeTitle.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.tr("Find out what each feature does and jump straight to its settings."))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .modifier(ScribWavePanel(highlighted: true))

            ForEach(HelpTopic.groups, id: \.0) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr(group.0)).font(.headline).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 5) {
                        ForEach(group.1) { topic in
                            Button { model.selectedHelpTopic = topic } label: {
                                ScribWaveActionLabel(title: topic.title, detail: topic.summary, symbol: topic.symbol)
                            }
                            .buttonStyle(ScribWaveActionButtonStyle())
                            .accessibilityIdentifier("help-topic-\(topic.rawValue)")
                        }
                    }
                    .padding(8)
                    .modifier(ScribWavePanel())
                }
            }
        }
    }

    @ViewBuilder private func article(_ topic: HelpTopic) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { model.selectedHelpTopic = nil } label: {
                Label(L10n.tr("All help topics"), systemImage: "chevron.left")
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("help-back")

            if topic == .paste {
                PasteRecoveryHelpContent(usesProtectionOverride: model.usesProtectionOverride,
                                         openSettings: model.openAccessibilitySettings)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    ScribWaveIcon(symbol: topic.symbol, size: 42)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(topic.title).font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                        Text(topic.summary).foregroundStyle(.secondary)
                    }
                }
                if topic == .dictation {
                    Label(L10n.tr("Current shortcut: %@", model.settings.shortcut.displayName), systemImage: "keyboard")
                        .font(.callout.weight(.semibold))
                        .padding(12)
                        .modifier(ScribWavePanel(highlighted: true))
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(topic.instructions.enumerated()), id: \.offset) { index, instruction in
                        HStack(alignment: .top, spacing: 9) {
                            Text("\(index + 1)").font(.caption.weight(.bold)).foregroundStyle(ScribWavePalette.accent(for: scheme))
                                .frame(width: 22, height: 22)
                                .background(.secondary.opacity(0.10), in: Circle())
                            Text(instruction).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(16)
                .modifier(ScribWavePanel())
            }
            Button {
                model.selectedPage = topic.destination
            } label: {
                Label(L10n.tr("Go to %@", topic.destination.title), systemImage: "arrow.right.circle")
            }
            .buttonStyle(ScribWavePrimaryButtonStyle())
            .accessibilityIdentifier("help-open-destination")
            if topic == .dictation {
                Button(L10n.tr("Paste help")) { model.selectedHelpTopic = .paste }
                    .buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
