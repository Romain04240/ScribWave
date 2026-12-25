// Modified for ScribWave. See NOTICE.
import AppKit
import BetterWisprCore
import SwiftUI

enum OnboardingPracticeReadiness: Equatable {
    case chooseModel, needsMicrophone, ready
}

enum OnboardingStep: Int, CaseIterable {
    case welcome, permissions, model, practice

    var title: String {
        switch self {
        case .welcome: L10n.tr("Talk instead of type")
        case .permissions: L10n.tr("Two quick permissions")
        case .model: L10n.tr("Get the speech model")
        case .practice: L10n.tr("Try it now")
        }
    }

    var subtitle: String {
        switch self {
        case .welcome: L10n.tr("Speak in any app and your words appear where your cursor is.")
        case .permissions: L10n.tr("ScribWave needs your microphone to hear you. Accessibility lets it paste text for you.")
        case .model: L10n.tr("Choose a speech model. Downloaded models run offline.")
        case .practice: L10n.tr("Say a sentence and watch it turn into text.")
        }
    }

    var symbol: String? {
        switch self {
        case .welcome: nil
        case .permissions: "hand.raised.fill"
        case .model: "cpu.fill"
        case .practice: "mic.fill"
        }
    }
}

struct OnboardingView: View {
    @Bindable var model: AppModel
    @State private var step: OnboardingStep
    @State private var forward = true
    @State private var openedPasteSettings = false
    @State private var appleSpeechAvailable = false
    @State private var progressError: String?
    @State private var workspaceImportResult: WorkspaceImportResult?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    private let monitorsSystem: Bool

    init(model: AppModel, monitorsSystem: Bool = true) {
        self.model = model
        self.monitorsSystem = monitorsSystem
        _step = State(initialValue: OnboardingStep(rawValue: model.settings.onboardingStep) ?? .welcome)
    }

    private var speechChoices: [SpeechModel] {
        let recommended = Self.speechChoices(from: model.models, appleSpeechAvailable: appleSpeechAvailable)
        return recommended + model.models.filter {
            $0.processingLocation.isOnDevice && !$0.isUnavailable(appleSpeechAvailable: appleSpeechAvailable)
                && model.isModelInstalled($0) && !recommended.contains($0)
        }
    }
    private var shortcut: String { model.settings.shortcut.displayName }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                page
                    .id(step)
                    .transition(pageTransition)
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity)
            }
            bottomBar
        }
        .modifier(ThemedPage())
        .alert(L10n.tr("Could not save onboarding progress"),
               isPresented: Binding(get: { progressError != nil }, set: { if !$0 { progressError = nil } })) {
            Button(L10n.tr("OK"), role: .cancel) { progressError = nil }
        } message: {
            Text(progressError ?? "")
        }
        .onChange(of: step, initial: true) { _, step in
            guard monitorsSystem, step == .permissions, model.usesProtectionOverride,
                  model.settings.autoPaste, !openedPasteSettings else { return }
            model.refreshPermissions()
            guard !model.accessibilityGranted else { return }
            openedPasteSettings = true
            model.openAccessibilitySettings()
        }
        .task {
            guard monitorsSystem else { return }
            appleSpeechAvailable = model.appleSpeechAvailable
            while !Task.isCancelled {
                model.refreshPermissions()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard monitorsSystem else { return }
            appleSpeechAvailable = model.appleSpeechAvailable
        }
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                           removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScribWaveIntroPanel(title: step.title, subtitle: step.subtitle, symbol: step.symbol)
            content
            if step != .welcome, workspaceImportResult != nil {
                WorkspaceImportButton(model: model, result: $workspaceImportResult, showsImportAction: false)
            }
        }
        .frame(maxWidth: 650)
        .padding(.horizontal, 22)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome: welcome
        case .permissions: permissions
        case .model: modelChoice
        case .practice: practice
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(model.settings.dictationMode != .toggle
                ? L10n.tr("Hold %@ to start dictating", shortcut)
                : L10n.tr("Press %@ to start dictating", shortcut), systemImage: "keyboard")
            Label(L10n.tr("Built-in models keep your audio on this Mac"), systemImage: "lock.fill")
            Label(L10n.tr("Add names and terms in Vocabulary"), systemImage: "character.book.closed")
            Label(L10n.tr("ScribWave does not send usage telemetry."), systemImage: "lock.shield")
            WorkspaceImportButton(model: model, result: $workspaceImportResult)
        }
        .font(.body)
        .labelStyle(OnboardingLabelStyle())
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ScribWavePanel())
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 14) {
            PermissionRow(title: L10n.tr("Microphone"), detail: L10n.tr("Required to dictate."),
                          granted: model.microphoneGranted, actionTitle: model.microphoneActionTitle,
                          requestDisabled: model.microphoneActionDisabled, action: model.requestMicrophone)
            Divider()
            if model.usesProtectionOverride {
                PastePermissionGuide(openSettings: model.openAccessibilitySettings)
            } else {
                PermissionRow(title: L10n.tr("Paste into apps"),
                              detail: L10n.tr("In System Settings → Privacy & Security → Accessibility, enable ScribWave. If it isn’t listed, add the ScribWave app you opened."),
                              granted: model.accessibilityGranted, actionTitle: model.accessibilityActionTitle,
                              action: model.requestAccessibility)
                Text(L10n.tr("Optional. Without it, text is copied to your clipboard."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ScribWavePanel())
    }

    private var modelChoice: some View {
        Form {
            ForEach(speechChoices) { speechModel in
                speechModelRow(speechModel)
            }
            speakerDetectionRow
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .frame(height: 236)
        .modifier(ScribWavePanel())
    }

    static func speechChoices(from models: [SpeechModel], appleSpeechAvailable: Bool) -> [SpeechModel] {
        (["parakeet-ultra"] + (appleSpeechAvailable ? ["apple"] : []))
            .compactMap { id in models.first { $0.id == id } }
    }

    static func canContinue(from step: OnboardingStep, selected: SpeechModel, appleSpeechAvailable: Bool) -> Bool {
        step != .model || !selected.isUnavailable(appleSpeechAvailable: appleSpeechAvailable)
    }

    static func practiceReadiness(selected: SpeechModel, isInstalled: Bool,
                                  appleSpeechAvailable: Bool, microphoneGranted: Bool) -> OnboardingPracticeReadiness {
        guard selected.processingLocation.isOnDevice, isInstalled,
              !selected.isUnavailable(appleSpeechAvailable: appleSpeechAvailable) else { return .chooseModel }
        return microphoneGranted ? .ready : .needsMicrophone
    }

    private var practiceReadiness: OnboardingPracticeReadiness {
        Self.practiceReadiness(selected: model.selectedModel, isInstalled: model.isModelInstalled(model.selectedModel),
                               appleSpeechAvailable: appleSpeechAvailable, microphoneGranted: model.microphoneGranted)
    }

    @ViewBuilder private func speechModelRow(_ speechModel: SpeechModel) -> some View {
        let selected = model.selectedModel.id == speechModel.id
        let installation = model.installation?.id == speechModel.id ? model.installation : nil
        let installed = model.isModelInstalled(speechModel)
        LabeledContent {
            if let installation, installation.failure == nil {
                HStack {
                    ProgressView(value: installation.progress).frame(width: 120)
                    Button(L10n.tr("Cancel"), action: model.cancelInstallation)
                }
            } else if installed && selected {
                ready
            } else if installed {
                Button(L10n.tr("Use")) { model.selectModel(speechModel) }
                    .disabled(model.isBusy)
            } else {
                Button(installation == nil ? L10n.tr("Download %@", String(speechModel.localizedSizeLabel)) : L10n.tr("Retry")) {
                    model.installModel(speechModel)
                }
                .disabled(model.isInstalling)
            }
        } label: {
            HStack(spacing: 6) {
                Text(speechModel.localizedName)
                if speechModel.id == "parakeet-ultra" { Text(L10n.tr("Recommended")).font(.caption).foregroundStyle(.secondary) }
            }
            Text(modelDetail(for: speechModel, installation: installation))
        }
    }

    @ViewBuilder private var speakerDetectionRow: some View {
        let installation = model.installation?.id == AppModel.speakerDetectionID ? model.installation : nil
        LabeledContent {
            if model.speakerDetectionInstalled {
                ready
            } else if let installation, installation.failure == nil {
                HStack {
                    ProgressView(value: installation.progress).frame(width: 120)
                    Button(L10n.tr("Cancel"), action: model.cancelInstallation)
                }
            } else if model.speakerDetectionQueued {
                Button(L10n.tr("Cancel")) { model.speakerDetectionQueued = false }
            } else {
                Button(installation == nil ? L10n.tr("Download") : L10n.tr("Retry"), action: model.installSpeakerDetection)
            }
        } label: {
            Text(L10n.tr("Speaker detection"))
            Text(speakerDetectionDetail(installation))
        }
    }

    private func speakerDetectionDetail(_ installation: ModelInstallation?) -> String {
        if let installation, !model.speakerDetectionInstalled {
            return installation.failure.map { L10n.tr("Download stopped: %@", String($0)) } ?? installation.progressLabel
        }
        if model.speakerDetectionQueued { return L10n.tr("Downloads when the speech model is ready.") }
        return L10n.tr("Optional. Tells the voices in your meetings apart, on this Mac.")
    }

    private var ready: some View {
        Label {
            Text(L10n.tr("Ready"))
        } icon: {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        }
        .foregroundStyle(.secondary)
    }

    private func modelDetail(for speechModel: SpeechModel, installation: ModelInstallation?) -> String {
        if let installation {
            return installation.failure.map { L10n.tr("Download stopped: %@", String($0)) } ?? installation.progressLabel
        }
        if speechModel.id == "apple" { return L10n.tr("Uses macOS on-device speech recognition. No download.") }
        let selected = model.selectedModel
        return Self.selectedModelNote(selected: selected, isInstalled: model.isModelInstalled(selected), choices: speechChoices) ?? speechModel.localizedDetail
    }

    static func selectedModelNote(selected: SpeechModel, isInstalled: Bool, choices: [SpeechModel]) -> String? {
        guard !choices.contains(where: { $0.id == selected.id }) else { return nil }
        if selected.engine == .apple { return L10n.tr("Apple on-device speech isn’t available for your language on this Mac. Pick a model here to continue.") }
        return isInstalled ? L10n.tr("You’re using %@. Parakeet Ultra is recommended.", String(selected.localizedName)) : nil
    }

    private var practice: some View {
        VStack(spacing: 16) {
            Waveform(mode: waveformMode, animated: !reduceMotion, color: .accentColor)
                .scaleEffect(2.5)
                .frame(width: 44, height: 36)
                .accessibilityHidden(true)
            Text(practiceText)
                .font(model.partialTranscript.isEmpty ? .body : .title3)
                .foregroundStyle(model.partialTranscript.isEmpty ? .secondary : .primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.updatesFrequently)
            practiceAction
        }
        .frame(maxWidth: .infinity, minHeight: 130)
        .padding(20)
        .modifier(ScribWavePanel(highlighted: true))
    }

    private var waveformMode: Waveform.Mode {
        switch model.phase {
        case .recording: .listening(model.voiceLevels)
        case .transcribing: .processing
        default: .waiting
        }
    }

    private var practiceText: String {
        switch practiceReadiness {
        case .chooseModel: return L10n.tr("Choose an available local speech model, download one, or finish setup and try later.")
        case .needsMicrophone: return L10n.tr("Allow microphone access to try dictation.")
        case .ready: break
        }
        if let failure = model.failure { return failure.message }
        if !model.partialTranscript.isEmpty { return model.partialTranscript }
        if model.isBusy { return model.statusMessage }
        if model.settings.dictationMode != .toggle { return L10n.tr("Hold %@, say something, then let go.", String(shortcut)) }
        return L10n.tr("Press %@, say something, then press it again.", String(shortcut))
    }

    @ViewBuilder private var practiceAction: some View {
        switch practiceReadiness {
        case .chooseModel:
            Button(L10n.tr("Choose a speech model…")) { go(to: .model) }
        case .needsMicrophone:
            Button(model.microphoneActionTitle, action: model.requestMicrophone)
                .disabled(model.microphoneActionDisabled)
        case .ready:
            Button(model.phase == .recording ? L10n.tr("Finish dictation") : L10n.tr("Start dictation"),
                   action: model.toggleRecording)
                .disabled(model.isBusy && model.phase != .recording)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                progressDots
                navigationButtons
            }
            .frame(maxWidth: 650)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var navigationButtons: some View {
        HStack(spacing: 12) {
            if step == .welcome {
                Button(L10n.tr("Skip"), action: finish)
            } else {
                Button(L10n.tr("Back")) { go(to: OnboardingStep(rawValue: step.rawValue - 1)) }
            }
            Spacer()
            if step == .practice {
                Button(practiceReadiness == .ready ? L10n.tr("Done") : L10n.tr("Finish without trying"), action: finish)
                    .buttonStyle(ScribWavePrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
            } else {
                Button(L10n.tr("Continue")) { go(to: OnboardingStep(rawValue: step.rawValue + 1)) }
                    .buttonStyle(ScribWavePrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(!Self.canContinue(from: step, selected: model.selectedModel, appleSpeechAvailable: appleSpeechAvailable))
            }
        }
        .disabled(step == .practice && model.isBusy)
    }

    private var progressDots: some View {
        let title = L10n.tr("Step %@ of %@", String(step.rawValue + 1), String(OnboardingStep.allCases.count))
        let accent = ScribWavePalette.accent(for: scheme)
        return HStack(spacing: 12) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                ForEach(OnboardingStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(item == step ? accent : item.rawValue < step.rawValue ? accent.opacity(0.46) : Color.primary.opacity(0.12))
                        .frame(width: 18, height: 4)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func go(to target: OnboardingStep?) {
        guard let target else { return }
        do {
            try model.setOnboardingStep(target.rawValue)
        } catch {
            progressError = error.localizedDescription
            return
        }
        forward = target.rawValue > step.rawValue
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.45)) { step = target }
        model.telemetry.record(.onboardingStepReached(target.rawValue))
    }

    private func finish() {
        do { try model.finishOnboarding() }
        catch { progressError = error.localizedDescription }
    }
}

private struct OnboardingLabelStyle: LabelStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.icon
                .foregroundStyle(ScribWavePalette.accent(for: scheme))
                .frame(width: 22)
            configuration.title
        }
    }
}
