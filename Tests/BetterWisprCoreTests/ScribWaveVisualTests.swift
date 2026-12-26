// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@MainActor
@Suite("ScribWave visual identity")
struct ScribWaveVisualTests {
    @Test(arguments: [196.0, 312.0])
    func capsuleProgressFollowsTheRoundedSurface(width: Double) {
        let rect = CGRect(x: 0, y: 0, width: width, height: 148)
        let empty = CapsuleProgressContour(cornerRadius: 24, fraction: 0).path(in: rect)
        let start = CapsuleProgressContour(cornerRadius: 24, fraction: 0.02).path(in: rect)
        let half = CapsuleProgressContour(cornerRadius: 24, fraction: 0.5).path(in: rect)
        let full = CapsuleProgressContour(cornerRadius: 24, fraction: 1).path(in: rect)
        let inset = CapsuleProgressContour.lineWidth / 2

        #expect(empty.isEmpty)
        #expect(firstPoint(of: start) == CGPoint(x: rect.midX, y: inset))
        #expect(start.boundingRect.maxX > rect.midX)
        #expect(start.boundingRect.height < 0.01)
        #expect(!half.isEmpty)
        #expect(!isClosed(half))
        #expect(isClosed(full))
        #expect(full.boundingRect == rect.insetBy(dx: inset, dy: inset))
        #expect(rect.contains(half.boundingRect))
        #expect(firstPoint(of: full) == CGPoint(x: rect.midX, y: inset))
        #expect(abs(half.boundingRect.minX - rect.midX) < 1)
        #expect(abs(half.boundingRect.maxY - (rect.maxY - inset)) < 1)
    }

    @Test(arguments: [196.0, 312.0])
    func contourSeamConvergesToTheExactTopCenterWithoutSnapping(width: Double) throws {
        let rect = CGRect(x: 0, y: 0, width: width, height: 148)
        let center = CGPoint(x: rect.midX, y: rect.minY + CapsuleProgressContour.lineWidth / 2)
        func endpoint(_ fraction: Double) throws -> CGPoint {
            let path = CapsuleProgressContour(cornerRadius: 24, fraction: fraction).path(in: rect)
            #expect(firstPoint(of: path) == center)
            #expect(!isClosed(path))
            var end: CGPoint?
            path.forEach {
                switch $0 {
                case .line(to: let point): end = point
                default: break
                }
            }
            return try #require(end)
        }
        let approaching = try endpoint(0.999)
        let nearlyClosed = try endpoint(0.999999)
        let almostEmpty = try endpoint(0.000001)
        #expect(approaching.x < nearlyClosed.x)
        #expect(nearlyClosed.x < center.x)
        #expect(almostEmpty.x > center.x)
        #expect(abs(center.x - nearlyClosed.x) < 0.002)
        #expect(abs(almostEmpty.x - center.x) < 0.002)
        #expect(nearlyClosed.y == center.y)
        #expect(almostEmpty.y == center.y)
        #expect(isClosed(CapsuleProgressContour(cornerRadius: 24, fraction: 1).path(in: rect)))
        #expect(CapsuleProgressContour(cornerRadius: 24, fraction: 0).path(in: rect).isEmpty)
    }

    @Test func contourClampsTimeAndStaysStillWithReduceMotion() {
        let start = ContinuousClock.now
        var countdown = CapsuleCardCountdown(seconds: 6, now: start)
        func progress(_ time: Duration, reduceMotion: Bool = false) -> Double {
            CapsuleProgressContour.remaining(countdown, at: start.advanced(by: time), reduceMotion: reduceMotion)
        }
        #expect(CapsuleProgressContour.lineWidth == 2.25)
        #expect(progress(.zero) == 1)
        #expect(progress(.seconds(3)) == 0.5)
        #expect(progress(.seconds(7)) == 0)
        #expect(progress(.seconds(3), reduceMotion: true) == 1)
        countdown.setPaused(true, at: start.advanced(by: .seconds(3)))
        #expect(countdown.deadline == nil)
        #expect(progress(.seconds(20)) == 0.5)
        countdown.setPaused(false, at: start.advanced(by: .seconds(20)))
        #expect(countdown.deadline == start.advanced(by: .seconds(23)))
        #expect(progress(.seconds(23)) == 0)
    }

    @Test func contourProgressIsContinuousAcrossDisplayFramesAndPause() {
        let start = ContinuousClock.now
        var countdown = CapsuleCardCountdown(seconds: 5, now: start)
        let samples = (0...60).map { frame in
            CapsuleProgressContour.remaining(countdown, at: start.advanced(by: .seconds(Double(frame) / 60)), reduceMotion: false)
        }
        for (previous, next) in zip(samples, samples.dropFirst()) {
            #expect(previous > next)
            #expect(abs(previous - next - 1.0 / 300) < 0.00001)
        }
        let pause = start.advanced(by: .seconds(1))
        countdown.setPaused(true, at: pause)
        let resumed = pause.advanced(by: .seconds(20))
        #expect(CapsuleProgressContour.remaining(countdown, at: resumed, reduceMotion: false) == samples[60])
        countdown.setPaused(false, at: resumed)
        #expect(CapsuleProgressContour.remaining(countdown, at: resumed, reduceMotion: false) == samples[60])
    }

    @Test func copyingAndUnavailablePasteDisplayDifferentStatuses() {
        let copied = Toast(.copied)
        let unavailable = Toast(.copiedForManualPaste)
        #expect(copied.title == L10n.tr("Text copied"))
        #expect(unavailable.title == L10n.tr("Automatic paste unavailable"))
        #expect(copied.title != unavailable.title)
        #expect(unavailable.message.contains("⌘V"))
        #expect(L10n.localized("Close", locale: Locale(identifier: "fr")) == "Fermer")
    }

    @Test func pasteRecoveryKeepsTheTranscriptAndDistinguishesARefusal() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false)
        model.settings.soundEffects = false
        let text = "Synthetic capsule text"
        model.showPasteRecovery(text, commandPosted: true, needsAccessibility: false)
        #expect(model.unverifiedPaste == text)
        #expect(model.failure == nil)
        #expect(model.cardDeadline != nil)
        #expect(!model.isBusy)
        #expect(model.shouldPausePasteCountdown(pointerInside: true, voiceOverEnabled: false))
        #expect(model.shouldPausePasteCountdown(pointerInside: false, voiceOverEnabled: true))
        #expect(!model.shouldPausePasteCountdown(pointerInside: false, voiceOverEnabled: false))

        let deadline = try #require(model.cardDeadline)
        let pauseAt = deadline.advanced(by: .seconds(-2))
        model.setPasteCountdownPaused(true, at: pauseAt)
        model.dismissExpiredCard(at: deadline.advanced(by: .seconds(1)))
        #expect(model.unverifiedPaste == text)
        #expect(model.cardCountdown?.remaining(at: deadline) == .seconds(2))

        model.setPasteCountdownPaused(false, at: deadline)
        let resumedDeadline = try #require(model.cardDeadline)
        #expect(resumedDeadline == deadline.advanced(by: .seconds(2)))
        model.dismissExpiredCard(at: resumedDeadline.advanced(by: .milliseconds(-1)))
        #expect(model.phase == .pasteUnverified(text))
        model.dismissExpiredCard(at: resumedDeadline)
        #expect(model.phase == .idle)
        #expect(model.cardCountdown == nil)
        #expect(!model.shouldPausePasteCountdown(pointerInside: true, voiceOverEnabled: true))
        #expect(model.pasteRecoveryCopies == [text])

        let second = "A later dictation"
        model.showPasteRecovery(second, commandPosted: false, needsAccessibility: true)
        let refused = try #require(model.failure)
        #expect(refused.title == L10n.tr("Automatic paste unavailable"))
        #expect(refused.needsAccessibility)
        #expect(refused.clipboardText == second)
        #expect(!refused.clipboardContainsText)
        let blockedDeadline = try #require(model.cardDeadline)
        #expect(model.shouldPausePasteCountdown(pointerInside: true, voiceOverEnabled: false))
        model.dismissExpiredCard(at: blockedDeadline)
        #expect(model.phase == .idle)
        #expect(model.pasteRecoveryCopies == [text, second])
        #expect(model.history.isEmpty)
        #expect(Toast(.pasteNotAttempted).title != Toast(.pasteUnconfirmed).title)
    }

    @Test(arguments: ["en", "fr"])
    func actionRowWrapsAtNarrowWidths(language: String) {
        let locale = Locale(identifier: language)
        let label = ScribWaveActionLabel(
            title: L10n.localized("Import from BetterWispr…", locale: locale),
            detail: L10n.localized("Bring over history, vocabulary and compatible settings.", locale: locale),
            symbol: "tray.and.arrow.down")
        let host = NSHostingController(rootView: label)
        let wide = host.sizeThatFits(in: .init(width: 560, height: 250))
        let narrow = host.sizeThatFits(in: .init(width: 240, height: 250))
        #expect(narrow.width <= 240)
        #expect(narrow.height > wide.height)
    }

    @Test(arguments: ["en", "fr"], ["Check paste access in Paste help, or paste now with ⌘V.",
                                      "Paste access is unavailable. Open Paste help or copy your dictation.",
                                      "No paste shortcut was issued. Copy your dictation to paste it manually.",
                                      "Check the target app. You can still copy this dictation from the ScribWave menu during this session."])
    func compactClipboardCardFitsAboveTheBottomMargin(language: String, guidanceKey: String) {
        let locale = Locale(identifier: language)
        let card = ClipboardResultCard(
            text: "Please send the revised schedule before Thursday’s design review.",
            guidance: L10n.localized(guidanceKey, locale: locale),
            permissionActionTitle: L10n.localized("Paste help", locale: locale),
            previewLines: 2, copyAgain: {}, openAccessibility: { Issue.record("Rendering must not open help") }, dismiss: {},
            clipboardContainsText: false, showsAccessibility: true)
        let available = CapsulePlacement.capsuleHeight - CapsulePlacement.bottomCenter.contentInsets.bottom
        let host = NSHostingController(rootView: card.frame(width: 312))
        let measured = host.sizeThatFits(in: .init(width: 312, height: 1000))
        #expect(measured.height <= available)
    }

    @Test(arguments: [false, true])
    func pasteHelpWindowContentFitsWithoutOpeningSettings(usesProtectionOverride: Bool) {
        let host = NSHostingController(rootView: PasteRecoveryHelpView(
            usesProtectionOverride: usesProtectionOverride,
            openSettings: { Issue.record("Rendering must not open System Settings") }))
        let measured = host.sizeThatFits(in: .init(width: 540, height: 630))
        #expect(measured.width <= 540)
        #expect(measured.height <= 630)
        #expect(L10n.localized("Paste help", locale: Locale(identifier: "fr")) == "Aide au collage")
    }

    // This test is opt-in because native SwiftUI drawing needs a WindowServer.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] != nil))
    func renderNativeScreensWithFixtures() throws {
        let exportPath = try #require(ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"])
        try #require(L10n.locale.identifier == "en")
        _ = NSApplication.shared

        let output = URL(fileURLWithPath: exportPath, isDirectory: true)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false,
                             permissions: AppPermissions(microphone: .init(readStatus: { .denied }, prompt: { false }),
                                                         isAccessibilityGranted: { false },
                                                         promptForAccessibility: {}, openSettings: { _ in }))
        let discovery = WorkspaceImportDiscovery(
            candidates: [URL(fileURLWithPath: "/Demo/BetterWispr/workspace.json")], initialDirectory: nil)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        for appearance in [ColorScheme.light, .dark] {
            let name = appearance == .light ? "light" : "dark"
            for viewport in [CGSize(width: 760, height: 520), CGSize(width: 920, height: 680)] {
                try export("onboarding-\(name)-\(Int(viewport.width))", size: viewport, scheme: appearance, to: output) {
                    OnboardingView(model: model, monitorsSystem: false)
                }
            }
            for width: CGFloat in [430, 620] {
                let size = CGSize(width: width, height: 520)
                let suffix = "\(name)-\(Int(width))"
                try export("project-settings-\(suffix)", size: size, scheme: appearance, to: output) {
                    WorkspaceImportButton(model: model, result: .constant(nil), detailed: true)
                        .padding(22)
                }
                try export("migration-\(suffix)", size: size, scheme: appearance, to: output) {
                    WorkspaceImportView(model: model, result: .constant(nil), discovery: discovery)
                }
            }
        }
        model.phase = .unpasted("Please send the revised schedule before Thursday’s design review.")
        try export("capsule-manual-paste", size: .init(width: 440, height: 240), scheme: .dark, to: output) {
            CapsuleView(model: model, hover: CapsuleHover())
        }
        model.phase = .failed(.pasteBlocked("Please send the revised schedule before Thursday’s design review."))
        try export("capsule-accessibility", size: .init(width: 440, height: 240), scheme: .dark, to: output) {
            CapsuleView(model: model, hover: CapsuleHover())
        }
        try export("toast-text-copied", size: .init(width: 340, height: 144), scheme: .light, to: output) {
            ToastView(toast: Toast(.copied), dismiss: {})
        }
    }

    @Test func contributorCreditsHaveDistinctPublicSourcesAndLocalizedSummaries() {
        let credits = ContributorCredits.all
        #expect(Set(credits.map(\.id)).count == credits.count)
        #expect(credits.filter { $0.name == "Romain04240" }.count == 1)
        #expect(credits.contains { $0.name == "Kartik Labhshetwar" })
        let contributions = credits.flatMap(\.contributions)
        #expect(contributions.contains { $0.inherited })
        #expect(contributions.contains { !$0.inherited })
        for contribution in contributions {
            #expect(contribution.source.host == "github.com")
            #expect(!contribution.source.path.contains("@"))
            #expect(L10n.localized(contribution.summary, locale: Locale(identifier: "fr")) != contribution.summary)
        }
    }

    @Test func contributorCardsSortByLatestVerifiedDateThenStableIdentity() {
        let credits = ContributorCredits.all
        #expect(credits.first?.name == "joenewbry")
        #expect(credits.filter { $0.lastContribution == nil }.isEmpty)
        #expect(credits.compactMap(\.lastContribution) == credits.compactMap(\.lastContribution).sorted(by: >))
        for credit in credits {
            #expect(credit.publicIdentity?.profile.scheme == "https")
            #expect(credit.publicIdentity?.profile.host == "github.com")
            #expect(credit.publicIdentity?.avatar.host == "avatars.githubusercontent.com")
            #expect(credit.contributions.compactMap(\.date) == credit.contributions.compactMap(\.date).sorted(by: >))
        }
        let older = Date(timeIntervalSince1970: 1)
        let newer = Date(timeIntervalSince1970: 2)
        func item(_ n: Int, _ date: Date?) -> ContributorCredit.Contribution {
            .init(summary: "fixture", reference: "#\(n)", source: URL(string: "https://github.com/example/example/pull/\(n)")!,
                  inherited: true, date: date)
        }
        let sorted = ContributorCredits.newestFirst([
            .init("unknown", item(1, nil)), .init("z", item(2, newer)), .init("A", item(3, older), item(4, newer)),
            .init("last", item(5, older))
        ])
        #expect(sorted.map(\.name) == ["A", "z", "last", "unknown"])
        #expect(sorted.first?.contributions.map(\.reference) == ["#4", "#3"])
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] != nil))
    func renderNativeCreditsWithFixtures() throws {
        let exportPath = try #require(ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"])
        try #require(L10n.locale.identifier == "en")
        _ = NSApplication.shared
        let output = URL(fileURLWithPath: exportPath, isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let version = try String(contentsOf: root.appending(path: "VERSION"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let updater = AppUpdater()
        try #require(!updater.isConfigured)
        for appearance in [ColorScheme.light, .dark] {
            let name = appearance == .light ? "light" : "dark"
            try export("about-credits-\(name)", size: CGSize(width: 720, height: 780), scheme: appearance, to: output) {
                AboutView(updater: updater, shortcut: AppSettings().shortcut, displayedVersion: version)
            }
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] != nil))
    func renderAutomaticPastePermissionGuide() throws {
        let path = try #require(ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"])
        _ = NSApplication.shared
        let output = URL(fileURLWithPath: path, isDirectory: true)
        for scheme in [ColorScheme.light, .dark] {
            let name = scheme == .light ? "light" : "dark"
            try export("paste-recovery-help-\(name)", size: CGSize(width: 540, height: 630), scheme: scheme, to: output) {
                PasteRecoveryHelpView(usesProtectionOverride: true,
                                      openSettings: { Issue.record("Rendering must not open System Settings") })
            }
            try export("paste-recovery-legacy-\(name)", size: CGSize(width: 540, height: 630), scheme: scheme, to: output) {
                PasteRecoveryHelpView(usesProtectionOverride: false,
                                      openSettings: { Issue.record("Rendering must not open System Settings") })
            }
        }
    }

    @Test func dashboardHelpCoversEveryPageAndRoutesPasteHelpWithoutRequestingPermission() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        var opened = 0
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false,
                             permissions: AppPermissions(microphone: .init(readStatus: { .denied }, prompt: { false }),
                                                         isAccessibilityGranted: { false },
                                                         promptForAccessibility: { Issue.record("Help must not request permission") },
                                                         openSettings: { _ in Issue.record("Help must not open settings automatically") }))
        model.settings.completedOnboardingVersion = AppModel.onboardingVersion
        model.onShowDashboard = { opened += 1 }
        #expect(!model.needsOnboarding)
        #expect(Set(HelpTopic.groups.flatMap { $0.1 }) == Set(HelpTopic.allCases))
        #expect(HelpTopic.groups.flatMap { $0.1 }.count == HelpTopic.allCases.count)
        #expect(Set(HelpTopic.allCases.map(\.destination)) == Set(AppPage.allCases.filter { $0 != .help }))
        #expect(AppPage.sections.last?.pages == [.settings, .help, .about])
        model.showPasteHelp()
        #expect(model.selectedPage == .help)
        #expect(model.selectedHelpTopic == .paste)
        #expect(opened == 1)
        #expect(HelpTopic.paste.destination == .settings)
        model.selectDashboardPage(.models)
        model.selectDashboardPage(.help)
        #expect(model.selectedHelpTopic == nil)
        #expect(L10n.localized("Help", locale: Locale(identifier: "fr")) == "Aide")
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] != nil))
    func renderDashboardHelp() throws {
        let path = try #require(ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"])
        _ = NSApplication.shared
        let output = URL(fileURLWithPath: path, isDirectory: true)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false,
                             permissions: AppPermissions(microphone: .init(readStatus: { .denied }, prompt: { false }),
                                                         isAccessibilityGranted: { false },
                                                         promptForAccessibility: { Issue.record("Rendering must not request permission") },
                                                         openSettings: { _ in Issue.record("Rendering must not open Settings") }, pasteSettingsPane: .protectionOverride))
        model.settings.completedOnboardingVersion = AppModel.onboardingVersion
        model.selectedPage = .help
        for scheme in [ColorScheme.light, .dark] {
            let name = scheme == .light ? "light" : "dark"
            model.selectedHelpTopic = nil
            try export("dashboard-help-index-\(name)", size: CGSize(width: 920, height: 680), scheme: scheme, to: output) {
                DashboardView(model: model)
            }
            model.selectedHelpTopic = .paste
            try export("dashboard-paste-help-\(name)", size: CGSize(width: 920, height: 680), scheme: scheme, to: output) {
                DashboardView(model: model)
            }
        }
    }

    @Test func reviewEditorMeasuresVisualLinesAndCapsOverflow() {
        let two = "Première ligne\nDeuxième ligne"
        let four = two + "\nTroisième ligne\nQuatrième ligne"
        let measure: (String) -> CGFloat = { ReviewEditorLayout.height(for: $0, width: 532, maximumHeight: 360) }
        #expect(measure("") >= ReviewEditorLayout.minimumHeight)
        #expect(measure(two) > measure("Première ligne"))
        #expect(measure(four) > measure(two))
        #expect(measure(two + "\n") > measure(two))
        let wrapped = String(repeating: "Une phrase qui revient à la ligne. ", count: 7)
        #expect(measure(wrapped) > measure("Une phrase courte."))
        let long = (1...80).map { "Ligne \($0)" }.joined(separator: "\n")
        #expect(measure(long) == 360)
    }

    @Test func nativeReviewCapsuleGrowsAndShrinksWithEdits() async throws {
        _ = NSApplication.shared
        let fixture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: fixture) }
        let model = AppModel(store: LocalStore(directory: fixture), startsServices: false)
        let two = "Première ligne\nDeuxième ligne"
        let transcript = Transcript(text: two, rawText: two, duration: 2, modelName: "Fixture", language: "fr")
        let review = Task { await model.awaitDictationReview(transcript, seconds: 5, saveHistory: false) }
        defer {
            model.finishDictationReview(.cancel)
            review.cancel()
        }
        for _ in 0..<100 where model.phase != .reviewing { await Task.yield() }
        try #require(model.phase == .reviewing)
        let hover = CapsuleHover()
        hover.reviewEditorHeightLimit = 200
        let view = CapsuleView(model: model, hover: hover)
        let bounds = CGRect(x: 0, y: 0, width: CapsuleHover.reviewWidth, height: 500)
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }

        func layoutHeight() throws -> CGFloat {
            for _ in 0..<5 {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
                host.layoutSubtreeIfNeeded()
            }
            return try #require(hover.reviewPanelHeight)
        }
        func findEditor(in view: NSView) -> ReviewTextEditor.Editor? {
            if let editor = view as? ReviewTextEditor.Editor { return editor }
            return view.subviews.lazy.compactMap { findEditor(in: $0) }.first
        }
        let previewHeight = try layoutHeight()
        if let path = ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] {
            let output = URL(fileURLWithPath: path, isDirectory: true)
            try export("relire-compact-coherent", size: CGSize(width: CapsuleHover.reviewWidth, height: ceil(previewHeight)),
                       scheme: .dark, to: output) { view }
        }
        model.expandDictationReview()
        let twoHeight = try layoutHeight()
        #expect(abs(twoHeight - previewHeight) < 12)
        let editor = try #require(findEditor(in: host))
        let addition = "\nTroisième ligne\nQuatrième ligne"
        let four = two + addition
        editor.insertText(addition, replacementRange: NSRange(location: (two as NSString).length, length: 0))
        #expect(model.dictationReview?.text == four)
        let fourHeight = try layoutHeight()
        #expect(fourHeight > twoHeight)
        #expect(findEditor(in: host) === editor)

        editor.insertText("", replacementRange: NSRange(location: (two as NSString).length,
                                                         length: (addition as NSString).length))
        #expect(model.dictationReview?.text == two)
        #expect(try layoutHeight() == twoHeight)

        model.dictationReview?.text = Array(repeating: two, count: 30).joined(separator: "\n")
        let cappedHeight = try layoutHeight()
        #expect(cappedHeight > fourHeight)
        #expect(cappedHeight < 380)

        if let path = ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] {
            let output = URL(fileURLWithPath: path, isDirectory: true)
            model.dictationReview?.text = two
            try export("relire-deux-lignes", size: CGSize(width: CapsuleHover.reviewWidth, height: ceil(twoHeight)), scheme: .dark, to: output) { view }
            model.dictationReview?.text = four
            try export("relire-quatre-lignes", size: CGSize(width: CapsuleHover.reviewWidth, height: ceil(fourHeight)), scheme: .dark, to: output) { view }
        }

        model.finishDictationReview(.copy)
        #expect(await review.value.action == .copy)
    }

    private func isClosed(_ path: Path) -> Bool {
        var closed = false
        path.forEach { if case .closeSubpath = $0 { closed = true } }
        return closed
    }

    private func firstPoint(of path: Path) -> CGPoint? {
        var start: CGPoint?
        path.forEach { if case .move(to: let point) = $0, start == nil { start = point } }
        return start
    }

    private func export<Content: View>(_ name: String, size: CGSize, scheme: ColorScheme, to output: URL,
                                       @ViewBuilder content: () -> Content) throws {
        let bounds = CGRect(origin: .zero, size: size)
        let host = NSHostingView(rootView: content()
            .frame(width: size.width, height: size.height)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, scheme)
            .transaction { $0.disablesAnimations = true })
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = host
        defer { window.close() }
        host.frame = bounds
        for _ in 0..<5 {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.layoutSubtreeIfNeeded()
        }
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0))
        bitmap.size = size
        host.cacheDisplay(in: bounds, to: bitmap)
        let background = bitmap.colorAt(x: 0, y: 0)
        let hasDrawing = stride(from: 8, to: bitmap.pixelsWide, by: 13).contains { x in
            stride(from: 8, to: bitmap.pixelsHigh, by: 13).contains { y in
                bitmap.colorAt(x: x, y: y) != background
            }
        }
        try #require(hasDrawing, "Native capture for \(name) is flat")
        let png = try #require(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: output.appendingPathComponent(name + ".png"), options: .withoutOverwriting)
    }
}
