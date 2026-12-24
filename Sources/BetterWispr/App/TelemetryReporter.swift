// Modified for ScribWave. See NOTICE.
import BetterWisprCore
import Foundation

/// Inert bridge retained for callers of the historical telemetry API.
@MainActor
final class TelemetryReporter {
    /// The switch as the user set it, before configuration is considered.
    private var switchedOn: Bool

    init(enabled: Bool) {
        switchedOn = enabled
    }

    /// The user's own choice, which a test can read without a configured key.
    var isSwitchedOn: Bool { switchedOn }
    var isActive: Bool { false }

    // Keep event callers intact while ScribWave ships without a telemetry service.
    func record(_ event: @autoclosure () -> TelemetryEvent) {}
    func setEnabled(_ value: Bool) { switchedOn = value }
    func flushAtQuit() -> Task<Void, Never>? { nil }
}
