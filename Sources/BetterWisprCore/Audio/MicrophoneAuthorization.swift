// SPDX-License-Identifier: GPL-3.0-only
@preconcurrency import AVFoundation

/// Shares the system request between settings, dictation and meeting capture.
@MainActor
public final class MicrophoneAuthorization {
    public enum Status: Equatable, Sendable {
        case undetermined, granted, denied, restricted
    }

    public static let system = MicrophoneAuthorization(readStatus: {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .notDetermined: .undetermined
        case .authorized: .granted
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .restricted
        }
    }, prompt: { await AVCaptureDevice.requestAccess(for: .audio) })

    private let readStatus: @MainActor () -> Status
    private let prompt: @MainActor () async -> Bool
    private var pending: Task<Bool, Never>?

    public init(readStatus: @escaping @MainActor () -> Status,
                prompt: @escaping @MainActor () async -> Bool) {
        self.readStatus = readStatus
        self.prompt = prompt
    }

    public var status: Status { readStatus() }

    public func authorize() async -> Bool {
        if let pending { return await pending.value }
        switch status {
        case .granted: return true
        case .denied, .restricted: return false
        case .undetermined:
            let task = Task { await prompt() }
            pending = task
            defer { pending = nil }
            return await task.value
        }
    }
}
