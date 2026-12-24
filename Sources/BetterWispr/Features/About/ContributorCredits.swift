// ScribWave credits human contributors whose public work can be traced.
import BetterWisprCore
import Foundation

struct ContributorCredit: Identifiable {
    let name: String
    let source: URL
    var id: String { name }
}

enum ContributorCredits {
    static let original = [
        commit("Kartik Labhshetwar", "ac6e71e"),
    ]

    // The links identify public contributions, including ones outside the ScribWave base.
    static let historical = [
        pullRequest("5knnbdwm", 65),
        pullRequest("advaitpaliwal", 124),
        pullRequest("anmoltiwari0712", 142),
        pullRequest("av", 141),
        pullRequest("chanakya-net", 138),
        pullRequest("Crashermage", 133),
        pullRequest("CSundermanDVC", 92),
        pullRequest("d-aleksandrov", 132),
        pullRequest("dirac-run", 6),
        pullRequest("Dishant1804", 85),
        pullRequest("dmmeteo", 54),
        pullRequest("edsonboldrini", 112),
        pullRequest("halpha9", 94),
        pullRequest("joenewbry", 135),
        pullRequest("jsc2304", 117),
        pullRequest("LuisPaGarcia", 67),
        commit("Mike Lyons", "6b51601"),
        pullRequest("nprbst", 60),
        pullRequest("Practical-Overthinker", 74),
        pullRequest("reejosamuel", 114),
        pullRequest("Romain04240", 113),
        pullRequest("seymurglv", 37),
        pullRequest("syabro", 70),
        pullRequest("vlokesh08", 33),
        pullRequest("yibudak", 7),
    ]

    static let scribWave = [
        ContributorCredit(name: "Romain04240", source: ScribWaveIdentity.repository),
    ]

    private static let historicalRepository = URL(string: "https://github.com/opennookorg/betterwispr")!

    private static func commit(_ name: String, _ revision: String) -> ContributorCredit {
        ContributorCredit(name: name, source: historicalRepository.appending(path: "commit/\(revision)"))
    }

    private static func pullRequest(_ name: String, _ number: Int) -> ContributorCredit {
        ContributorCredit(name: name, source: historicalRepository.appending(path: "pull/\(number)"))
    }
}
