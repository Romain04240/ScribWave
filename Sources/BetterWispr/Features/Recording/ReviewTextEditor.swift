import AppKit
import BetterWisprCore
import SwiftUI

@MainActor
enum ReviewEditorLayout {
    static let minimumHeight: CGFloat = 36
    static let fontSize: CGFloat = 16
    static let font = NSFont.systemFont(ofSize: fontSize)
    static let inset = NSSize(width: 8, height: 8)

    static func height(for text: String, width: CGFloat, maximumHeight: CGFloat) -> CGFloat {
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(
            width: max(1, width - inset.width * 2), height: CGFloat.greatestFiniteMagnitude
        ))
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        // The extra fragment is the empty line after a trailing Return.
        let bottom = max(manager.usedRect(for: container).maxY, manager.extraLineFragmentRect.maxY)
        return min(maximumHeight, max(minimumHeight, ceil(bottom + inset.height * 2)))
    }
}

/// Native editing retains macOS selection, context menus, keyboard shortcuts and accessibility.
struct ReviewTextEditor: NSViewRepresentable {
    @Binding var text: String
    let didFocus: (Bool) -> Void
    let memorize: (String) -> Void
    let reportMenu: (Bool) -> Void
    let maximumHeight: CGFloat

    final class Editor: NSTextView {
        var reportFocus: ((Bool) -> Void)?
        var memorize: ((String) -> Void)?
        var reportMenu: ((Bool) -> Void)?
        private var menuObservers: [NSObjectProtocol] = []

        func stopObservingMenu() {
            menuObservers.forEach(NotificationCenter.default.removeObserver)
            menuObservers.removeAll()
        }

        override func becomeFirstResponder() -> Bool {
            let accepted = super.becomeFirstResponder()
            if accepted { reportFocus?(true) }
            return accepted
        }

        override func resignFirstResponder() -> Bool {
            let accepted = super.resignFirstResponder()
            if accepted { reportFocus?(false) }
            return accepted
        }

        private var selectedPhrase: String? {
            let range = selectedRange()
            let source = string as NSString
            guard range.location != NSNotFound, range.length > 0,
                  range.location <= source.length, range.length <= source.length - range.location else { return nil }
            return ReviewVocabularyPhrase.validated(source.substring(with: range))
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            let menu = super.menu(for: event)
            guard let menu else { return nil }
            if let phrase = selectedPhrase {
                let item = NSMenuItem(title: L10n.tr("Remember spelling in Vocabulary"), action: #selector(rememberSelection(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = phrase
                menu.addItem(.separator())
                menu.addItem(item)
            }
            stopObservingMenu()
            let center = NotificationCenter.default
            menuObservers = [
                center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: menu, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reportMenu?(true) }
                },
                center.addObserver(forName: NSMenu.didEndTrackingNotification, object: menu, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reportMenu?(false) }
                }
            ]
            return menu
        }

        @objc private func rememberSelection(_ sender: NSMenuItem) {
            guard let phrase = sender.representedObject as? String, selectedPhrase == phrase else { return }
            memorize?(phrase)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ReviewTextEditor
        init(_ parent: ReviewTextEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? NSTextView, parent.text != editor.string else { return }
            parent.text = editor.string
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        let editor = Editor(usingTextLayoutManager: false)
        editor.frame.size = NSSize(width: 500, height: ReviewEditorLayout.minimumHeight)
        editor.isRichText = false
        editor.allowsUndo = true
        editor.isEditable = true
        editor.isSelectable = true
        editor.drawsBackground = false
        editor.font = ReviewEditorLayout.font
        editor.textColor = .white
        editor.insertionPointColor = .white
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainerInset = ReviewEditorLayout.inset
        editor.string = text
        editor.delegate = context.coordinator
        editor.setAccessibilityLabel(L10n.tr("Edit final dictation"))
        scroll.documentView = editor
        configure(editor, context: context)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? Editor else { return }
        context.coordinator.parent = self
        configure(editor, context: context)
        if editor.string != text { editor.string = text }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: ReviewEditorLayout.height(for: text, width: width,
                                                                        maximumHeight: maximumHeight))
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        guard let editor = scroll.documentView as? Editor else { return }
        editor.stopObservingMenu()
        editor.delegate = nil
        editor.reportFocus = nil
        editor.memorize = nil
        editor.reportMenu = nil
    }

    private func configure(_ editor: Editor, context: Context) {
        let coordinator = context.coordinator
        editor.reportFocus = { focused in coordinator.parent.didFocus(focused) }
        editor.memorize = { phrase in coordinator.parent.memorize(phrase) }
        editor.reportMenu = { active in coordinator.parent.reportMenu(active) }
    }
}
