// SPDX-License-Identifier: GPL-3.0-only
@preconcurrency import AVFoundation
import CoreAudio
import Testing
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
