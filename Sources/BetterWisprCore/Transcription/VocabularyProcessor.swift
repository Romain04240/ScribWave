import Foundation

public enum VocabularyProcessor {
    private static let misheardAppName = "ScreamWave"

    /// Give compatible on-device recognizers the brand spelling after the user’s hints.
    public static func dictationHints(_ entries: [VocabularyEntry], onDevice: Bool) -> [String] {
        let userHints = hints(entries)
        guard onDevice, !definesAppName(entries),
              !userHints.contains(where: { $0.caseInsensitiveCompare(ScribWaveIdentity.name) == .orderedSame }) else {
            return userHints
        }
        return userHints + [ScribWaveIdentity.name]
    }

    public static func correctedDictation(_ entries: [VocabularyEntry], settings: AppSettings, in text: String) -> (text: String, fixes: Int) {
        corrected(settings.replacements(entries), in: text,
                  correctAppName: settings.correctScribWaveName && !definesAppName(entries))
    }

    private static func definesAppName(_ entries: [VocabularyEntry]) -> Bool {
        entries.contains { entry in
            entry.phrase.caseInsensitiveCompare(misheardAppName) == .orderedSame
                || entry.phrase.caseInsensitiveCompare(ScribWaveIdentity.name) == .orderedSame
        }
    }

    /// One pass avoids cascading replacements; Unicode boundaries preserve words like café.
    public static func apply(_ entries: [VocabularyEntry], to text: String) -> String {
        corrected(entries, in: text).text
    }

    /// The spellings to boost; spoken commands are left out because boosting them rewrites neighbouring words.
    public static func hints(_ entries: [VocabularyEntry]) -> [String] {
        entries.filter { !VoiceCommands.isSpokenCommand($0.replacement) }.map { $0.replacement.isEmpty ? $0.phrase : $0.replacement }
    }

    /// Applies only the entries written as a spoken command, so "Kocia Mark" can become "question mark" before voice commands run.
    public static func correctedCommands(_ entries: [VocabularyEntry], in text: String) -> (text: String, fixes: Int) {
        corrected(entries.filter { VoiceCommands.isSpokenCommand($0.replacement) }, in: text)
    }

    /// Applies vocabulary and counts the matches whose spelling actually changed.
    public static func corrected(_ entries: [VocabularyEntry], in text: String) -> (text: String, fixes: Int) {
        corrected(entries, in: text, correctAppName: false)
    }

    private static func corrected(_ entries: [VocabularyEntry], in text: String, correctAppName: Bool) -> (text: String, fixes: Int) {
        let entries = entries.filter { !$0.phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.phrase.count > $1.phrase.count }
        var patterns = entries.map { NSRegularExpression.escapedPattern(for: $0.phrase) }
        if correctAppName {
            let exactName = NSRegularExpression.escapedPattern(for: misheardAppName)
            // Match the exact standalone spelling. Preserve addresses, URL components and filenames.
            patterns.append(#"(?<![@/.:])(?-i:\#(exactName))(?![@/:]|\.[\p{L}\p{N}])"#)
        }
        guard !patterns.isEmpty else { return (text.trimmingCharacters(in: .whitespacesAndNewlines), 0) }
        let alternatives = patterns.joined(separator: "|")
        guard let regex = try? NSRegularExpression(pattern: "(?<![\\p{L}\\p{M}\\p{N}_])(?:\(alternatives))(?![\\p{L}\\p{M}\\p{N}_])", options: .caseInsensitive) else { return (text, 0) }
        let source = text as NSString
        let output = NSMutableString(string: text)
        var fixes = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: source.length)).reversed() {
            let phrase = source.substring(with: match.range)
            if let entry = entries.first(where: { $0.phrase.caseInsensitiveCompare(phrase) == .orderedSame }) {
                let replacement = entry.replacement.isEmpty ? entry.phrase : entry.replacement
                if replacement != phrase { fixes += 1 }
                output.replaceCharacters(in: match.range, with: replacement)
            } else if correctAppName, phrase == misheardAppName {
                fixes += 1
                output.replaceCharacters(in: match.range, with: ScribWaveIdentity.name)
            }
        }
        return ((output as String).trimmingCharacters(in: .whitespacesAndNewlines), fixes)
    }
}
