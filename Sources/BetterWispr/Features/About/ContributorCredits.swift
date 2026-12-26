// ScribWave credits human contributors whose public work can be traced.
import Foundation

struct ContributorCredit: Identifiable {
    struct Contribution: Identifiable {
        let summary: String
        let reference: String
        let source: URL
        let inherited: Bool
        let date: Date?
        var id: URL { source }
    }

    let name: String
    let contributions: [Contribution]
    var lastContribution: Date? { contributions.compactMap(\.date).max() }
    var publicIdentity: ContributorIdentity? { ContributorCredits.identities[name] }
    var id: String { name }

    init(_ name: String, _ contributions: Contribution...) {
        self.name = name
        self.contributions = contributions.sorted {
            switch ($0.date, $1.date) {
            case let (a?, b?) where a != b: return a > b
            case (_?, nil): return true
            case (nil, _?): return false
            default: return $0.reference < $1.reference
            }
        }
    }
}

struct ContributorIdentity {
    let login: String
    let profile: URL
    let avatar: URL
}

enum ContributorCredits {
    static func newestFirst(_ credits: [ContributorCredit]) -> [ContributorCredit] {
        credits.sorted {
            switch ($0.lastContribution, $1.lastContribution) {
            case let (a?, b?) where a != b: return a > b
            case (_?, nil): return true
            case (nil, _?): return false
            default: return $0.id.lowercased() == $1.id.lowercased()
                ? $0.id < $1.id : $0.id.lowercased() < $1.id.lowercased()
            }
        }
    }

    private static func date(_ reference: String) -> Date? {
        dates[reference].flatMap { ISO8601DateFormatter().date(from: $0) }
    }

    // Inherited means present in the pinned BetterWispr base (9e7ce8ef).
    static let all: [ContributorCredit] = newestFirst([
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
    ])

    // Frozen public GitHub PR merge timestamps and commit committer timestamps.
    // Unknown dates remain nil. Keep source references and identity metadata reviewed with each release.
    private static let dates: [String: String] = [
        "#65": "2026-11-07T14:03:01Z",
        "#77": "2026-11-06T10:24:08Z",
        "#142": "2026-12-21T08:15:09Z",
        "#141": "2026-12-21T08:19:46Z",
        "#138": "2026-12-21T10:23:13Z",
        "#133": "2026-12-21T08:08:58Z",
        "#92": "2026-11-13T08:21:41Z",
        "#132": "2026-12-21T08:22:45Z",
        "#6": "2026-10-12T06:08:17Z",
        "#85": "2026-11-06T10:06:01Z",
        "#54": "2026-10-20T06:04:45Z",
        "#95": "2026-11-13T08:26:22Z",
        "#94": "2026-11-13T09:01:15Z",
        "#135": "2026-12-21T13:24:18Z",
        "#117": "2026-12-21T08:07:08Z",
        "#67": "2026-11-06T09:47:26Z",
        "#60": "2026-10-23T10:16:07Z",
        "#74": "2026-11-07T06:33:25Z",
        "#114": "2026-12-21T08:10:04Z",
        "#115": "2026-12-21T10:10:27Z",
        "#89": "2026-11-13T08:41:19Z",
        "#113": "2026-12-21T09:27:58Z",
        "#37": "2026-10-15T09:38:38Z",
        "#70": "2026-11-06T09:23:12Z",
        "#33": "2026-10-15T09:45:20Z",
        "#7": "2026-10-12T06:01:20Z",
        "ac6e71e": "2026-10-07T19:52:05Z",
        "6b51601": "2026-11-07T14:07:13Z",
    ]

    // Public PR author metadata; original creator/coauthor identities verified separately.
    static let identities: [String: ContributorIdentity] = [
        "5knnbdwm": .init(login: "5knnbdwm", profile: URL(string: "https://github.com/5knnbdwm")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/33049999?v=4")!),
        "advaitpaliwal": .init(login: "advaitpaliwal", profile: URL(string: "https://github.com/advaitpaliwal")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/66044327?v=4")!),
        "anmoltiwari0712": .init(login: "anmoltiwari0712", profile: URL(string: "https://github.com/anmoltiwari0712")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/96834701?v=4")!),
        "av": .init(login: "av", profile: URL(string: "https://github.com/av")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/38184623?v=4")!),
        "chanakya-net": .init(login: "chanakya-net", profile: URL(string: "https://github.com/chanakya-net")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/43135504?v=4")!),
        "Crashermage": .init(login: "Crashermage", profile: URL(string: "https://github.com/Crashermage")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/49247059?v=4")!),
        "CSundermanDVC": .init(login: "CSundermanDVC", profile: URL(string: "https://github.com/CSundermanDVC")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/260667129?v=4")!),
        "d-aleksandrov": .init(login: "d-aleksandrov", profile: URL(string: "https://github.com/d-aleksandrov")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/31533282?v=4")!),
        "dirac-run": .init(login: "dirac-run", profile: URL(string: "https://github.com/dirac-run")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/273849349?v=4")!),
        "Dishant1804": .init(login: "Dishant1804", profile: URL(string: "https://github.com/Dishant1804")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/115367435?v=4")!),
        "dmmeteo": .init(login: "dmmeteo", profile: URL(string: "https://github.com/dmmeteo")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/20076745?v=4")!),
        "edsonboldrini": .init(login: "edsonboldrini", profile: URL(string: "https://github.com/edsonboldrini")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/31242886?v=4")!),
        "halpha9": .init(login: "halpha9", profile: URL(string: "https://github.com/halpha9")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/74524893?v=4")!),
        "joenewbry": .init(login: "joenewbry", profile: URL(string: "https://github.com/joenewbry")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/2561196?v=4")!),
        "jsc2304": .init(login: "jsc2304", profile: URL(string: "https://github.com/jsc2304")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/181968212?v=4")!),
        "Kartik Labhshetwar": .init(login: "KartikLabhshetwar", profile: URL(string: "https://github.com/KartikLabhshetwar")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/141413343?v=4")!),
        "LuisPaGarcia": .init(login: "LuisPaGarcia", profile: URL(string: "https://github.com/LuisPaGarcia")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/22195501?v=4")!),
        "Mike Lyons": .init(login: "frenchie4111", profile: URL(string: "https://github.com/frenchie4111")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/1289108?v=4")!),
        "nprbst": .init(login: "nprbst", profile: URL(string: "https://github.com/nprbst")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/1227125?v=4")!),
        "Practical-Overthinker": .init(login: "Practical-Overthinker", profile: URL(string: "https://github.com/Practical-Overthinker")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/236177952?v=4")!),
        "reejosamuel": .init(login: "reejosamuel", profile: URL(string: "https://github.com/reejosamuel")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/1253679?v=4")!),
        "Romain04240": .init(login: "Romain04240", profile: URL(string: "https://github.com/Romain04240")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/125089050?v=4")!),
        "seymurglv": .init(login: "seymurglv", profile: URL(string: "https://github.com/seymurglv")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/91429742?v=4")!),
        "syabro": .init(login: "syabro", profile: URL(string: "https://github.com/syabro")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/29029?v=4")!),
        "vlokesh08": .init(login: "vlokesh08", profile: URL(string: "https://github.com/vlokesh08")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/76467286?v=4")!),
        "yibudak": .init(login: "yibudak", profile: URL(string: "https://github.com/yibudak")!, avatar: URL(string: "https://avatars.githubusercontent.com/u/52182279?v=4")!),
    ]

    private static let historicalRepository = URL(string: "https://github.com/opennookorg/betterwispr")!

    private static func commit(_ revision: String, _ summary: String) -> ContributorCredit.Contribution {
        .init(summary: summary, reference: revision, source: historicalRepository.appending(path: "commit/\(revision)"),
              inherited: true, date: date(revision))
    }

    private static func pullRequest(_ number: Int, _ summary: String, inherited: Bool = true) -> ContributorCredit.Contribution {
        .init(summary: summary, reference: "#\(number)", source: historicalRepository.appending(path: "pull/\(number)"),
              inherited: inherited, date: date("#\(number)"))
    }
}
