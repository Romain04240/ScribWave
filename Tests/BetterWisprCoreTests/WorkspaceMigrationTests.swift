import CryptoKit
import Foundation
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@Suite("Local workspace migration")
struct WorkspaceMigrationTests {
    @Test func previewAndCancellationLeaveBothFilesUntouched() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        let initialHash = SHA256.hash(data: source)
        let migration = fixture.migration
        let preview = try migration.preview(file: fixture.source, live: SavedState())

        #expect(preview.counts[.history]?.added == 1)
        #expect(preview.counts[.vocabulary]?.added == 1)
        #expect(preview.counts[.preferences]?.added == 2)
        #expect(try migration.apply(preview, categories: [], live: SavedState()) == nil)
        #expect(!FileManager.default.fileExists(atPath: fixture.store.directory.path))
        #expect(SHA256.hash(data: try Data(contentsOf: fixture.source)) == initialHash)
    }

    @Test func importPreservesDestinationConflictsAndRestoresExactBytes() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        var existing = SavedState()
        existing.settings.language = "de"
        var transcript = fixture.transcript
        transcript.text = "Destination edit"
        existing.history = [transcript]
        existing.vocabulary = [.init(phrase: "LOCAL PHRASE", replacement: "Destination term")]
        try FileManager.default.createDirectory(at: fixture.store.directory, withIntermediateDirectories: false)
        var original = try JSONEncoder().encode(existing)
        original.append(contentsOf: [0x0a, 0x20, 0x0a])
        try original.write(to: fixture.store.stateURL)
        let migration = fixture.migration
        let preview = try migration.preview(file: fixture.source, live: existing)
        #expect(preview.counts[.history]?.conflicts == 1)
        #expect(preview.counts[.vocabulary]?.conflicts == 1)
        #expect(preview.counts[.preferences]?.conflicts == 1)
        let imported = try #require(try migration.apply(preview, categories: Set(WorkspaceImportCategory.allCases), live: existing))
        #expect(imported.history == existing.history)
        #expect(imported.vocabulary == existing.vocabulary)
        #expect(imported.settings.language == "de")
        #expect(!imported.settings.showCapsule)
        #expect(!imported.settings.telemetryEnabled)
        #expect(imported.settings.speechConnections.isEmpty)

        let second = try migration.preview(file: fixture.source, live: imported)
        #expect(second.applicableCategories.isEmpty)
        #expect(try migration.apply(second, categories: Set(WorkspaceImportCategory.allCases), live: imported) == nil)
        let restore = try #require(try migration.restorePreview())
        #expect(try migration.restore(restore) == existing)
        #expect(try Data(contentsOf: fixture.store.stateURL) == original)
        #expect(SHA256.hash(data: try Data(contentsOf: fixture.source)) == SHA256.hash(data: source))
    }

    @Test func importIntoEmptyDestinationPreservesDatesTextLanguageAndLearnedFlag() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        let migration = fixture.migration
        let initial = SavedState()
        let preview = try migration.preview(file: fixture.source, live: initial)
        let imported = try #require(try migration.apply(preview, categories: [.history, .vocabulary], live: initial))
        #expect(imported.history == [fixture.transcript])
        #expect(imported.vocabulary.first?.learned == true)
        #expect(imported.settings == initial.settings)
        let repeated = try migration.preview(file: fixture.source, live: imported)
        #expect(try migration.apply(repeated, categories: [.history, .vocabulary], live: imported) == nil)
        let restore = try #require(try migration.restorePreview())
        #expect(try migration.restore(restore) == initial)
        #expect(!FileManager.default.fileExists(atPath: fixture.store.stateURL.path))
        #expect(try Data(contentsOf: fixture.source) == source)
    }

    @Test func rejectsUnknownSchemaAndMalformedUnselectedHistory() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource(version: 99)
        #expect(throws: WorkspaceMigrationError.unsupportedVersion) {
            try fixture.migration.preview(file: fixture.source, live: SavedState())
        }
        try fixture.writeSource(history: [["text": "Missing required fields"]])
        #expect(throws: WorkspaceMigrationError.invalidWorkspace) {
            try fixture.migration.preview(file: fixture.source, live: SavedState())
        }
        #expect(!FileManager.default.fileExists(atPath: fixture.store.directory.path))
    }

    @Test func rejectsLinksAndSameWorkspace() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource()
        let linkedFolder = fixture.root.appending(path: "linked-source")
        try FileManager.default.createSymbolicLink(at: linkedFolder, withDestinationURL: fixture.source.deletingLastPathComponent())
        #expect(throws: WorkspaceMigrationError.invalidLocation) {
            try fixture.migration.preview(file: linkedFolder.appending(path: "workspace.json"), live: SavedState())
        }

        let other = fixture.root.appending(path: "other")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: false)
        let linkedFile = other.appending(path: "workspace.json")
        try FileManager.default.createSymbolicLink(at: linkedFile, withDestinationURL: fixture.source)
        #expect(throws: WorkspaceMigrationError.invalidLocation) {
            try fixture.migration.preview(file: linkedFile, live: SavedState())
        }

        let same = WorkspaceMigration(store: LocalStore(directory: fixture.source.deletingLastPathComponent()))
        #expect(throws: WorkspaceMigrationError.sameWorkspace) {
            try same.preview(file: fixture.source, live: SavedState())
        }
        try FileManager.default.createSymbolicLink(at: fixture.store.directory, withDestinationURL: other)
        #expect(throws: WorkspaceMigrationError.invalidLocation) {
            try fixture.migration.preview(file: fixture.source, live: SavedState())
        }
    }

    @Test func changedDestinationBlocksImportAndRestore() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource()
        let initial = SavedState()
        try fixture.store.save(initial)
        let migration = fixture.migration
        let preview = try migration.preview(file: fixture.source, live: initial)
        var changed = initial
        changed.settings.autoPaste = false
        try fixture.store.save(changed)
        #expect(throws: WorkspaceMigrationError.destinationChanged) {
            try migration.apply(preview, categories: [.history], live: initial)
        }
        let fresh = try migration.preview(file: fixture.source, live: changed)
        let imported = try #require(try migration.apply(fresh, categories: [.history], live: changed))
        let restore = try #require(try migration.restorePreview())
        changed = imported
        changed.history[0].text = "Edit after the import"
        try fixture.store.save(changed)
        #expect(throws: WorkspaceMigrationError.destinationChanged) { try migration.restore(restore) }
        #expect(try migration.restorePreview() == nil)
        #expect(try fixture.store.load() == changed)
    }

    @Test func interruptedWriteAndCorruptBackupDoNotReplaceTheWorkspace() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        let initial = SavedState()
        try fixture.store.save(initial)
        let original = try Data(contentsOf: fixture.store.stateURL)
        let interrupted = WorkspaceMigration(store: fixture.store, beforeWrite: { throw CancellationError() })
        let preview = try interrupted.preview(file: fixture.source, live: initial)
        #expect(throws: CancellationError.self) {
            try interrupted.apply(preview, categories: [.history], live: initial)
        }
        #expect(try Data(contentsOf: fixture.store.stateURL) == original)
        #expect(try interrupted.restorePreview() == nil)

        let migration = fixture.migration
        _ = try #require(try migration.apply(preview, categories: [.history], live: initial))
        let intact = try Data(contentsOf: fixture.store.stateURL)
        let restore = try #require(try migration.restorePreview())
        let files = try FileManager.default.contentsOfDirectory(at: fixture.store.directory, includingPropertiesForKeys: nil)
        let backup = try #require(files.first { $0.lastPathComponent.hasPrefix(".scribwave-import-") })
        try Data(#"{"version":1}"#.utf8).write(to: backup)
        #expect(throws: WorkspaceMigrationError.backupInvalid) { try migration.restore(restore) }
        #expect(try Data(contentsOf: fixture.store.stateURL) == intact)
        #expect(try Data(contentsOf: fixture.source) == source)
    }

    @Test func incompatibleRetentionBlocksHistoryAndAllowsOtherCategories() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource()
        var existing = SavedState()
        existing.settings.historyRetention = .threeDays
        let now = fixture.transcript.createdAt.addingTimeInterval(10 * 86_400)
        try fixture.store.save(existing)
        let preview = try fixture.migration.preview(file: fixture.source, live: existing, now: now)
        #expect(preview.historyBlocked)
        #expect(preview.applicableCategories == [.vocabulary, .preferences])
        #expect(throws: WorkspaceMigrationError.historyRetention) {
            try fixture.migration.apply(preview, categories: [.history], live: existing, now: now)
        }
        let imported = try #require(try fixture.migration.apply(preview, categories: [.vocabulary], live: existing, now: now))
        #expect(imported.history.isEmpty)
        #expect(imported.settings.historyRetention == .threeDays)
    }

    @Test @MainActor func appEntryPointUpdatesAndRestoresItsLiveState() async throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let sample = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Fixtures/WorkspaceMigration/BetterWispr/workspace.json")
        let sampleBytes = try Data(contentsOf: sample)
        try sampleBytes.write(to: fixture.source)
        let permissions = AppPermissions(
            microphone: MicrophoneAuthorization(readStatus: { .denied }, prompt: {
                Issue.record("Migration must not request microphone access.")
                return false
            }),
            isAccessibilityGranted: { false },
            promptForAccessibility: { Issue.record("Migration must not request Accessibility access.") },
            openSettings: { _ in Issue.record("Migration must not open System Settings.") }
        )
        let model = AppModel(store: fixture.store, startsServices: false, permissions: permissions)
        let preview = try await model.previewWorkspaceImport(file: fixture.source)
        #expect(model.history.isEmpty)
        #expect(try model.importWorkspace(preview, categories: [.history, .vocabulary]))
        #expect(model.history.map(\.text) == ["Le carnet de test est prêt."])
        #expect(model.history.first?.language == "fr")
        #expect(model.vocabulary.map(\.replacement) == ["ScribWave"])
        #expect(model.vocabulary.first?.learned == true)
        let restore = try #require(try model.workspaceRestorePreview())
        try model.restoreWorkspace(restore)
        #expect(model.history.isEmpty)
        #expect(model.vocabulary.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: fixture.store.stateURL.path))
        #expect(try Data(contentsOf: fixture.source) == sampleBytes)
    }
}

private struct MigrationFixture {
    let root: URL
    let source: URL
    let store: LocalStore
    let transcript = Transcript(createdAt: Date(timeIntervalSinceReferenceDate: 12_345),
                                text: "Corrected sample", rawText: "Raw sample", duration: 3,
                                modelName: "Synthetic", language: "fr")
    var migration: WorkspaceMigration { WorkspaceMigration(store: store) }

    init() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "scribwave-test-\(UUID().uuidString)")
        let original = url.appending(path: "BetterWispr")
        try FileManager.default.createDirectory(at: original, withIntermediateDirectories: true)
        root = try WorkspaceDirectory.canonicalExistingURL(url)
        source = root.appending(path: "BetterWispr/workspace.json")
        store = LocalStore(directory: root.appending(path: "ScribWave"))
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    @discardableResult
    func writeSource(version: Int = 1, history: [[String: Any]]? = nil) throws -> Data {
        var state = SavedState()
        state.version = version
        state.settings.language = "fr"
        state.settings.showCapsule = false
        state.history = [transcript]
        state.vocabulary = [.init(phrase: "local phrase", replacement: "source term", learned: true)]
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        var settings = try #require(json["settings"] as? [String: Any])
        settings["telemetryEnabled"] = true
        settings["speechConnections"] = [["credential": "synthetic-sensitive-value"]]
        json["settings"] = settings
        if let history { json["history"] = history }
        let bytes = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        try bytes.write(to: source)
        return bytes
    }
}
