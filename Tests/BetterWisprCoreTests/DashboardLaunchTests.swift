// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import CoreServices
import Testing
@testable import BetterWispr

@MainActor
struct DashboardLaunchTests {
    @Test func onlyExplicitOpenApplicationEventsRequestDashboardAtLaunch() {
        let launch = event()
        #expect(AppDelegate.isInteractiveOpen(launch))
        #expect(!AppDelegate.isInteractiveOpen(nil))

        let login = event()
        login.setParam(NSAppleEventDescriptor(boolean: true), forKeyword: AEKeyword(keyAELaunchedAsLogInItem))
        #expect(!AppDelegate.isInteractiveOpen(login))

        let service = event()
        service.setParam(NSAppleEventDescriptor(enumCode: AEKeyword(keyAELaunchedAsServiceItem)),
                         forKeyword: AEKeyword(keyAEPropData))
        #expect(!AppDelegate.isInteractiveOpen(service))
    }

    private func event() -> NSAppleEventDescriptor {
        NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEOpenApplication),
                               targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID),
                               transactionID: AETransactionID(kAnyTransactionID))
    }
}
