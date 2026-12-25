// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import BetterWisprCore
import Observation

@MainActor
final class StatusMenuController: NSObject {
    enum Interaction: Equatable {
        case dashboard, menu

        init(eventType: NSEvent.EventType?, modifiers: NSEvent.ModifierFlags = []) {
            self = eventType == .rightMouseUp || (eventType == .leftMouseUp && modifiers.contains(.control))
                ? .menu : .dashboard
        }
    }

    private let model: AppModel
    private let openDashboard: () -> Void
    private var statusItem: NSStatusItem?

    init(model: AppModel, openDashboard: @escaping () -> Void) {
        self.model = model
        self.openDashboard = openDashboard
    }

    func start() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(activate(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.setAccessibilityLabel(ScribWaveIdentity.name)
        button.setAccessibilityHelp(L10n.tr("Open the dashboard. Right-click for dictation controls."))
        button.setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: L10n.tr("Open dictation menu")) { [weak self, weak button] in
                guard let self, let button else { return false }
                let bottom = button.isFlipped ? button.bounds.maxY : button.bounds.minY
                return self.makeMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: bottom), in: button)
            }
        ])
        observeRecordingStatus()
    }

    private func observeRecordingStatus() {
        withObservationTracking {
            let recording = model.phase == .recording
            let button = statusItem?.button
            button?.image = recording ? NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil) : BrandGlyph.menuBarImage
            button?.toolTip = recording ? L10n.tr("Listening…") : ScribWaveIdentity.name
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeRecordingStatus() }
        }
    }

    @objc private func activate(_ sender: NSStatusBarButton) {
        let event = NSApplication.shared.currentEvent
        if let event, Interaction(eventType: event.type, modifiers: event.modifierFlags) == .menu {
            NSMenu.popUpContextMenu(makeMenu(), with: event, for: sender)
        } else {
            openDashboard()
        }
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(microphoneMenu())
        menu.addItem(modelMenu())
        menu.addItem(.separator())

        let recordingTitle = model.phase == .recording ? L10n.tr("Finish Dictation") : L10n.tr("Start Dictation")
        let recording = item(recordingTitle, enabled: model.phase != .preparing && model.phase != .transcribing) {
            [weak model] in model?.toggleRecording()
        }
        recording.attributedTitle = Self.shortcutLabel(recordingTitle, shortcut: model.settings.shortcut.displayName)
        menu.addItem(recording)
        if model.isBusy {
            menu.addItem(item(L10n.tr("Cancel")) { [weak model] in model?.cancelRecording() })
        }

        menu.addItem(translationMenu())
        if !model.pasteRecoveryCopies.isEmpty { menu.addItem(pasteRecoveryMenu()) }
        menu.addItem(.separator())
        let isTakingNotes = model.meetings.capturingID != nil
        menu.addItem(item(isTakingNotes ? L10n.tr("Stop Meeting") : L10n.tr("Start Meeting Notes")) { [weak model] in
            guard let model else { return }
            if model.meetings.capturingID == nil { model.startNotetaker() }
            else { model.meetings.stop() }
        })

        if model.updater.isConfigured, let version = model.updater.pendingVersion {
            menu.addItem(.separator())
            menu.addItem(item(L10n.tr("Review ScribWave %@ update…", version)) { [weak model] in
                model?.updater.checkForUpdates()
            })
        }
        menu.addItem(.separator())
        let quit = item(L10n.tr("Quit ScribWave")) { NSApplication.shared.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
        return menu
    }

    private func pasteRecoveryMenu() -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for (index, text) in model.pasteRecoveryCopies.enumerated().reversed() {
            let title = L10n.tr("Copy dictation %@ from this session", String(index + 1))
            submenu.addItem(item(title) { [weak model] in model?.copyText(text) })
        }
        return group(L10n.tr("Recover Dictations"), submenu: submenu)
    }

    private func microphoneMenu() -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        let automatic = model.automaticMicrophone.map { L10n.tr("Automatic (%@)", $0.name) } ?? L10n.tr("Automatic")
        submenu.addItem(item(automatic, checked: model.settings.microphone == nil) { [weak model] in
            model?.selectMicrophone(nil)
        })
        for device in model.microphoneChoices {
            let label = model.microphones.contains { $0.id == device.id } ? device.name : L10n.tr("%@ (not connected)", device.name)
            submenu.addItem(item(label, checked: model.settings.microphone?.id == device.id) { [weak model] in
                model?.selectMicrophone(device)
            })
        }
        return group(L10n.tr("Microphone"), submenu: submenu)
    }

    private func modelMenu() -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for speechModel in model.models.filter(model.isModelInstalled) {
            submenu.addItem(item(speechModel.localizedName, checked: model.selectedModel.id == speechModel.id, enabled: !model.isBusy) {
                [weak model] in model?.selectModel(speechModel)
            })
        }
        return group(L10n.tr("Model"), submenu: submenu, enabled: !model.isBusy && !submenu.items.isEmpty)
    }

    private func translationMenu() -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        let voice = item(L10n.tr("Say the translation language first"), checked: model.settings.voiceTranslationCommands) { [weak model] in
            guard let model else { return }
            model.setVoiceTranslationCommands(!model.settings.voiceTranslationCommands)
        }
        voice.toolTip = L10n.tr("Begin the dictation with a translation command, then say the message. The opening command sets the target language.")
        submenu.addItem(voice)
        submenu.addItem(item(L10n.tr("No translation"), checked: model.nextTranslationLanguage == nil) { [weak model] in
            model?.setNextTranslationLanguage(nil)
        })
        submenu.addItem(.separator())
        for language in TranslationLanguageChoices.sortedLanguages {
            submenu.addItem(item(TranslationLanguageChoices.name(for: language), checked: model.nextTranslationLanguage == language) {
                [weak model] in model?.setNextTranslationLanguage(language)
            })
        }
        let title = model.nextTranslationLanguage.map {
            L10n.tr("Translate next dictation to %@", TranslationLanguageChoices.name(for: $0))
        } ?? L10n.tr("Translate next dictation")
        return group(title, submenu: submenu)
    }

    static func shortcutLabel(_ title: String, shortcut: String) -> NSAttributedString {
        let font = NSFont.menuFont(ofSize: 0)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let titleWidth = (title as NSString).size(withAttributes: attributes).width
        let shortcutWidth = (shortcut as NSString).size(withAttributes: attributes).width
        let paragraph = NSMutableParagraphStyle()
        paragraph.tabStops = [NSTextTab(textAlignment: .right, location: max(205, ceil(titleWidth + shortcutWidth + 24)))]
        let label = NSMutableAttributedString(string: title + "\t" + shortcut, attributes: attributes)
        label.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: label.length))
        label.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor,
                           range: NSRange(location: label.length - shortcut.utf16.count, length: shortcut.utf16.count))
        return label
    }

    private func group(_ title: String, submenu: NSMenu, enabled: Bool = true) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        item.isEnabled = enabled
        return item
    }

    private func item(_ title: String, checked: Bool = false, enabled: Bool = true, action: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(invoke(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = action
        item.state = checked ? .on : .off
        item.isEnabled = enabled
        return item
    }

    @objc private func invoke(_ sender: NSMenuItem) {
        (sender.representedObject as? () -> Void)?()
    }
}
