// ScribWave adds an independent application and data namespace.
import Foundation

public enum ScribWaveIdentity {
    public static let name = "ScribWave"
    public static let bundleIdentifier = "fr.blancconseil.scribwave"
    public static let repository = URL(string: "https://github.com/Romain04240/ScribWave")!
    // GitHub's latest-release endpoint skips prereleases.
    public static let appcastURL = URL(string: "https://raw.githubusercontent.com/Romain04240/ScribWave/main/updates/beta/appcast.xml")!
    public static let temporaryPrefix = "scribwave-"
    public static let carbonShortcutSignature: UInt32 = 0x53435257 // SCRW

    public static var applicationSupport: URL {
        URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
    }
}
