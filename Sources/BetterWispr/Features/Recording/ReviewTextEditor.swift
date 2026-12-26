import AppKit
import BetterWisprCore
import SwiftUI

@MainActor
enum TranscriptTextLayout {
    static let font = NSFont.systemFont(ofSize: 13)
    static let inset = NSSize(width: 8, height: 6)
    static let viewportHeight = height(lines: 3)
    static let compactViewportHeight = height(lines: 2)

    private static func height(lines: CGFloat) -> CGFloat {
        ceil(NSLayoutManager().defaultLineHeight(for: font) * lines + inset.height * 2)
    }
}

/// Keep the recording bar anchored and give only the final text more room when it needs it.
@MainActor
struct DictationReviewLayout {
    let originalText: String
    let placement: CapsulePlacement
    let visibleSize: CGSize
    let textWidth: CGFloat
    let viewportHeight: CGFloat
    let panelSize: CGSize

    init(text: String, placement: CapsulePlacement, visible: CGSize) {
        originalText = text
        self.placement = placement
        visibleSize = visible
        let base = placement.panelSize
        let compactWidth: CGFloat = placement.restsAtBottom ? 376 : 88
        let compactHeight = TranscriptTextLayout.compactViewportHeight
        let fitsCompact = Self.textHeight(text, width: compactWidth) <= compactHeight
        let room = max(compactWidth, visible.width - 64)
        textWidth = placement.restsAtBottom && !fitsCompact ? min(752, room) : compactWidth
        let maxHeight = max(compactHeight, min(320, floor(visible.height * 0.45)))
        let requestedHeight = fitsCompact ? compactHeight : Self.textHeight(text, width: textWidth)
        viewportHeight = min(maxHeight, max(compactHeight, requestedHeight))
        panelSize = placement.restsAtBottom
            ? CGSize(width: max(base.width, textWidth + 32), height: max(base.height, viewportHeight + 64))
            : base
    }

    private static func textHeight(_ text: String, width: CGFloat) -> CGFloat {
        let inset = TranscriptTextLayout.inset
        let storage = NSTextStorage(string: text, attributes: [.font: TranscriptTextLayout.font])
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: max(1, width - inset.width * 2),
                                                     height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        storage.addLayoutManager(layout)
        layout.addTextContainer(container)
        layout.ensureLayout(for: container)
        return ceil(max(layout.usedRect(for: container).maxY, layout.extraLineFragmentRect.maxY) + inset.height * 2)
    }
}

/// Native editing retains macOS selection, context menus, keyboard shortcuts and accessibility.
struct ReviewTextEditor: NSViewRepresentable {
    @Binding var text: String
    let didFocus: (Bool) -> Void
    let memorize: (String) -> Void
    let reportMenu: (Bool) -> Void
    let isEditable: Bool
    let requestsKeyboard: Bool
    var compact = false

    final class Editor: NSTextView {
        var reportFocus: ((Bool) -> Void)?
        var memorize: ((String) -> Void)?
        var reportMenu: ((Bool) -> Void)?
        private var menuObservers: [NSObjectProtocol] = []

        func stopObservingMenu() {
            menuObservers.forEach(NotificationCenter.default.removeObserver)
            menuObservers.removeAll()
        }

        // A nonactivating panel asks the hit view whether this click needs keyboard focus.
        override var needsPanelToBecomeKey: Bool { isEditable }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { isEditable }

        override func mouseDown(with event: NSEvent) {
            if isEditable, let window, window.canBecomeKey, window.firstResponder !== self {
                window.makeFirstResponder(self)
            }
            super.mouseDown(with: event)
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
        var requestedKeyboard = false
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
        editor.frame.size = NSSize(width: 0, height: compact
                                   ? TranscriptTextLayout.compactViewportHeight : TranscriptTextLayout.viewportHeight)
        editor.isRichText = false
        editor.allowsUndo = true
        editor.usesFontPanel = false
        editor.drawsBackground = false
        editor.insertionPointColor = .white
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainerInset = TranscriptTextLayout.inset
        editor.textContainer?.lineFragmentPadding = 0
        loadText(in: editor)
        editor.delegate = context.coordinator
        scroll.documentView = editor
        configure(editor, context: context)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? Editor else { return }
        context.coordinator.parent = self
        configure(editor, context: context)
        if editor.string != text {
            loadText(in: editor)
            editor.scrollRangeToVisible(NSRange(location: 0, length: 0))
        }
        let coordinator = context.coordinator
        let request = isEditable && requestsKeyboard
        defer { coordinator.requestedKeyboard = request }
        guard request, !coordinator.requestedKeyboard else { return }
        // SwiftUI is applying the new editable state. Transfer focus after that update.
        DispatchQueue.main.async { [weak editor, weak coordinator] in
            guard let editor, let coordinator, coordinator.requestedKeyboard, editor.isEditable,
                  let window = editor.window, window.canBecomeKey else { return }
            if window.firstResponder !== editor { window.makeFirstResponder(editor) }
        }
    }

    private func loadText(in editor: Editor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: TranscriptTextLayout.font, .foregroundColor: NSColor.white]
        editor.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attributes))
        editor.typingAttributes = attributes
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
        if editor.isEditable != isEditable { editor.isEditable = isEditable }
        if editor.isSelectable != isEditable { editor.isSelectable = isEditable }
        editor.setAccessibilityLabel(L10n.tr(isEditable ? "Edit final dictation" : "Transcript ready"))
        let coordinator = context.coordinator
        editor.reportFocus = { focused in coordinator.parent.didFocus(focused) }
        editor.memorize = { phrase in coordinator.parent.memorize(phrase) }
        editor.reportMenu = { active in coordinator.parent.reportMenu(active) }
    }
}
