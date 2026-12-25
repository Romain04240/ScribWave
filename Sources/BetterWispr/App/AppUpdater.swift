// ScribWave requires an independent signed feed before starting Sparkle.
import Foundation
import Observation
import Sparkle
import BetterWisprCore

@MainActor @Observable
final class AppUpdater: NSObject {
    private(set) var canCheckForUpdates = false
    private(set) var pendingVersion: String?
    var isConfigured: Bool { controller != nil }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var observation: NSKeyValueObservation?

    override init() {
        super.init()
        let frameworkVersion = Bundle(for: SPUUpdater.self).object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        guard Self.hasReleaseConfiguration(Bundle.main.infoDictionary ?? [:], sparkleVersion: frameworkVersion) else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        self.controller = controller
        controller.startUpdater()
        observation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
            MainActor.assumeIsolated { self?.canCheckForUpdates = updater.canCheckForUpdates }
        }
    }

    static func hasReleaseConfiguration(_ info: [String: Any], sparkleVersion: String?) -> Bool {
        guard let sparkleVersion,
              sparkleVersion.range(of: #"\A[0-9]+\.[0-9]+\.[0-9]+\z"#, options: .regularExpression) != nil,
              sparkleVersion.compare("2.11.1", options: .numeric) != .orderedAscending,
              info["CFBundleIdentifier"] as? String == ScribWaveIdentity.bundleIdentifier,
              info["ScribWaveUpdatesEnabled"] as? Bool == true,
              info["SUFeedURL"] as? String == ScribWaveIdentity.appcastURL.absoluteString,
              info["SUVerifyUpdateBeforeExtraction"] as? Bool == true,
              info["SURequireSignedFeed"] as? Bool == true,
              info["SURequireFeedBundleIdentifier"] as? Bool == true,
              info["SUSignedFeedFailureExpirationInterval"] as? Int == 0,
              info["SUAllowsPackageUpdates"] as? Bool == false,
              info["SUAllowsAutomaticUpdates"] as? Bool == false,
              info["SUAutomaticallyUpdate"] as? Bool == false,
              info["SUPublicDSAKeyFile"] == nil,
              let key = info["SUPublicEDKey"] as? String,
              Data(base64Encoded: key)?.count == 32 else { return false }
        return true
    }

    func checkForUpdates() { controller?.checkForUpdates(nil) }
}

extension AppUpdater: SPUUpdaterDelegate {
    func feedURLString(for updater: SPUUpdater) -> String? {
        ScribWaveIdentity.appcastURL.absoluteString
    }
}

extension AppUpdater: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        // The standard driver reaches this callback only after finding a valid update.
        guard isConfigured, !handleShowingUpdate else { return }
        pendingVersion = update.displayVersionString
        ToastWindow.shared.show(Toast(title: L10n.tr("Update available"), message: L10n.tr("ScribWave %@ is available.", String(update.displayVersionString)),
                                      systemImage: "arrow.down.circle", action: Toast.Action(title: L10n.tr("Review update"), perform: checkForUpdates)))
    }

    func standardUserDriverWillFinishUpdateSession() {
        pendingVersion = nil
    }
}
