// SPDX-License-Identifier: GPL-3.0-only
import AppKit
@preconcurrency import AVFoundation
import CoreAudio
import SwiftUI
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@MainActor
private final class FixtureMicrophone: DictationMicrophoneInput {
    let device = AudioInputDevice(id: "fixture", name: "Fixture microphone")
    let deviceID = AudioDeviceID(kAudioObjectUnknown)
    let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
    var isRunning: Bool { receiver != nil }
    var error: (any Error)? { nil }
    private var receiver: MicrophoneDelivery.Receiver?
    private let sample: Float

    init(sample: Float) { self.sample = sample }

    func start(receive: @escaping MicrophoneDelivery.Receiver) async throws {
        receiver = receive
        try emit(sample)
    }

    func stop() { receiver = nil }

    func emit(_ sample: Float) throws {
        guard let receiver else { return }
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 3_200))
        buffer.frameLength = 3_200
        let channel = try #require(buffer.floatChannelData?[0])
        for frame in 0..<3_200 { channel[frame] = sample }
        receiver(buffer, AVAudioTime(sampleTime: 0, atRate: format.sampleRate))
    }
}

@Test @MainActor func pausingDetachesInputAndResumingAppendsToTheSameRecording() async throws {
    let first = FixtureMicrophone(sample: 0.1)
    let second = FixtureMicrophone(sample: 0.2)
    var inputs = [first, second]
    let recorder = AudioRecorder(microphoneAuthorization: .init(readStatus: { .granted }, prompt: { false })) {
        _ in inputs.removeFirst()
    }
    defer { recorder.cancel() }

    try await recorder.start()
    #expect(recorder.capturedDuration == 0.2)
    #expect(recorder.pause())
    #expect(!first.isRunning)
    #expect(!recorder.pause())
    try first.emit(0.9)
    #expect(recorder.capturedDuration == 0.2)
    let prefix = try await recorder.pausedAudio(after: 0)
    #expect(prefix.endFrame == 3_200)
    let prefixURL = try #require(prefix.url)
    defer { try? FileManager.default.removeItem(at: prefixURL) }
    #expect(try AVAudioFile(forReading: prefixURL).length == 3_200)

    try await recorder.resume()
    #expect(!recorder.isPaused)
    #expect(second.isRunning)
    #expect(recorder.capturedDuration == 0.4)
    #expect(recorder.pause())
    let audio = try await recorder.finish()
    defer { try? FileManager.default.removeItem(at: audio.url) }

    #expect(audio.duration == 0.4)
    #expect(audio.hasSpeech)
    let file = try AVAudioFile(forReading: audio.url)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 6_400))
    try file.read(into: buffer)
    let channel = try #require(buffer.floatChannelData?[0])
    #expect(buffer.frameLength == 6_400)
    #expect(channel[0] == 0.1)
    #expect(channel[3_199] == 0.1)
    #expect(channel[3_200] == 0.2)
    #expect(channel[6_399] == 0.2)

    let suffix = try await AudioRecorder.copyAudio(audio.url, from: prefix.endFrame)
    let suffixURL = try #require(suffix)
    defer { try? FileManager.default.removeItem(at: suffixURL) }
    let suffixFile = try AVAudioFile(forReading: suffixURL)
    try suffixFile.read(into: buffer)
    #expect(buffer.frameLength == 3_200)
    #expect(channel[0] == 0.2)
    #expect(try await AudioRecorder.copyAudio(audio.url, from: 6_400) == nil)
}

@Test @MainActor func failedResumeKeepsPausedDictationAvailableToFinish() async throws {
    let first = FixtureMicrophone(sample: 0.1)
    var attempts = 0
    let recorder = AudioRecorder(microphoneAuthorization: .init(readStatus: { .granted }, prompt: { false })) { _ in
        attempts += 1
        guard attempts == 1 else { throw AudioRecordingError.unavailable }
        return first
    }
    defer { recorder.cancel() }

    try await recorder.start()
    #expect(recorder.pause())
    await #expect(throws: AudioRecordingError.self) { try await recorder.resume() }
    #expect(recorder.isPaused)
    let audio = try await recorder.finish()
    defer { try? FileManager.default.removeItem(at: audio.url) }
    #expect(audio.duration == 0.2)
    #expect(audio.hasSpeech)
}

@MainActor
private final class FixturePausedSpeechProvider: SpeechProvider {
    var onProgress: (@MainActor @Sendable (Double) -> Void)?
    var onPartialTranscript: (@MainActor @Sendable (String) -> Void)?
    var recognizedSamples: [Float] = []

    func prepare(model: SpeechModel, download: Bool) async throws {}
    func cancel() {}

    func transcribe(audioURL: URL, language: String?, vocabulary: [String]) async throws -> String {
        let file = try AVAudioFile(forReading: audioURL)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1))
        try file.read(into: buffer)
        let sample = try #require(buffer.floatChannelData?[0][0])
        recognizedSamples.append(sample)
        return sample < 0.15 ? "Mardi à 10 heures." : "Apporter le dossier."
    }
}

@Test @MainActor func pauseEditorFeedsEditedPrefixAndOnlyNewAudioToTranslation() async throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    var inputs = [FixtureMicrophone(sample: 0.1), FixtureMicrophone(sample: 0.2)]
    let authorization = MicrophoneAuthorization(readStatus: { .granted }, prompt: { false })
    let recorder = AudioRecorder(microphoneAuthorization: authorization) { _ in inputs.removeFirst() }
    let speech = FixturePausedSpeechProvider()
    let connection = SpeechConnection(api: .openAICompatible)
    var translationSource: String?
    let model = AppModel(store: LocalStore(directory: directory), startsServices: false,
                         translateDictation: { source, target, _ in
                             #expect(target == "en")
                             translationSource = source
                             return "Friday at eleven. Bring the file."
                         }, permissions: AppPermissions(microphone: authorization,
                                                        isAccessibilityGranted: { false },
                                                        promptForAccessibility: {}, openSettings: { _ in }),
                         audioRecorder: recorder)
    defer { model.discardRecording() }
    model.settings.language = "fr"
    model.settings.notesConnections = [connection]
    model.settings.translationSelection = .connection(connection.id)
    model.settings.cleanup = .none
    model.settings.autoPaste = false
    model.settings.copyToClipboard = false
    model.settings.dictationReviewDelay = 0
    model.settings.soundEffects = false
    let parakeet = try #require(SpeechModel.catalog.first { $0.engine == .parakeet })
    model.selectModel(parakeet, prepared: speech)
    try await recorder.start()
    model.phase = .recording
    model.toggleDictationPause()
    #expect(model.showsPausedEditor)

    func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<150 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(condition())
    }

    try await waitUntil { model.pausedDraft != nil }
    #expect(model.pausedDraft?.text == "Mardi à 10 heures.")
    _ = NSApplication.shared
    model.settings.capsulePlacement = .bottomCenter
    let hover = CapsuleHover()
    let bounds = CGRect(origin: .zero, size: CapsulePlacement.bottomCenter.panelSize)
    let host = NSHostingView(rootView: CapsuleView(model: model, hover: hover))
    let panel = RecordingPanel(contentRect: bounds, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
    panel.isReleasedWhenClosed = false
    panel.alphaValue = 0
    panel.contentView = host
    panel.orderBack(nil)
    defer { panel.close() }

    try await waitUntil {
        host.layoutSubtreeIfNeeded()
        return hover.draftEditor != nil && hover.surface != nil
    }
    let pausedBubble = try #require(hover.draftEditor)
    let pausedBar = try #require(hover.surface)

    #expect(!model.showsTranscriptCapsule)
    if let path = ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] {
        let output = URL(fileURLWithPath: path, isDirectory: true)
        try ScribWaveVisualTests().export("capsule-pause-compacte", size: CapsulePlacement.bottomCenter.panelSize,
                                          scheme: .dark, to: output) {
            CapsuleView(model: model, hover: CapsuleHover())
        }
    }
    model.editPausedDraft("Vendredi à 11 heures.\n")
    model.toggleRecordingTranslation()
    model.chooseRecordingTranslationLanguage("en")
    model.toggleDictationPause()
    try await waitUntil { !model.isDictationPaused }
    #expect(model.liveTranscript.confirmed == "Vendredi à 11 heures.\n")
    try await waitUntil {
        host.layoutSubtreeIfNeeded()
        return hover.livePreview != nil
    }
    #expect(hover.livePreview == pausedBubble)
    #expect(hover.draftEditor == nil)
    #expect(hover.surface?.midX == pausedBar.midX)
    #expect(hover.surface?.maxY == pausedBar.maxY)

    #expect(!model.showsTranscriptCapsule)
    if let path = ProcessInfo.processInfo.environment["SCRIBWAVE_VISUAL_OUTPUT"] {
        let output = URL(fileURLWithPath: path, isDirectory: true)
        try ScribWaveVisualTests().export("capsule-reprise-compacte", size: CapsulePlacement.bottomCenter.panelSize,
                                          scheme: .dark, to: output) {
            CapsuleView(model: model, hover: CapsuleHover())
        }
    }
    model.toggleDictationPause()
    try await waitUntil { model.pausedDraft != nil }
    #expect(model.pausedDraft?.text == "Vendredi à 11 heures.\nApporter le dossier.")
    model.toggleRecording()
    try await waitUntil { model.phase.isAsking }
    #expect(translationSource == nil)
    model.answerQuestion(true)
    try await waitUntil { !model.phase.isAsking && !model.isBusy }
    #expect(translationSource == "Vendredi à 11 heures.\nApporter le dossier.")
    #expect(speech.recognizedSamples == [0.1, 0.2, 0.2])
    #expect(model.partialTranscript == "Friday at eleven. Bring the file.")
}

@Test func editedDictationAcceptsShortCoreAudioReadsFromAnUnaligned48kHzFrame() async throws {
    let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".caf")
    defer { try? FileManager.default.removeItem(at: source) }
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
    let frames: Int64 = 570_224
    let boundary: Int64 = 287_441
    do {
        let writer = try AVAudioFile(forWriting: source, settings: format.settings,
                                     commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800))
        let channel = try #require(buffer.floatChannelData?[0])
        var written: Int64 = 0
        while written < frames {
            buffer.frameLength = AVAudioFrameCount(min(frames - written, Int64(buffer.frameCapacity)))
            for index in 0..<Int(buffer.frameLength) {
                channel[index] = written + Int64(index) < boundary ? 0.1 : 0.2
            }
            try writer.write(from: buffer)
            written += Int64(buffer.frameLength)
        }
    }

    let result = try await AudioRecorder.copyAudio(source, from: boundary)
    let suffix = try #require(result)
    defer { try? FileManager.default.removeItem(at: suffix) }
    let file = try AVAudioFile(forReading: suffix)
    #expect(file.length == frames - boundary)
    let frame = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1))
    try file.read(into: frame)
    #expect(frame.floatChannelData?[0][0] == 0.2)
    file.framePosition = file.length - 1
    try file.read(into: frame)
    #expect(frame.floatChannelData?[0][0] == 0.2)
}
