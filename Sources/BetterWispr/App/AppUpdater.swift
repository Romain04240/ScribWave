// ScribWave requires an independent signed feed before starting Sparkle.
import Foundation
import Observation
import os
import Sparkle
import BetterWisprCore

@MainActor @Observable
final class AppUpdater: NSObject {
    private(set) var canCheckForUpdates = false
    private(set) var pendingVersion: String?
    var isConfigured: Bool { controller != nil }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var observation: NSKeyValueObservation?
    @ObservationIgnored private var relaunch: (() -> Void)?

    override init() {
        super.init()
        guard Self.hasReleaseConfiguration(Bundle.main.infoDictionary ?? [:]) else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        self.controller = controller
        controller.startUpdater()
        observation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
            MainActor.assumeIsolated { self?.canCheckForUpdates = updater.canCheckForUpdates }
        }
    }

    static func hasReleaseConfiguration(_ info: [String: Any]) -> Bool {
        guard info["CFBundleIdentifier"] as? String == ScribWaveIdentity.bundleIdentifier,
              info["ScribWaveUpdatesEnabled"] as? Bool == true,
              info["SUFeedURL"] as? String == ScribWaveIdentity.appcastURL.absoluteString,
              info["SUVerifyUpdateBeforeExtraction"] as? Bool == true,
              info["SURequireSignedFeed"] as? Bool == true,
              info["SUSignedFeedFailureExpirationInterval"] as? Int == 0,
              info["SUAllowsPackageUpdates"] as? Bool == false,
              info["SUPublicDSAKeyFile"] == nil,
              let key = info["SUPublicEDKey"] as? String,
              Data(base64Encoded: key)?.count == 32 else { return false }
        return true
    }

    func checkForUpdates() { controller?.checkForUpdates(nil) }

    func installUpdate() {
        guard let relaunch else { return checkForUpdates() }
        relaunch()
    }
}

extension AppUpdater: SPUUpdaterDelegate {
    func feedURLString(for updater: SPUUpdater) -> String? {
        ScribWaveIdentity.appcastURL.absoluteString
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        Logger(subsystem: ScribWaveIdentity.bundleIdentifier, category: "Updates").notice("Update ready to install on quit: version=\(item.versionString, privacy: .public)")
        relaunch = immediateInstallHandler
        pendingVersion = item.displayVersionString
        ToastWindow.shared.show(Toast(title: L10n.tr("Update ready"), message: L10n.tr("Restart ScribWave to finish updating to %@.", String(item.displayVersionString)),
                                      systemImage: "arrow.down.circle", action: Toast.Action(title: L10n.tr("Restart"), perform: installUpdate)))
        return true
    }
}

extension AppUpdater: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        guard !handleShowingUpdate else { return }
        pendingVersion = update.displayVersionString
        ToastWindow.shared.show(Toast(title: L10n.tr("Update available"), message: L10n.tr("ScribWave %@ is ready to install.", String(update.displayVersionString)),
                                      systemImage: "arrow.down.circle", action: Toast.Action(title: L10n.tr("Update"), perform: installUpdate)))
    }

    func standardUserDriverWillFinishUpdateSession() {
        guard relaunch == nil else { return }
        pendingVersion = nil
    }
}
