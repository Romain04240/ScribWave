// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@MainActor
struct UpdateConfigurationTests {
    private let setup: [String: Any] = [
        "CFBundleIdentifier": ScribWaveIdentity.bundleIdentifier,
        "ScribWaveUpdatesEnabled": true,
        "SUFeedURL": ScribWaveIdentity.appcastURL.absoluteString,
        "SUVerifyUpdateBeforeExtraction": true,
        "SURequireSignedFeed": true,
        "SURequireFeedBundleIdentifier": true,
        "SUSignedFeedFailureExpirationInterval": 0,
        "SUAllowsPackageUpdates": false,
        "SUAllowsAutomaticUpdates": false,
        "SUAutomaticallyUpdate": false,
        "SUPublicEDKey": Data(repeating: 0, count: 32).base64EncodedString(),
    ]

    @Test func productionGateRequiresASupportedStableFramework() {
        #expect(AppUpdater.hasReleaseConfiguration(setup, sparkleVersion: "2.11.1"))
        #expect(AppUpdater.hasReleaseConfiguration(setup, sparkleVersion: "2.12.0"))
        #expect(!AppUpdater.hasReleaseConfiguration(setup, sparkleVersion: "2.10.0"))
        #expect(!AppUpdater.hasReleaseConfiguration(setup, sparkleVersion: "2.11.0"))
        #expect(!AppUpdater.hasReleaseConfiguration(setup, sparkleVersion: "2.12.0-beta.1"))
        #expect(!AppUpdater.hasReleaseConfiguration(setup, sparkleVersion: nil))
        #expect(!ScribWaveIdentity.appcastURL.absoluteString.contains("/releases/latest"))
    }

    @Test func productionGateRejectsAnUnboundFeedOrAutomaticInstallation() {
        let rejected: [(String, Any)] = [
            ("CFBundleIdentifier", "invalid.fixture.app"),
            ("SUFeedURL", "https://example.invalid/appcast.xml"),
            ("SUVerifyUpdateBeforeExtraction", false),
            ("SURequireSignedFeed", false),
            ("SURequireFeedBundleIdentifier", false),
            ("SUSignedFeedFailureExpirationInterval", 86_400),
            ("SUAllowsPackageUpdates", true),
            ("SUAllowsAutomaticUpdates", true),
            ("SUAutomaticallyUpdate", true),
            ("SUPublicEDKey", "invalid-key"),
        ]
        for (key, unsafeValue) in rejected {
            var config = setup
            config[key] = unsafeValue
            #expect(!AppUpdater.hasReleaseConfiguration(config, sparkleVersion: "2.11.1"), Comment(rawValue: key))
        }
    }
}
