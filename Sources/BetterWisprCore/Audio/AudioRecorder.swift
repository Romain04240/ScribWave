// Modified for ScribWave. See NOTICE.
import Accelerate
@preconcurrency import AVFoundation
import Foundation
import OSLog

public struct RecordedAudio: Sendable {
    public let url: URL
    public let duration: TimeInterval
    public let hasSpeech: Bool
}

/// A recording that capture interrupted; `audio` holds what reached the file, which the catcher now owns.
public struct RecordingInterruption: LocalizedError {
    public let audio: RecordedAudio
    public let cause: any Error
    public var errorDescription: String? { cause.localizedDescription }

    public init(audio: RecordedAudio, cause: any Error) {
        self.audio = audio
        self.cause = cause
    }

    public func discardAudio() {
        try? FileManager.default.removeItem(at: audio.url)
    }
}

public enum AudioRecordingError: LocalizedError {
    case permissionDenied, unavailable, inputStalled, alreadyRecording, notRecording

    public var errorDescription: String? {
        switch self {
        case .permissionDenied: L10n.tr("Allow Microphone access for ScribWave in System Settings → Privacy & Security.")
        case .unavailable: L10n.tr("No microphone input is available. Check your input device in Sound settings.")
        case .inputStalled: L10n.tr("The microphone stopped delivering audio. Reconnect it or choose another input in Settings.")
        case .alreadyRecording: L10n.tr("A recording is already running.")
        case .notRecording: L10n.tr("No recording is running.")
        }
    }
}

@MainActor
public final class AudioRecorder {
    public var onLevel: (@MainActor @Sendable (VoiceLevels) -> Void)?
    public var onError: (@MainActor (any Error) -> Void)?
    /// Called on each buffer once the file holds `DictationLimits.maximumFrames`, until the recording stops.
    public var onFrameLimit: (@MainActor () -> Void)?
    /// How long the running recording may last at its file's sample rate.
    public var maximumDuration: TimeInterval? { writer.map { DictationLimits.maximumDuration(sampleRate: $0.sampleRate) } }
    /// RMS amplitude gate, not a semantic speech detector. Lower this for quiet microphones.
    public var silenceThreshold: Float = 0.002
    /// Nil uses Automatic.
    public var microphone: AudioInputDevice? {
        didSet { if recordingID != nil { inputObserver?.scheduleCheck() } }
    }
    private var changingInput = false
    private var input: (any DictationMicrophoneInput)?
    private var inputObserver: AudioInputObserver?
    private var device: AudioInputDevice?
    private var recoveryAttempts = 0
    private var recoveryError: (any Error)?
    private var writer: RecordingWriter?
    private var tap: LiveSampleTap?
    private var progress: AudioCaptureProgress?
    private var recordingURL: URL?
    private var starting = false
    private var finishing = false
    private var resuming = false
    public private(set) var isPaused = false
    public var capturedDuration: TimeInterval { writer?.capturedDuration ?? 0 }
    private var recordingID: UUID?
    private var meter = VoiceLevelMeter()
    private var mainThreadLag: TimeInterval = 0

    private let microphoneAuthorization: MicrophoneAuthorization
    private let makeInput: (AudioInputDevice?) throws -> any DictationMicrophoneInput

    public convenience init(microphoneAuthorization: MicrophoneAuthorization = .system) {
        self.init(microphoneAuthorization: microphoneAuthorization, makeInput: MicrophoneInput.init(choice:))
    }

    init(microphoneAuthorization: MicrophoneAuthorization,
         makeInput: @escaping (AudioInputDevice?) throws -> any DictationMicrophoneInput) {
        self.microphoneAuthorization = microphoneAuthorization
        self.makeInput = makeInput
    }

    /// `onSamples` receives 16 kHz mono copies of each buffer on the capture worker; the recorded file is unchanged.
    public func start(onSamples: (@Sendable ([Float]) -> Void)? = nil) async throws {
        guard writer == nil, !starting, !changingInput else { throw AudioRecordingError.alreadyRecording }
        starting = true
        defer { starting = false }
        let id = UUID()
        recordingID = id
        let allowed = await microphoneAuthorization.authorize()
        try Task.checkCancellation()
        guard recordingID == id else { throw CancellationError() }
        guard allowed else { throw AudioRecordingError.permissionDenied }
        recordingURL = FileManager.default.temporaryDirectory.appending(path: "\(ScribWaveIdentity.temporaryPrefix)\(UUID().uuidString).caf")
        meter = VoiceLevelMeter()
        tap = onSamples.map(LiveSampleTap.init)
        let progress = AudioCaptureProgress()
        self.progress = progress
        inputObserver = AudioInputObserver { [weak self] in
            Task { @MainActor [weak self] in await self?.followMicrophone(session: id) }
        }
        do {
            try await runMicrophone(session: id)
            try await progress.wait()
            guard recordingID == id else { throw CancellationError() }
        } catch {
            if recordingID == id { cancel() }
            throw error
        }
    }

    /// Detach only this recording from the shared input. The writer and preview remain alive.
    @discardableResult
    public func pause() -> Bool {
        guard recordingID != nil, let writer, !writer.reachedFrameLimit, !starting, !changingInput, !finishing, !isPaused else { return false }
        isPaused = true
        haltMicrophone()
        progress?.begin()
        onLevel?(VoiceLevels())
        return true
    }

    public func resume() async throws {
        guard let id = recordingID, let progress, isPaused, !resuming, !changingInput, !finishing else {
            throw AudioRecordingError.notRecording
        }
        resuming = true
        defer { resuming = false }
        let priorError = recoveryError
        do {
            try await runMicrophone(session: id)
            try await progress.wait()
            guard recordingID == id else { throw CancellationError() }
            isPaused = false
        } catch {
            if recordingID == id {
                haltMicrophone()
                progress.begin()
                recoveryError = priorError
            }
            throw error
        }
    }

    /// Takes a bounded snapshot of the audio through the last frame written before Pause.
    public func pausedAudio(after start: Int64) async throws -> (url: URL?, endFrame: Int64) {
        guard isPaused, let recordingURL, let writer else { throw AudioRecordingError.notRecording }
        let end = writer.capturedFrames
        let url = try await Self.copyAudio(recordingURL, from: start, through: end)
        return (url, end)
    }

    /// The edited prefix owns all frames before `start`; only the unedited suffix is recognized again.
    @concurrent nonisolated
    public static func copyAudio(_ source: URL, from start: Int64, through limit: Int64? = nil) async throws -> URL? {
        let input = try AVAudioFile(forReading: source)
        let end = limit ?? input.length
        guard start >= 0, end >= start, end <= input.length else { throw SpeechError.audioUnavailable }
        guard start < end else { return nil }
        let format = input.processingFormat
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_384) else { throw SpeechError.audioUnavailable }
        let destination = FileManager.default.temporaryDirectory
            .appending(path: "\(ScribWaveIdentity.temporaryPrefix)\(UUID().uuidString).caf")
        do {
            let output = try AVAudioFile(forWriting: destination, settings: format.settings,
                                         commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            input.framePosition = start
            while input.framePosition < end {
                try Task.checkCancellation()
                let position = input.framePosition
                let count = AVAudioFrameCount(min(end - position, Int64(buffer.frameCapacity)))
                try input.read(into: buffer, frameCount: count)
                let frames = buffer.frameLength
                // Core Audio can return a short block before EOF after an unaligned seek.
                guard frames > 0, frames <= count, input.framePosition == position + Int64(frames) else {
                    throw SpeechError.audioUnavailable
                }
                try output.write(from: buffer)
            }
            return destination
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    /// Enables dropout reporting once the dictation UI is ready to handle an interrupted recording.
    public func watchForDictationInputLoss() {
        writer?.watchForBluetoothDropouts()
    }

    /// Hands ownership of any interruption to finish before the caller changes its recording phase.
    public func prepareToFinish() {
        finishing = true
        inputObserver?.cancel()
    }

    /// Completes the in-flight audio buffer before finalizing a normal dictation.
    public func finish() async throws -> RecordedAudio {
        guard let id = recordingID, let progress, writer != nil else { throw AudioRecordingError.notRecording }
        prepareToFinish()
        if isPaused { return try stopKeepingAudio() }
        do {
            try await progress.wait(through: ProcessInfo.processInfo.systemUptime)
            guard recordingID == id else { throw CancellationError() }
        } catch {
            guard recordingID == id, !(error is CancellationError) else {
                if recordingID == id { cancel() }
                throw error
            }
            recoveryError = error
        }
        Logger(subsystem: ScribWaveIdentity.bundleIdentifier, category: "MicrophoneCapture").notice("Main thread lag: max=\(self.mainThreadLag)s")
        return try stopKeepingAudio()
    }

    /// Stops immediately, used when cancelling without waiting for more microphone data.
    public func stop() throws -> RecordedAudio {
        do {
            return try stopKeepingAudio()
        } catch let interruption as RecordingInterruption {
            interruption.discardAudio()
            throw interruption.cause
        }
    }

    /// Stops for quitting, returning whatever reached the file even when capture had failed.
    public func stopSalvaging() -> RecordedAudio? {
        do {
            return try stopKeepingAudio()
        } catch let interruption as RecordingInterruption {
            return interruption.audio
        } catch {
            return nil
        }
    }

    /// Deletes dictation audio left by a crash, recordings and the clips encoded for upload alike; a day's grace spares
    /// a recording another running copy is still writing.
    public static func removeLeftovers(in folder: URL = FileManager.default.temporaryDirectory, now: Date = Date()) {
        let prefix = ScribWaveIdentity.temporaryPrefix
        let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for url in items where url.pathExtension == "caf" || url.pathExtension == "m4a" {
            let name = url.deletingPathExtension().lastPathComponent
            guard name.hasPrefix(prefix), UUID(uuidString: String(name.dropFirst(prefix.count))) != nil else { continue }
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? now
            if now.timeIntervalSince(modified) > 24 * 3600 { try? FileManager.default.removeItem(at: url) }
        }
    }

    private func stopKeepingAudio() throws -> RecordedAudio {
        guard let writer, let url = recordingURL else { throw AudioRecordingError.notRecording }
        haltMicrophone()
        let result = writer.finish()
        let error = result.error ?? recoveryError
        reset()
        guard result.duration > 0 else {
            try? FileManager.default.removeItem(at: url)
            throw error ?? SpeechError.emptyAudio
        }
        let audio = RecordedAudio(url: url, duration: result.duration, hasSpeech: result.hasSpeech)
        if let error { throw RecordingInterruption(audio: audio, cause: error) }
        return audio
    }

    public func cancel() {
        haltMicrophone()
        _ = writer?.finish()
        if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
        reset()
    }

    /// Both recording features use the same input-only Core Audio capture path.
    private func runMicrophone(session id: UUID) async throws {
        guard let url = recordingURL, let progress else { throw AudioRecordingError.notRecording }
        changingInput = true
        defer { changingInput = false }
        let input = try makeInput(microphone)
        let format = input.format
        let writer = try self.writer ?? RecordingWriter(url: url, format: format, threshold: silenceThreshold)
        let sampleRate = format.sampleRate
        let capture = progress.begin()
        let tap = tap
        inputObserver?.observeDevice(input.deviceID)
        writer.beginInput(isBluetooth: AudioInputs.isBluetooth(input.deviceID))
        try await input.start { @Sendable [weak self] buffer, time in
            let end = AudioCaptureProgress.endTime(time, frames: buffer.frameLength, sampleRate: sampleRate)
            let (loudness, signal) = writer.writeMonitored(buffer)
            let atLimit = writer.reachedFrameLimit
            tap?.receive(buffer)
            progress.receive(through: end, generation: capture)
            let duration = Double(buffer.frameLength) / sampleRate
            let step = duration / Double(max(1, loudness.count))
            Task { @MainActor [weak self] in
                guard let self, self.recordingID == id, progress.generation == capture else { return }
                self.logMainThreadLag(behind: end)
                if signal == .interrupted, !self.finishing {
                    self.reportCaptureFailure()
                    return
                }
                if signal == .restart, !self.finishing {
                    Logger(subsystem: ScribWaveIdentity.bundleIdentifier, category: "MicrophoneCapture").notice("Restarting input after 2s of digital silence")
                    Task { @MainActor [weak self] in
                        guard progress.generation == capture else { return }
                        await self?.followMicrophone(session: id, restarting: true)
                    }
                }
                let values = loudness.map { self.meter.update(rms: $0, over: step) }
                self.onLevel?(VoiceLevels(values: values, start: .now.addingTimeInterval(-step * Double(max(0, values.count - 1))), step: step))
                if atLimit { self.onFrameLimit?() }
            }
        }
        guard recordingID == id, !Task.isCancelled else {
            input.stop()
            throw CancellationError()
        }
        self.input = input
        self.writer = writer
        self.device = input.device
        recoveryAttempts = 0
        recoveryError = nil
        inputObserver?.scheduleCheck()
    }

    private func logMainThreadLag(behind end: TimeInterval) {
        let lag = ProcessInfo.processInfo.systemUptime - end
        if lag > 0.25, mainThreadLag <= 0.25 {
            Logger(subsystem: ScribWaveIdentity.bundleIdentifier, category: "MicrophoneCapture").notice("Main thread behind capture: lag=\(lag)s")
        }
        mainThreadLag = max(mainThreadLag, lag)
    }

    /// Audio Queue converts native rate changes itself.
    private func followMicrophone(session id: UUID, restarting: Bool = false) async {
        guard recordingID == id, !changingInput, !finishing, !isPaused, !resuming else { return }
        guard restarting || input?.isRunning != true || AudioInputs.resolve(microphone)?.id != device?.id else { return }
        haltMicrophone()
        if writer?.inputInterrupted == true {
            reportCaptureFailure()
            return
        }
        do {
            try await runMicrophone(session: id)
        } catch {
            guard recordingID == id else { return }
            recoveryError = error
            recoveryAttempts += 1
            guard !finishing else { return }
            if recoveryAttempts < 3 {
                inputObserver?.scheduleCheck()
            } else {
                reportCaptureFailure()
            }
        }
    }

    private func reportCaptureFailure() {
        do {
            let audio = try stopKeepingAudio()
            try? FileManager.default.removeItem(at: audio.url)
        } catch {
            if let onError { onError(error) }
            else { (error as? RecordingInterruption)?.discardAudio() }
        }
    }

    private func haltMicrophone() {
        inputObserver?.observeDevice(nil)
        input?.stop()
        if let error = input?.error { recoveryError = error }
        input = nil
    }

    private func reset() {
        inputObserver?.cancel()
        inputObserver = nil
        device = nil
        progress?.cancel()
        progress = nil
        recoveryAttempts = 0
        recoveryError = nil
        finishing = false
        isPaused = false
        mainThreadLag = 0
        writer = nil
        tap = nil
        recordingURL = nil
        recordingID = nil
        onLevel?(VoiceLevels())
    }
}

/// A single startup retry, then Bluetooth dropout detection based on consecutive exact-zero samples.
struct InputSignalMonitor {
    enum Action: Equatable { case restart, interrupted }

    var watchesBluetoothDropouts = false
    private var bluetooth = false
    private var heardSignal = false
    private var restarted = false
    private var silentFrames = 0
    private(set) var action: Action?

    mutating func beginInput(isBluetooth: Bool) {
        bluetooth = isBluetooth
        heardSignal = false
        silentFrames = 0
        action = nil
    }

    mutating func observe(_ slices: [(frames: Int, rms: Float)], limit: Int) -> Action? {
        guard action == nil else { return nil }
        let watchesDropouts = bluetooth && watchesBluetoothDropouts
        for slice in slices {
            guard slice.rms == 0 else {
                heardSignal = true
                silentFrames = 0
                continue
            }
            guard watchesDropouts || (!heardSignal && !restarted) else { continue }
            silentFrames += slice.frames
            guard silentFrames >= limit else { continue }
            if !heardSignal, !restarted {
                restarted = true
                action = .restart
            } else {
                action = .interrupted
            }
            return action
        }
        return nil
    }
}

/// Waveform levels for consecutive slices of one audio buffer, timestamped across the time it covers.
public struct VoiceLevels: Sendable, Equatable {
    public var values: [Float]
    public var start: Date
    public var step: TimeInterval

    public init(values: [Float] = [], start: Date = .distantPast, step: TimeInterval = 0) {
        self.values = values
        self.start = start
        self.step = step
    }

    public func value(at date: Date) -> Float {
        guard !values.isEmpty else { return 0 }
        let last = Double(values.count - 1)
        let elapsed = step > 0 ? date.timeIntervalSince(start) / step : last
        return values[Int(min(last, max(0, elapsed)))]
    }
}

/// Maps RMS over a stretch of audio to a 0...1 waveform level relative to the room's noise floor and the speaker's recent peak.
public struct VoiceLevelMeter: Sendable {
    public private(set) var level: Float = 0
    private var floor: Float?
    private var peak: Float = -60

    public init() {}

    /// Rates are tuned per 0.1 s and scaled by `duration`, so the meter moves at the same speed for any slice length.
    public mutating func update(rms: Float, over duration: TimeInterval) -> Float {
        let ticks = Float(max(0, duration) / Self.tick)
        var target: Float = 0
        if rms == 0 { floor = -60 }
        if rms.isFinite, rms > 0 {
            let decibels = max(-60, 20 * log10(rms))
            let floor = min((self.floor ?? decibels) + Self.floorRise * ticks, decibels)
            peak = max(decibels, peak - Self.peakFall * ticks, floor + Self.minimumRange)
            let span = peak - floor - Self.gate
            target = pow(min(1, max(0, (decibels - floor - Self.gate) / span)), Self.curve)
            self.floor = floor
        }
        let rate = target > level ? Self.attack : Self.release
        level += (target - level) * (1 - pow(1 - rate, ticks))
        return level
    }

    /// Fixed 20 ms windows keep the amplitude gate independent of device/tap buffer size.
    static func slices(of buffer: AVAudioPCMBuffer) -> [(frames: Int, rms: Float)] {
        let length = Int(buffer.frameLength)
        let step = max(1, Int(buffer.format.sampleRate * 0.02))
        return stride(from: 0, to: length, by: step).map { start in
            let range = start..<min(start + step, length)
            return (range.count, rms(of: buffer, in: range))
        }
    }

    private static func rms(of buffer: AVAudioPCMBuffer, in frames: Range<Int>) -> Float {
        guard let channels = buffer.floatChannelData else { return 0 }
        let count = Int(buffer.format.channelCount)
        let interleaved = buffer.format.isInterleaved
        let spacing = interleaved ? count : 1
        return (0..<count).reduce(0) { loudest, channel in
            let first = interleaved ? channels[0].advanced(by: channel) : channels[channel]
            var value: Float = 0
            vDSP_rmsqv(first.advanced(by: frames.lowerBound * spacing), vDSP_Stride(spacing), &value, vDSP_Length(frames.count))
            return max(loudest, value)
        }
    }

    private static let tick: TimeInterval = 0.1
    private static let floorRise: Float = 0.1
    private static let peakFall: Float = 0.12
    private static let minimumRange: Float = 15
    private static let gate: Float = 3
    private static let curve: Float = 0.7
    private static let attack: Float = 0.8
    private static let release: Float = 0.6
}

/// Unchecked because a lock guards writes and finalization against stop and cancel, and no buffer escapes the capture worker.
final class RecordingWriter: @unchecked Sendable {
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var frames: AVAudioFramePosition = 0
    private var activeFrames: AVAudioFramePosition = 0
    private var maximumRMS: Float = 0
    private var error: (any Error)?
    private var inputSignal = InputSignalMonitor()
    private let formatter = FormatConverter()
    let sampleRate: Double
    private let threshold: Float
    private let frameLimit: AVAudioFramePosition

    init(url: URL, format: AVAudioFormat, threshold: Float, frameLimit: AVAudioFramePosition = DictationLimits.maximumFrames) throws {
        file = try AVAudioFile(forWriting: url, settings: format.settings, commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        sampleRate = format.sampleRate
        self.threshold = threshold.isFinite ? max(0, threshold) : 0.002
        self.frameLimit = frameLimit
    }

    var reachedFrameLimit: Bool { lock.withLock { frames >= frameLimit } }
    var capturedFrames: Int64 { lock.withLock { frames } }
    var capturedDuration: TimeInterval { Double(capturedFrames) / sampleRate }
    var inputInterrupted: Bool { lock.withLock { inputSignal.action == .interrupted } }

    func beginInput(isBluetooth: Bool) {
        lock.withLock { inputSignal.beginInput(isBluetooth: isBluetooth) }
    }

    func watchForBluetoothDropouts() {
        lock.withLock { inputSignal.watchesBluetoothDropouts = true }
    }

    func write(_ input: AVAudioPCMBuffer) -> [Float] { write(input, monitorsSignal: false).0 }

    func writeMonitored(_ input: AVAudioPCMBuffer) -> ([Float], InputSignalMonitor.Action?) {
        write(input, monitorsSignal: true)
    }

    private func write(_ input: AVAudioPCMBuffer, monitorsSignal: Bool) -> ([Float], InputSignalMonitor.Action?) {
        lock.lock()
        defer { lock.unlock() }
        guard let file, error == nil, frames < frameLimit, input.frameLength > 0 else { return ([], nil) }
        let buffer: AVAudioPCMBuffer
        do {
            buffer = try formatter.convert(input, to: file.processingFormat)
            guard buffer.frameLength > 0 else { return ([], nil) }
            try file.write(from: buffer)
        } catch {
            self.error = error
            return ([], nil)
        }
        let length = Int(buffer.frameLength)
        frames += AVAudioFramePosition(length)
        let slices = VoiceLevelMeter.slices(of: buffer)
        maximumRMS = max(maximumRMS, slices.map(\.rms).max() ?? 0)
        for slice in slices where slice.rms >= threshold { activeFrames += AVAudioFramePosition(slice.frames) }
        // Finalization takes this same lock, so it sees the failure even if the UI callback is still queued.
        let signal = monitorsSignal ? inputSignal.observe(slices, limit: Int((2 * sampleRate).rounded(.up))) : nil
        if signal == .interrupted { error = AudioRecordingError.inputStalled }
        return (slices.map(\.rms), signal)
    }

    func finish() -> (duration: TimeInterval, hasSpeech: Bool, error: (any Error)?) {
        lock.lock()
        defer { lock.unlock() }
        file = nil
        Logger(subsystem: ScribWaveIdentity.bundleIdentifier, category: "MicrophoneCapture").notice("Finished input: duration=\(Double(self.frames) / self.sampleRate)s active=\(Double(self.activeFrames) / self.sampleRate)s maxRMS=\(self.maximumRMS) threshold=\(self.threshold)")
        // ponytail: an amplitude gate rejects silence; use a learned VAD if noise rejection is needed.
        return (Double(frames) / sampleRate, Double(activeFrames) / sampleRate >= 0.12, error)
    }
}
