// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import Testing
@testable import BetterWisprCore

@MainActor
@Test(arguments: [false, true], [false, true])
func dictationMarksOnlyTemporaryLocalPastes(keepsCopy: Bool, isScreenSharing: Bool) throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let integration = FocusedAppIntegration(keepsCopy: keepsCopy)
    let temporary = !keepsCopy && !isScreenSharing
    #expect(try integration.stageClipboard("ScribWave test", on: pasteboard, isScreenSharing: isScreenSharing) == temporary)
    #expect(pasteboard.string(forType: .string) == "ScribWave test")
    #expect(pasteboard.types?.contains(ClipboardIntegration.transientType) == temporary)
}

@MainActor
@Test func dictationManualPasteClearsTemporaryMarkerOnlyForItsOwnCopy() throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let integration = FocusedAppIntegration(keepsCopy: false)
    _ = try integration.stageClipboard("ScribWave test", on: pasteboard, isScreenSharing: false)
    let stagedChange = pasteboard.changeCount
    try FocusedAppIntegration.retainClipboard("ScribWave test", on: pasteboard, ifUnchanged: stagedChange)
    #expect(pasteboard.string(forType: .string) == "ScribWave test")
    #expect(pasteboard.types?.contains(ClipboardIntegration.transientType) == false)

    try ClipboardIntegration.write("New test copy", to: pasteboard)
    let newerChange = pasteboard.changeCount
    try FocusedAppIntegration.retainClipboard("ScribWave test", on: pasteboard, ifUnchanged: stagedChange)
    #expect(pasteboard.changeCount == newerChange)
    #expect(pasteboard.string(forType: .string) == "New test copy")
}
