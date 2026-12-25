// ScribWave imports a selected BetterWispr workspace into its separate local store.
import CryptoKit
import Foundation

public struct WorkspaceImportDiscovery: Sendable {
    public let candidates: [URL]
    public let initialDirectory: URL?
}

public enum WorkspaceImportCategory: String, CaseIterable, Hashable, Identifiable, Sendable {
    case vocabulary, history, preferences
    public var id: Self { self }
}

public struct WorkspaceImportCounts: Equatable, Sendable {
    public fileprivate(set) var added = 0
    public fileprivate(set) var unchanged = 0
    public fileprivate(set) var conflicts = 0

    public init() {}
}

public struct WorkspaceImportPreview: Sendable {
    public let counts: [WorkspaceImportCategory: WorkspaceImportCounts]
    public let historyBlocked: Bool

    public var applicableCategories: Set<WorkspaceImportCategory> {
        Set(counts.keys.filter { (counts[$0]?.added ?? 0) > 0 && ($0 != .history || !historyBlocked) })
    }

    fileprivate let source: HistoricalWorkspace
    fileprivate let destinationBytes: Data?
    fileprivate let destination: SavedState
    fileprivate let live: SavedState
}

public struct WorkspaceRestorePreview: Sendable {
    fileprivate let workspace: Data
}

public struct WorkspaceMigration: Sendable {
    private static let workspaceLimit = 64 * 1_048_576
    private static let backupLimit = 2 * workspaceLimit
    private static let filename = LocalStore.stateFilename

    private let store: LocalStore
    private let beforeWrite: @Sendable () throws -> Void

    public init(store: LocalStore) {
        self.init(store: store, beforeWrite: {})
    }

    init(store: LocalStore, beforeWrite: @escaping @Sendable () throws -> Void) {
        self.store = store
        self.beforeWrite = beforeWrite
    }

    /// Checks only the documented BetterWispr location. Other locations require a file selection.
    public static func discoverSources() -> WorkspaceImportDiscovery {
        discoverSources(in: [URL.applicationSupportDirectory.appending(path: "BetterWispr", directoryHint: .isDirectory)])
    }

    static func discoverSources(in folders: [URL]) -> WorkspaceImportDiscovery {
        var candidates: [URL] = []
        var firstDirectory: URL?
        var visited: Set<String> = []
        for folder in folders where folder.isFileURL && visited.insert(folder.path).inserted && !isCloudFolder(folder.path) {
            guard let containsWorkspace = try? WorkspaceDirectory.open(folder, { directory in
                try directory.requireLocalVolume()
                return directory.containsRegularFile(filename)
            }) else { continue }
            if firstDirectory == nil { firstDirectory = folder }
            if containsWorkspace { candidates.append(folder.appending(path: filename)) }
        }
        return WorkspaceImportDiscovery(candidates: candidates,
                                        initialDirectory: candidates.first?.deletingLastPathComponent() ?? firstDirectory)
    }

    private static func isCloudFolder(_ path: String) -> Bool {
        ["/Library/Mobile Documents", "/Library/CloudStorage"].contains {
            path.contains($0 + "/") || path.hasSuffix($0)
        }
    }

    public func preview(file: URL, live: SavedState, now: Date = .now) throws -> WorkspaceImportPreview {
        guard file.isFileURL, file.lastPathComponent == Self.filename else {
            throw WorkspaceMigrationError.selectWorkspace
        }
        let folder = file.deletingLastPathComponent().path
        guard !Self.isCloudFolder(folder) else {
            throw WorkspaceMigrationError.invalidLocation
        }
        let destinationInfo = try WorkspaceDirectory.open(store.directory) { directory in
            try directory.requireLocalVolume()
            return (try directory.identity(), try directory.read(Self.filename, limit: Self.workspaceLimit))
        }
        guard let source = try WorkspaceDirectory.open(file.deletingLastPathComponent(), { directory in
            try directory.requireLocalVolume()
            guard try directory.identity() != destinationInfo?.0 else { throw WorkspaceMigrationError.sameWorkspace }
            return try directory.read(Self.filename, limit: Self.workspaceLimit)
        }) ?? nil else {
            throw WorkspaceMigrationError.selectWorkspace
        }
        let bytes = destinationInfo?.1
        let destination = try bytes.map(LocalStore.decode) ?? live
        guard destination.history == live.history, destination.vocabulary == live.vocabulary,
              destination.settings.saveHistory == live.settings.saveHistory,
              destination.settings.historyRetention == live.settings.historyRetention,
              HistoricalPreferences(destination.settings) == HistoricalPreferences(live.settings) else {
            throw WorkspaceMigrationError.destinationChanged
        }
        let historical = try HistoricalWorkspace.decode(source)
        let merge = historical.merge(into: destination, categories: Set(WorkspaceImportCategory.allCases))
        let canKeepHistory = destination.settings.saveHistory
            && destination.settings.historyRetention.kept(merge.state.history, now: now).count == merge.state.history.count
        return WorkspaceImportPreview(counts: merge.counts, historyBlocked: !canKeepHistory,
                                      source: historical, destinationBytes: bytes, destination: destination, live: live)
    }

    /// Returns nil for an empty selection or an import that adds nothing.
    public func apply(_ preview: WorkspaceImportPreview, categories: Set<WorkspaceImportCategory>,
                      live: SavedState, now: Date = .now) throws -> SavedState? {
        guard !categories.isEmpty else { return nil }
        guard live == preview.live else { throw WorkspaceMigrationError.destinationChanged }
        let destination = preview.destination
        let merge = preview.source.merge(into: destination, categories: categories)
        guard merge.state != destination else { return nil }
        if merge.state.history != destination.history {
            guard !preview.historyBlocked, destination.settings.saveHistory,
                  destination.settings.historyRetention.kept(merge.state.history, now: now).count == merge.state.history.count else {
                throw WorkspaceMigrationError.historyRetention
            }
        }
        let bytes = try LocalStore.encode(merge.state)
        guard bytes.count <= Self.workspaceLimit else { throw WorkspaceMigrationError.fileTooLarge }
        let changed: Void? = try WorkspaceDirectory.open(store.directory, create: true, locked: true) { directory in
            try directory.requireLocalVolume()
            try Task.checkCancellation()
            try verifyDestination(directory, expected: preview.destinationBytes)
            try writeBackup(in: directory, previous: preview.destinationBytes, result: bytes)
            try directory.replace(Self.filename, with: bytes) {
                try checkBeforeWriting(directory, expected: preview.destinationBytes)
            }
        }
        guard changed != nil else { throw WorkspaceMigrationError.invalidLocation }
        return merge.state
    }

    /// Saves only onboarding progress. Reassociate a verified backup only when
    /// the exact result of the import is still on disk and matches the live state.
    public func saveOnboardingProgress(step: Int, completedVersion: Int, live: SavedState) throws {
        let progress = OnboardingProgress(step: step, completedVersion: completedVersion)
        let changed: Void? = try WorkspaceDirectory.open(store.directory, create: true, locked: true) { directory in
            try directory.requireLocalVolume()
            try Task.checkCancellation()
            let current = try directory.read(Self.filename, limit: Self.workspaceLimit)
            let persisted = try current.map(LocalStore.decode) ?? live
            let updated = try progress.updating(current, decoded: persisted)
            guard let updated, updated != current else { return }

            if let current, let backup = try directory.read(Self.backupName(for: current), limit: Self.backupLimit) {
                guard persisted == live else { throw WorkspaceMigrationError.destinationChanged }
                let receipt = try Self.decodeBackup(backup, result: current)
                let previous = try receipt.workspace.map(LocalStore.decode) ?? SavedState()
                let updatedPrevious = try progress.updating(receipt.workspace, decoded: previous)
                try writeBackup(in: directory, previous: updatedPrevious, result: updated)
            } else if directory.containsRegularFile(Self.backupName(for: updated)) {
                // A progress save must never reactivate an older receipt.
                throw WorkspaceMigrationError.destinationChanged
            }
            try directory.replace(Self.filename, with: updated) {
                try checkBeforeWriting(directory, expected: current)
            }
        }
        guard changed != nil else { throw WorkspaceMigrationError.invalidLocation }
    }

    public func restorePreview() throws -> WorkspaceRestorePreview? {
        try WorkspaceDirectory.open(store.directory) { directory -> WorkspaceRestorePreview? in
            try directory.requireLocalVolume()
            guard let current = try directory.read(Self.filename, limit: Self.workspaceLimit),
                  let backup = try directory.read(Self.backupName(for: current), limit: Self.backupLimit) else { return nil }
            _ = try Self.decodeBackup(backup, result: current)
            return WorkspaceRestorePreview(workspace: current)
        } ?? nil
    }

    /// Restores previous bytes exactly, or removes a workspace that was created by the import.
    public func restore(_ preview: WorkspaceRestorePreview) throws -> SavedState {
        let restored = try WorkspaceDirectory.open(store.directory, locked: true) { directory -> SavedState in
            try directory.requireLocalVolume()
            let current = preview.workspace
            try verifyDestination(directory, expected: current)
            let backup = try backupBytes(in: directory, name: Self.backupName(for: current))
            let receipt = try Self.decodeBackup(backup, result: current)
            if let previous = receipt.workspace {
                let state = try LocalStore.decode(previous)
                try directory.replace(Self.filename, with: previous) {
                    try checkBeforeWriting(directory, expected: current)
                }
                return state
            }
            try checkBeforeWriting(directory, expected: current)
            try directory.remove(Self.filename)
            return SavedState()
        }
        guard let restored else { throw WorkspaceMigrationError.noBackup }
        return restored
    }

    /// Keep app runtime properties and integration settings while applying only the migrated preferences.
    public static func applyCompatiblePreferences(from source: AppSettings, to destination: inout AppSettings) {
        _ = HistoricalPreferences(source).apply(to: &destination, preservingCustomValues: false)
    }

    private func checkBeforeWriting(_ directory: WorkspaceDirectory, expected: Data?) throws {
        try Task.checkCancellation()
        try beforeWrite()
        try verifyDestination(directory, expected: expected)
    }

    private func verifyDestination(_ directory: WorkspaceDirectory, expected: Data?) throws {
        guard try directory.read(Self.filename, limit: Self.workspaceLimit) == expected else {
            throw WorkspaceMigrationError.destinationChanged
        }
    }

    private func backupBytes(in directory: WorkspaceDirectory, name: String) throws -> Data {
        guard let bytes = try directory.read(name, limit: Self.backupLimit) else { throw WorkspaceMigrationError.noBackup }
        return bytes
    }

    private func writeBackup(in directory: WorkspaceDirectory, previous: Data?, result: Data) throws {
        let name = Self.backupName(for: result)
        let receipt = Backup(workspace: previous, result: result)
        let bytes = try JSONEncoder().encode(receipt)
        guard bytes.count <= Self.backupLimit else { throw WorkspaceMigrationError.fileTooLarge }
        _ = try directory.read(name, limit: Self.backupLimit)
        try directory.replace(name, with: bytes)
        let verified = try backupBytes(in: directory, name: name)
        guard bytes == verified, try Self.decodeBackup(verified, result: result) == receipt else {
            throw WorkspaceMigrationError.backupInvalid
        }
    }

    private struct OnboardingProgress {
        let step: Int
        let completedVersion: Int

        func updating(_ original: Data?, decoded: SavedState) throws -> Data? {
            guard decoded.settings.onboardingStep != step
                || decoded.settings.completedOnboardingVersion != completedVersion else { return original }
            var expected = decoded
            expected.settings.onboardingStep = step
            expected.settings.completedOnboardingVersion = completedVersion
            let updated: Data
            if let original {
                // Preserve fields unknown to this version alongside the restored data.
                guard var workspace = try JSONSerialization.jsonObject(with: original) as? [String: Any],
                      var settings = workspace["settings"] as? [String: Any] else {
                    throw WorkspaceMigrationError.invalidWorkspace
                }
                settings["onboardingStep"] = step
                settings["completedOnboardingVersion"] = completedVersion
                workspace["settings"] = settings
                updated = try JSONSerialization.data(withJSONObject: workspace, options: [.sortedKeys, .prettyPrinted])
            } else {
                updated = try LocalStore.encode(expected)
            }
            guard updated.count <= WorkspaceMigration.workspaceLimit else { throw WorkspaceMigrationError.fileTooLarge }
            guard try LocalStore.decode(updated) == expected else { throw WorkspaceMigrationError.destinationChanged }
            return updated
        }
    }

    private static func backupName(for result: Data) -> String {
        let digest = SHA256.hash(data: result).map { String(format: "%02x", $0) }.joined()
        return ".scribwave-import-\(digest).json"
    }

    private static func decodeBackup(_ bytes: Data, result: Data) throws -> Backup {
        guard let backup = try? JSONDecoder().decode(Backup.self, from: bytes),
              backup.version == 1, backup.digest == Backup.digest(of: backup.workspace),
              backup.resultDigest == Data(SHA256.hash(data: result)) else {
            throw WorkspaceMigrationError.backupInvalid
        }
        return backup
    }

    private struct Backup: Codable, Equatable {
        var version: Int = 1
        let workspace: Data?
        let digest: Data
        let resultDigest: Data

        init(workspace: Data?, result: Data) {
            self.workspace = workspace
            digest = Self.digest(of: workspace)
            resultDigest = Data(SHA256.hash(data: result))
        }

        static func digest(of bytes: Data?) -> Data {
            var hasher = SHA256()
            hasher.update(data: Data([bytes == nil ? 0 : 1]))
            if let bytes { hasher.update(data: bytes) }
            return Data(hasher.finalize())
        }
    }
}

private struct HistoricalWorkspace: Decodable, Sendable {
    let settings: HistoricalPreferences
    let history: [Transcript]
    let vocabulary: [VocabularyEntry]

    private struct Header: Decodable { let version: Int }

    static func decode(_ bytes: Data) throws -> Self {
        let decoder = JSONDecoder()
        do {
            let version = try decoder.decode(Header.self, from: bytes).version
            guard version == 1 else { throw WorkspaceMigrationError.unsupportedVersion }
            let source = try decoder.decode(Self.self, from: bytes)
            guard source.settings.hasValidLanguages, source.history.allSatisfy({ $0.duration >= 0 && $0.createdAt.timeIntervalSinceReferenceDate.isFinite }),
                  source.vocabulary.allSatisfy({ !$0.phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
                throw WorkspaceMigrationError.invalidWorkspace
            }
            return source
        } catch let error as WorkspaceMigrationError {
            throw error
        } catch {
            throw WorkspaceMigrationError.invalidWorkspace
        }
    }

    func merge(into destination: SavedState, categories: Set<WorkspaceImportCategory>)
        -> (state: SavedState, counts: [WorkspaceImportCategory: WorkspaceImportCounts]) {
        var updated = destination
        var counts: [WorkspaceImportCategory: WorkspaceImportCounts] = [:]
        if categories.contains(.vocabulary) {
            var phrases = Set(destination.vocabulary.map { Self.phraseKey($0.phrase) })
            counts[.vocabulary] = Self.merge(vocabulary, into: &updated.vocabulary) {
                phrases.insert(Self.phraseKey($0.phrase)).inserted
            }
        }
        if categories.contains(.history) {
            counts[.history] = Self.merge(history, into: &updated.history) { _ in true }
            if (counts[.history]?.added ?? 0) > 0 {
                updated.history.sort { $0.createdAt > $1.createdAt }
            }
        }
        if categories.contains(.preferences) {
            counts[.preferences] = settings.apply(to: &updated.settings, preservingCustomValues: true)
        }
        return (updated, counts)
    }

    private static func phraseKey(_ phrase: String) -> String {
        phrase.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func merge<Item: Identifiable & Equatable>(_ incoming: [Item], into destination: inout [Item],
                                                              permitsAddition: (Item) -> Bool) -> WorkspaceImportCounts {
        var entries = Dictionary(destination.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var counts = WorkspaceImportCounts()
        for item in incoming {
            if let previous = entries[item.id] {
                if previous == item { counts.unchanged += 1 } else { counts.conflicts += 1 }
            } else if permitsAddition(item) {
                destination.append(item)
                entries[item.id] = item
                counts.added += 1
            } else {
                counts.conflicts += 1
            }
        }
        return counts
    }
}

/// Only these fields are decoded from source settings. Optional integrations, OS permissions,
/// credentials, model/provider choices, retained audio and app-specific settings stay separate.
private struct HistoricalPreferences: Decodable, Equatable, Sendable {
    let language: String
    let dictationLanguages: Set<String>?
    let showCapsule: Bool
    let capsulePlacement: CapsulePlacement?
    let capsulePosition: CapsulePlacement?
    let appendTrailingSpace: Bool?
    let writesNumbersAsDigits: Bool?
    let removeFinalPeriod: Bool?

    init(_ settings: AppSettings) {
        language = settings.language
        dictationLanguages = settings.dictationLanguages
        showCapsule = settings.showCapsule
        capsulePlacement = settings.capsulePlacement
        capsulePosition = nil
        appendTrailingSpace = settings.appendTrailingSpace
        writesNumbersAsDigits = settings.writesNumbersAsDigits
        removeFinalPeriod = settings.removeFinalPeriod
    }

    var hasValidLanguages: Bool {
        func isCode(_ text: String) -> Bool {
            text.utf8.count <= 32 && text.range(of: #"\A[A-Za-z]{2,3}(?:[-_][A-Za-z0-9]{2,8}){0,2}\z"#,
                                               options: .regularExpression) != nil
        }
        return (language == "auto" || isCode(language))
            && (dictationLanguages?.allSatisfy(isCode) ?? true)
    }

    func apply(to settings: inout AppSettings, preservingCustomValues: Bool) -> WorkspaceImportCounts {
        let defaults = AppSettings()
        var counts = WorkspaceImportCounts()
        func apply<Value: Equatable>(_ incoming: Value?, _ key: WritableKeyPath<AppSettings, Value>) {
            guard let incoming else { return }
            if settings[keyPath: key] == incoming {
                counts.unchanged += 1
            } else if preservingCustomValues && settings[keyPath: key] != defaults[keyPath: key] {
                counts.conflicts += 1
            } else {
                settings[keyPath: key] = incoming
                counts.added += 1
            }
        }
        apply(language, \.language)
        apply(dictationLanguages, \.dictationLanguages)
        apply(showCapsule, \.showCapsule)
        apply(capsulePlacement ?? capsulePosition, \.capsulePlacement)
        apply(appendTrailingSpace, \.appendTrailingSpace)
        apply(writesNumbersAsDigits, \.writesNumbersAsDigits)
        apply(removeFinalPeriod, \.removeFinalPeriod)
        return counts
    }
}

public enum WorkspaceMigrationError: LocalizedError, Equatable {
    case selectWorkspace, sameWorkspace, invalidLocation, unsupportedVersion, invalidWorkspace, destinationUnreadable
    case destinationChanged, fileChanged, fileTooLarge, historyRetention, noBackup, backupInvalid, workspaceBusy

    public var errorDescription: String? {
        switch self {
        case .selectWorkspace: L10n.tr("Choose the BetterWispr workspace.json file.")
        case .sameWorkspace: L10n.tr("Choose a workspace outside ScribWave’s data folder.")
        case .invalidLocation: L10n.tr("Choose a regular local workspace file and folders without links.")
        case .unsupportedVersion: L10n.tr("This BetterWispr workspace format is unsupported.")
        case .invalidWorkspace: L10n.tr("This file is not a complete BetterWispr workspace.")
        case .destinationUnreadable: L10n.tr("ScribWave’s saved workspace could not be read. Restore it separately before importing.")
        case .destinationChanged: L10n.tr("ScribWave’s workspace changed. Open a new preview or reopen ScribWave if the problem persists.")
        case .fileChanged: L10n.tr("A workspace file changed while it was being read. Try again.")
        case .fileTooLarge: L10n.tr("This workspace exceeds the 64 MB import limit.")
        case .historyRetention: L10n.tr("ScribWave’s history settings would discard imported dictations. Review those settings or skip history.")
        case .noBackup: L10n.tr("There is no import backup for the current workspace.")
        case .backupInvalid: L10n.tr("The import backup could not be verified.")
        case .workspaceBusy: L10n.tr("Finish the current dictation and save any pending text before importing or restoring.")
        }
    }
}
