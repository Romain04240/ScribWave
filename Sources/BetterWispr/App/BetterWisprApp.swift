// Modified for ScribWave. See NOTICE.
import AppKit
import BetterWisprCore
import CoreServices
import SwiftUI

struct BetterWisprApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.openWindow) private var openWindow
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        Window(ScribWaveIdentity.name, id: "dashboard") {
            ZStack {
                if delegate.model.needsOnboarding {
                    OnboardingView(model: delegate.model)
                        .windowChromeHidden()
                        .transition(.opacity)
                } else {
                    DashboardView(model: delegate.model)
                        .transition(.opacity)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                delegate.model.refreshPermissions()
            }
            .frame(minWidth: 760, minHeight: 520)
            .environment(\.appTheme, delegate.model.settings.theme)
            .modifier(DashboardOpenRoute(delegate: delegate))
            .animation(.easeInOut(duration: 0.4), value: delegate.model.needsOnboarding)
        }
        .defaultSize(width: 920, height: 680)
        .commands {
            SidebarCommands()
            CommandGroup(after: .appInfo) {
                ProjectUpdateButton(updater: delegate.model.updater)
                ProjectCreditsButton(model: delegate.model)
                ProjectWindowButton(.history)
            }
            CommandGroup(after: .saveItem) {
                Button(L10n.tr("Export History…")) { delegate.model.exportHistory() }
                    .disabled(delegate.model.history.isEmpty)
            }
            CommandGroup(after: .newItem) {
                Button(delegate.model.phase == .recording ? L10n.tr("Finish dictation") : L10n.tr("Start dictation")) {
                    delegate.model.toggleRecording()
                }
                Button(L10n.tr("Cancel dictation")) { delegate.model.cancelRecording() }
                    .keyboardShortcut(.escape, modifiers: [])
                    .disabled(!delegate.model.isBusy)
            }
            CommandGroup(after: .help) {
                Button(L10n.tr("Paste help"), action: delegate.model.showPasteHelp)
                WelcomeGuideButton(model: delegate.model)
            }
        }
        .onChange(of: scenePhase, initial: true) {
            delegate.connectDashboard { [openWindow] in
                openWindow(id: "dashboard")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
        }

        Window(ProjectWindow.history.title, id: ProjectWindow.history.rawValue) {
            ReleaseHistoryView(updater: delegate.model.updater)
        }
        .defaultSize(width: 640, height: 640)
        .commandsRemoved()
    }
}

private struct DashboardOpenRoute: ViewModifier {
    let delegate: AppDelegate
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.onAppear {
            delegate.connectDashboard { [openWindow] in
                openWindow(id: "dashboard")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
        }
    }
}

private struct ProjectCreditsButton: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L10n.tr("Contributors")) {
            model.selectedPage = .about
            openWindow(id: "dashboard")
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
        .disabled(model.needsOnboarding)
    }
}

private struct WelcomeGuideButton: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L10n.tr("Show Welcome Guide")) {
            model.showOnboarding()
            openWindow(id: "dashboard")
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
        .disabled(model.needsOnboarding)
    }
}

struct TranslationLanguageChoices: View {
    let selection: String?
    let select: (String?) -> Void

    var body: some View {
        languageButton(L10n.tr("No translation"), code: nil)
        Divider()
        ForEach(Self.sortedLanguages, id: \.self) { code in
            languageButton(Self.name(for: code), code: code)
        }
    }

    static var sortedLanguages: [String] {
        DictationTranslator.targetLanguages.sorted {
            name(for: $0).localizedStandardCompare(name(for: $1)) == .orderedAscending
        }
    }

    static func name(for code: String) -> String {
        L10n.locale.localizedString(forIdentifier: code) ?? code
    }

    private func languageButton(_ title: String, code: String?) -> some View {
        Button { select(code) } label: {
            if selection == code { Label(title, systemImage: "checkmark") }
            else { Text(verbatim: title) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var capsule: CapsuleController?
    private var notetaker: NotetakerController?
    private var statusMenu: StatusMenuController?
    private var started = false
    private var dashboardRequested = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        model.applyDockVisibility()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        start()
    }

    func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        guard Self.isInteractiveOpen(NSAppleEventManager.shared().currentAppleEvent) else { return false }
        requestDashboard()
        return true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        requestDashboard()
        return false
    }

    static func isInteractiveOpen(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventClass == AEEventClass(kCoreEventClass),
              event.eventID == AEEventID(kAEOpenApplication) else { return false }
        let launchReason = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
        for backgroundReason in [AEKeyword(keyAELaunchedAsLogInItem), AEKeyword(keyAELaunchedAsServiceItem)] {
            if event.paramDescriptor(forKeyword: backgroundReason) != nil || launchReason == backgroundReason {
                return false
            }
        }
        return true
    }

    func connectDashboard(_ open: @escaping () -> Void) {
        model.onShowDashboard = open
        if dashboardRequested { requestDashboard() }
    }

    private func requestDashboard() {
        dashboardRequested = model.onShowDashboard == nil
        model.onShowDashboard?()
    }

    func start() {
        guard !started else { return }
        started = true
        model.telemetry.record(.appLaunched(.current()))
        model.pruneHistoryAtLaunch()
        capsule = CapsuleController(model: model)
        model.onPresentationChange = { [weak self] in self?.capsule?.update() }
        notetaker = NotetakerController(model: model)
        model.onShowNotetaker = { [weak self] in self?.notetaker?.show($0) }
        model.startDictationShortcut()
        let menu = StatusMenuController(model: model, openDashboard: { [weak self] in self?.requestDashboard() })
        menu.start()
        statusMenu = menu
        capsule?.update()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if !model.restoreMicrophoneKey(quitting: true) {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = L10n.tr("Couldn’t restore the microphone key")
            alert.informativeText = L10n.tr("The microphone key may stay remapped after quitting. Keep ScribWave open to retry in Settings.")
            alert.addButton(withTitle: L10n.tr("Keep ScribWave Open"))
            alert.addButton(withTitle: L10n.tr("Quit Anyway"))
            guard alert.runModal() == .alertSecondButtonReturn else { return .terminateCancel }
        }
        model.keepDictationForQuit()
        model.discardRecording()
        let telemetryFlush = model.telemetry.flushAtQuit()
        let pending = model.mediaPauser.pending
        guard pending != nil || telemetryFlush != nil else { return .terminateNow }
        Task {
            await pending?.value
            await telemetryFlush?.value
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.discardRecording()
        model.meetings.endForQuit()
        model.transcriptions.endForQuit()
        capsule?.close()
        notetaker?.close()
        LlamaEngine.shared.shutdown()
    }
}

private extension View {
    @ViewBuilder func windowChromeHidden() -> some View {
        if #available(macOS 15, *) {
            toolbar(removing: .title)
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else {
            self
        }
    }
}
