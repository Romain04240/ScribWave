// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@Suite("On-demand macOS permissions")
@MainActor
struct PermissionRequestsTests {
    @Test func dictationAndMeetingsShareOneInFlightMicrophonePrompt() async {
        let fake = PermissionFixture()
        let dictation = AudioRecorder(microphoneAuthorization: fake.microphone)
        let meeting = MeetingRecorder(microphoneAuthorization: fake.microphone)
        let first = Task { try await dictation.start() }
        await fake.waitForMicrophonePrompt()

        var meetingStarted = false
        let second = Task {
            meetingStarted = true
            try await meeting.start(silenceThreshold: 0.002, microphone: nil)
        }
        while !meetingStarted { await Task.yield() }
        fake.answerMicrophonePrompt(.denied)
        for recording in [first, second] {
            do {
                try await recording.value
                Issue.record("Recording should stop at the microphone permission check.")
            } catch AudioRecordingError.permissionDenied {
                // The fixture stops before reaching a real input or system audio tap.
            } catch {
                Issue.record("Unexpected recording error: \(error)")
            }
        }
        #expect(fake.microphonePrompts == 1)
        #expect(meeting.systemAudioIssue == nil)
    }

    @Test func microphoneSettingsActionWaitsForAnExplicitClickAfterDenial() async throws {
        let fake = PermissionFixture()
        let directory = FileManager.default.temporaryDirectory.appending(path: "scribwave-permissions-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false, permissions: fake.actions)

        model.requestMicrophone()
        model.requestMicrophone()
        await fake.waitForMicrophonePrompt()
        #expect(model.microphoneRequestPending)
        #expect(model.microphoneActionDisabled)
        fake.answerMicrophonePrompt(.denied)

        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while model.microphoneRequestPending, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(!model.microphoneRequestPending)
        #expect(model.microphonePermissionStatus == .denied)
        #expect(fake.microphonePrompts == 1)
        #expect(fake.opened.isEmpty)

        model.requestMicrophone()
        #expect(fake.microphonePrompts == 1)
        #expect(fake.opened == [.microphone])
        fake.microphoneStatus = .restricted
        model.requestMicrophone()
        #expect(model.microphoneActionDisabled)
        #expect(fake.opened == [.microphone])
    }

    @Test func accessibilityActionPromptsOnceThenUsesSettings() {
        let fake = PermissionFixture()
        let directory = FileManager.default.temporaryDirectory.appending(path: "scribwave-permissions-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false, permissions: fake.actions)

        #expect(fake.accessibilityPrompts == 0)
        model.requestAccessibility()
        #expect(fake.accessibilityPrompts == 1)
        #expect(!model.accessibilityGranted)
        #expect(fake.opened.isEmpty)

        model.requestAccessibility()
        #expect(fake.accessibilityPrompts == 1)
        #expect(fake.opened == [.accessibility])
        fake.accessibilityAllowed = true
        model.requestAccessibility()
        #expect(model.accessibilityGranted)
        #expect(fake.opened == [.accessibility])
    }

    @Test func automaticPasteUsesTheNewSettingsPaneOnMacOS27Point3() {
        for (major, minor, expected) in [(15, 7, false), (27, 2, false), (27, 3, true), (28, 0, true)] {
            let version = OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
            #expect(AppPermissions.usesProtectionOverride(on: version) == expected)
        }

        let fake = PermissionFixture()
        fake.pasteSettingsPane = .protectionOverride
        let directory = FileManager.default.temporaryDirectory.appending(path: "scribwave-permissions-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: LocalStore(directory: directory), startsServices: false, permissions: fake.actions)

        model.requestAccessibility()
        fake.accessibilityAllowed = true
        model.refreshPermissions()
        model.requestAccessibility()
        #expect(fake.opened == [.protectionOverride, .protectionOverride])
        #expect(fake.accessibilityPrompts == 0)
    }

    @Test func microphoneOnlyPromptsWhenAuthorizationIsUndetermined() async {
        let fake = PermissionFixture()
        for status in [MicrophoneAuthorization.Status.granted, .denied, .restricted] {
            fake.microphoneStatus = status
            let allowed = await fake.microphone.authorize()
            #expect(allowed == (status == .granted))
        }
        #expect(fake.microphonePrompts == 0)
    }
}

@MainActor
private final class PermissionFixture {
    var microphoneStatus: MicrophoneAuthorization.Status = .undetermined
    var accessibilityAllowed = false
    var pasteSettingsPane: AppPermissions.Pane = .accessibility
    private(set) var microphonePrompts = 0
    private(set) var accessibilityPrompts = 0
    private(set) var opened: [AppPermissions.Pane] = []
    private var promptStarted: CheckedContinuation<Void, Never>?
    private var answer: CheckedContinuation<Bool, Never>?

    lazy var microphone = MicrophoneAuthorization(readStatus: { [unowned self] in microphoneStatus }, prompt: {
        [unowned self] in
        microphonePrompts += 1
        guard microphonePrompts == 1 else { return false }
        return await withCheckedContinuation { continuation in
            answer = continuation
            promptStarted?.resume()
            promptStarted = nil
        }
    })

    var actions: AppPermissions {
        AppPermissions(microphone: microphone,
                       isAccessibilityGranted: { [unowned self] in accessibilityAllowed },
                       promptForAccessibility: { [unowned self] in accessibilityPrompts += 1 },
                       openSettings: { [unowned self] in opened.append($0) },
                       pasteSettingsPane: pasteSettingsPane)
    }

    func waitForMicrophonePrompt() async {
        if microphonePrompts == 0 {
            await withCheckedContinuation { promptStarted = $0 }
        }
    }

    func answerMicrophonePrompt(_ status: MicrophoneAuthorization.Status) {
        microphoneStatus = status
        answer?.resume(returning: status == .granted)
        answer = nil
    }
}
