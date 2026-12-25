// SPDX-License-Identifier: GPL-3.0-only
@preconcurrency import AVFoundation
import Foundation
import Testing
@testable import BetterWisprCore

@Test func dictationRetriesSilentStartupOnceAcrossBluetoothCaptureChanges() {
    var signal = InputSignalMonitor()
    signal.watchesBluetoothDropouts = true
    signal.beginInput(isBluetooth: true)
    #expect(signal.observe([], limit: 100) == nil)
    #expect(signal.observe([(99, 0)], limit: 100) == nil)
    #expect(signal.observe([(1, 0)], limit: 100) == .restart)
    #expect(signal.observe([(100, 0)], limit: 100) == nil)

    signal.beginInput(isBluetooth: true)
    #expect(signal.observe([(99, 0)], limit: 100) == nil)
    #expect(signal.observe([(1, 0)], limit: 100) == .interrupted)
    #expect(signal.observe([(100, 0)], limit: 100) == nil)
}

@Test func dictationRequiresConsecutiveZerosAndActiveBluetoothMonitoring() {
    var signal = InputSignalMonitor()
    signal.beginInput(isBluetooth: true)
    #expect(signal.observe([(1, 0.001), (100, 0)], limit: 100) == nil)
    signal.watchesBluetoothDropouts = true
    #expect(signal.observe([(99, 0), (1, 0.00001), (99, 0)], limit: 100) == nil)
    #expect(signal.observe([(1, 0)], limit: 100) == .interrupted)

    signal.beginInput(isBluetooth: false)
    #expect(signal.observe([(1, 0.00001), (500, 0)], limit: 100) == nil)
}

@Test func dictationFinalizationSeesBluetoothDropoutBeforeItsCallbackAndKeepsRecordedSamples() throws {
    let rate = 16_000.0
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 3_200))
    buffer.frameLength = buffer.frameCapacity
    let samples = try #require(buffer.floatChannelData?[0])
    let url = FileManager.default.temporaryDirectory.appending(path: "scribwave-synthetic-\(UUID()).caf")
    defer { try? FileManager.default.removeItem(at: url) }
    let writer = try RecordingWriter(url: url, format: format, threshold: 0.002)
    writer.beginInput(isBluetooth: true)
    writer.watchForBluetoothDropouts()

    for index in 0..<Int(buffer.frameLength) { samples[index] = 0.05 }
    #expect(writer.writeMonitored(buffer).1 == nil)
    for index in 0..<Int(buffer.frameLength) { samples[index] = 0 }
    for _ in 0..<9 { #expect(writer.writeMonitored(buffer).1 == nil) }
    #expect(writer.writeMonitored(buffer).1 == .interrupted)

    // Finalize directly from the worker result, without consuming any MainActor notification.
    let result = writer.finish()
    #expect(result.error as? AudioRecordingError == .inputStalled)
    #expect(result.hasSpeech)
    #expect(result.duration == 2.2)
    let file = try AVAudioFile(forReading: url)
    #expect(file.length == 35_200)
    try file.read(into: buffer, frameCount: 32)
    #expect(samples[0] == 0.05)
}
