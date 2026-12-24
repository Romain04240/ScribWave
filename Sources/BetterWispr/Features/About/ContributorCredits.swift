// ScribWave credits human contributors whose public work can be traced.
import Foundation

struct ContributorCredit: Identifiable {
    struct Contribution: Identifiable {
        let summary: String
        let reference: String
        let source: URL
        let inherited: Bool
        var id: URL { source }
    }

    let name: String
    let contributions: [Contribution]
    var id: String { name }

    init(_ name: String, _ contributions: Contribution...) {
        self.name = name
        self.contributions = contributions
    }
}

enum ContributorCredits {
    // Inherited means present in the pinned BetterWispr base (9e7ce8ef).
    static let all: [ContributorCredit] = [
        .init("5knnbdwm", pullRequest(65, "Optional Claude Code sign-in for notes")),
        .init("advaitpaliwal", pullRequest(77, "Recovery of dictations after a failed transcription or quit")),
        .init("anmoltiwari0712", pullRequest(142, "Music mode for coding sessions")),
        .init("av", pullRequest(141, "Cohere Transcribe 2 and Transcribe 2 Nano support")),
        .init("chanakya-net", pullRequest(138, "Seven settings tabs and a refreshed main window", inherited: false)),
        .init("Crashermage", pullRequest(133, "Optional final period removal for dictation in any language")),
        .init("CSundermanDVC", pullRequest(92, "Microphone mute while taking meeting notes")),
        .init("d-aleksandrov", pullRequest(132, "Two-modifier dictation shortcuts")),
        .init("dirac-run", pullRequest(6, "A setting to show or hide the Dock icon")),
        .init("Dishant1804", pullRequest(85, "Automatic deletion of dictation history after a chosen period")),
        .init("dmmeteo", pullRequest(54, "Dictation with a Codex subscription")),
        .init("edsonboldrini", pullRequest(95, "Conversion of spoken numbers to digits across languages")),
        .init("halpha9", pullRequest(94, "Transcription and editing while dictation is still recording")),
        .init("joenewbry", pullRequest(135, "Stopping live audio conversion at the sample limit", inherited: false)),
        .init("jsc2304", pullRequest(117, "Teams call detection on Core Audio I/O changes")),
        .init("Kartik Labhshetwar", commit("ac6e71e", "Created the original BetterWispr application")),
        .init("LuisPaGarcia", pullRequest(67, "Showing Apple Speech only when it is available")),
        .init("Mike Lyons", commit("6b51601", "Co-authored per-app send keys after automatic paste")),
        .init("nprbst", pullRequest(60, "Optional Return key after pasting into a Claude prompt")),
        .init("Practical-Overthinker", pullRequest(74, "Muting other apps during dictation")),
        .init("reejosamuel", pullRequest(114, "Action to clear saved dictation history"),
              pullRequest(115, "Multiple dictation triggers and Fn interception", inherited: false)),
        .init("Romain04240", pullRequest(89, "French localization and translation tools"),
              pullRequest(113, "On-demand dictation translation and reversible microphone-key shortcut")),
        .init("seymurglv", pullRequest(37, "Using Fn alone as the dictation shortcut")),
        .init("syabro", pullRequest(70, "Keeping the capsule dark over light backgrounds on macOS 26")),
        .init("vlokesh08", pullRequest(33, "Optional global shortcut to cancel dictation")),
        .init("yibudak", pullRequest(7, "Turkish in the spoken-language picker")),
    ]

    private static let historicalRepository = URL(string: "https://github.com/opennookorg/betterwispr")!

    private static func commit(_ revision: String, _ summary: String) -> ContributorCredit.Contribution {
        .init(summary: summary, reference: revision, source: historicalRepository.appending(path: "commit/\(revision)"),
              inherited: true)
    }

    private static func pullRequest(_ number: Int, _ summary: String, inherited: Bool = true) -> ContributorCredit.Contribution {
        .init(summary: summary, reference: "#\(number)", source: historicalRepository.appending(path: "pull/\(number)"),
              inherited: inherited)
    }
}
