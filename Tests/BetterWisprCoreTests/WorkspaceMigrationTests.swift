import AppKit
import CryptoKit
import Foundation
import SwiftUI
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
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: fixture.source.path)
        let found = WorkspaceMigration.discoverSources(in: [fixture.source.deletingLastPathComponent()])
        let candidate = try #require(found.candidates.first)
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
        let preview = try await model.previewWorkspaceImport(file: candidate)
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

@Suite("Onboarding progress and import rollback")
struct OnboardingImportRollbackTests {
    @Test(arguments: [false, true])
    @MainActor func appCanRestoreAfterAdvancingOnboarding(initiallySaved: Bool) async throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let sourceHash = SHA256.hash(data: try fixture.writeSource())
        var previous = SavedState()
        if initiallySaved {
            previous.settings.autoPaste = false
            previous.history = [Transcript(createdAt: .now, text: "Existing text", rawText: "Existing text",
                                           duration: 1, modelName: "Synthetic", language: "en")]
            try fixture.store.save(previous)
            var json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: fixture.store.stateURL)) as? [String: Any])
            json["futureWorkspaceField"] = ["must survive"]
            try JSONSerialization.data(withJSONObject: json).write(to: fixture.store.stateURL)
        }
        let permissions = AppPermissions(microphone: MicrophoneAuthorization(readStatus: { .denied }, prompt: { false }),
                                         isAccessibilityGranted: { false }, promptForAccessibility: {}, openSettings: { _ in })
        let model = AppModel(store: fixture.store, startsServices: false, permissions: permissions)
        let preview = try await model.previewWorkspaceImport(file: fixture.source)
        #expect(preview.counts[.history]?.added == 1)
        #expect(preview.counts[.vocabulary]?.added == 1)
        #expect(try model.importWorkspace(preview, categories: [.history, .vocabulary, .preferences]))
        #expect(model.history.contains(fixture.transcript))
        #expect(model.settings.language == "fr")
        let oldRestore = try #require(try model.workspaceRestorePreview())

        try model.setOnboardingStep(OnboardingStep.permissions.rawValue)
        #expect(model.settings.onboardingStep == OnboardingStep.permissions.rawValue)
        #expect(try fixture.store.load().settings.onboardingStep == OnboardingStep.permissions.rawValue)
        #expect(throws: WorkspaceMigrationError.destinationChanged) { try model.restoreWorkspace(oldRestore) }
        #expect(model.history.contains(fixture.transcript))
        let currentRestore = try #require(try model.workspaceRestorePreview())
        try model.restoreWorkspace(currentRestore)
        previous.settings.onboardingStep = OnboardingStep.permissions.rawValue

        #expect(try fixture.store.load() == previous)
        #expect(model.history == previous.history)
        #expect(model.vocabulary == previous.vocabulary)
        #expect(model.settings.language == previous.settings.language)
        #expect(model.settings.onboardingStep == previous.settings.onboardingStep)
        if initiallySaved {
            let restored = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: fixture.store.stateURL)) as? [String: Any])
            #expect(restored["futureWorkspaceField"] as? [String] == ["must survive"])
        }
        #expect(SHA256.hash(data: try Data(contentsOf: fixture.source)) == sourceHash)
    }

    @Test @MainActor func finishingOnboardingKeepsTheImportRestorable() async throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource()
        let permissions = AppPermissions(microphone: MicrophoneAuthorization(readStatus: { .denied }, prompt: { false }),
                                         isAccessibilityGranted: { false }, promptForAccessibility: {}, openSettings: { _ in })
        let model = AppModel(store: fixture.store, startsServices: false, permissions: permissions)
        let preview = try await model.previewWorkspaceImport(file: fixture.source)
        #expect(try model.importWorkspace(preview, categories: [.history]))
        try model.setOnboardingStep(OnboardingStep.model.rawValue)
        try model.finishOnboarding()
        #expect(!model.needsOnboarding)
        let restore = try #require(try model.workspaceRestorePreview())
        try model.restoreWorkspace(restore)
        #expect(model.history.isEmpty)
        #expect(!model.needsOnboarding)
        #expect(try fixture.store.load().settings.completedOnboardingVersion == AppModel.onboardingVersion)
    }

    @Test func independentChangesDoNotGainAnImportBackupAfterContinuing() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        let migration = fixture.migration
        let initial = SavedState()
        let preview = try migration.preview(file: fixture.source, live: initial)
        let imported = try #require(try migration.apply(preview, categories: [.history, .vocabulary], live: initial))
        let originalRestore = try #require(try migration.restorePreview())

        var changed = imported
        changed.history[0].text = "New edit"
        changed.vocabulary = [.init(phrase: "New phrase", replacement: "New correction")]
        changed.settings.autoPaste = false
        #expect(throws: WorkspaceMigrationError.destinationChanged) {
            try migration.saveOnboardingProgress(step: 2, completedVersion: 0, live: changed)
        }
        #expect(try fixture.store.load() == imported)
        #expect(try migration.restorePreview() != nil)
        try fixture.store.save(changed)
        try migration.saveOnboardingProgress(step: 2, completedVersion: 0, live: imported)
        changed.settings.onboardingStep = 2
        #expect(try fixture.store.load() == changed)
        #expect(try migration.restorePreview() == nil)
        #expect(throws: WorkspaceMigrationError.destinationChanged) { try migration.restore(originalRestore) }
        #expect(try Data(contentsOf: fixture.source) == source)
    }

    @Test func navigationRefusesAConcurrentIndependentWrite() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        let initial = SavedState()
        let migration = fixture.migration
        let preview = try migration.preview(file: fixture.source, live: initial)
        let imported = try #require(try migration.apply(preview, categories: [.history], live: initial))
        let restore = try #require(try migration.restorePreview())
        var edited = imported
        edited.history[0].text = "Written during the save"
        let editedBytes = try LocalStore.encode(edited)
        let destination = fixture.store.stateURL
        let interrupted = WorkspaceMigration(store: fixture.store, beforeWrite: {
            // Simulates a writer outside ScribWave's shared directory lock.
            try editedBytes.write(to: destination, options: .atomic)
        })
        #expect(throws: WorkspaceMigrationError.destinationChanged) {
            try interrupted.saveOnboardingProgress(step: 1, completedVersion: 0, live: imported)
        }
        #expect(try Data(contentsOf: destination) == editedBytes)
        #expect(try migration.restorePreview() == nil)
        #expect(throws: WorkspaceMigrationError.destinationChanged) { try migration.restore(restore) }
        #expect(try Data(contentsOf: fixture.source) == source)
    }

    @Test func navigationCannotReactivateAnOlderReceipt() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let source = try fixture.writeSource()
        let migration = fixture.migration
        let initial = SavedState()
        let preview = try migration.preview(file: fixture.source, live: initial)
        let imported = try #require(try migration.apply(preview, categories: [.history], live: initial))
        try migration.saveOnboardingProgress(step: 2, completedVersion: 0, live: imported)
        let atStepTwo = try fixture.store.load()
        #expect(try migration.restorePreview() != nil)

        var altered = try Data(contentsOf: fixture.store.stateURL)
        altered.append(0x0a)
        try altered.write(to: fixture.store.stateURL, options: .atomic)
        #expect(try migration.restorePreview() == nil)
        try migration.saveOnboardingProgress(step: 1, completedVersion: 0, live: atStepTwo)
        let atStepOne = try fixture.store.load()
        #expect(throws: WorkspaceMigrationError.destinationChanged) {
            try migration.saveOnboardingProgress(step: 2, completedVersion: 0, live: atStepOne)
        }
        #expect(try fixture.store.load() == atStepOne)
        #expect(try migration.restorePreview() == nil)
        #expect(try Data(contentsOf: fixture.source) == source)
    }
}

@Suite("Metadata-only workspace discovery")
struct WorkspaceSourceDiscoveryTests {
    @Test func emptyAndUndocumentedFoldersDoNotYieldCandidates() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let folder = fixture.source.deletingLastPathComponent()
        try fixture.writeSource()
        let unexplored = WorkspaceMigration.discoverSources(in: [fixture.root])
        #expect(unexplored.candidates.isEmpty)
        #expect(unexplored.initialDirectory == fixture.root)

        let missing = WorkspaceMigration.discoverSources(in: [folder.appending(path: "missing")])
        #expect(missing.candidates.isEmpty)
        #expect(missing.initialDirectory == nil)
    }

    @Test func listsReadOnlyCandidatesWithoutValidatingOrChangingTheirContents() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        let sourceFolder = fixture.source.deletingLastPathComponent()
        let other = fixture.root.appending(path: "Other historical folder", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: false)
        let otherSource = other.appending(path: "workspace.json")
        let fake = Data("This is not a valid workspace.".utf8)
        try fake.write(to: fixture.source)
        try fake.write(to: otherSource)
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: fixture.source.path)

        let discovered = WorkspaceMigration.discoverSources(in: [sourceFolder, other, sourceFolder])
        #expect(discovered.candidates == [fixture.source, otherSource])
        #expect(discovered.initialDirectory?.path == sourceFolder.path)
        #expect(try Data(contentsOf: fixture.source) == fake)
        #expect(!FileManager.default.fileExists(atPath: fixture.store.directory.path))
    }

    @Test func refusesFolderAndFileSymlinksHardLinksAndDirectoriesNamedWorkspace() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource()
        let sourceFolder = fixture.source.deletingLastPathComponent()
        let linkedFolder = fixture.root.appending(path: "linked-folder")
        try FileManager.default.createSymbolicLink(at: linkedFolder, withDestinationURL: sourceFolder)
        #expect(WorkspaceMigration.discoverSources(in: [linkedFolder]).initialDirectory == nil)

        let other = fixture.root.appending(path: "other")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: false)
        let linkedFile = other.appending(path: "workspace.json")
        try FileManager.default.createSymbolicLink(at: linkedFile, withDestinationURL: fixture.source)
        #expect(WorkspaceMigration.discoverSources(in: [other]).candidates.isEmpty)

        try FileManager.default.removeItem(at: linkedFile)
        try FileManager.default.linkItem(at: fixture.source, to: linkedFile)
        #expect(WorkspaceMigration.discoverSources(in: [sourceFolder, other]).candidates.isEmpty)

        try FileManager.default.removeItem(at: linkedFile)
        try FileManager.default.createDirectory(at: linkedFile, withIntermediateDirectories: false)
        #expect(WorkspaceMigration.discoverSources(in: [other]).candidates.isEmpty)
    }

    @Test @MainActor func workspaceImportSheetFitsTwoWindowSizesWithSyntheticSources() throws {
        let fixture = try MigrationFixture()
        defer { fixture.remove() }
        try fixture.writeSource()
        let longFolder = fixture.root.appending(path: "Dossier historique fictif avec un nom volontairement long")
        try FileManager.default.createDirectory(at: longFolder, withIntermediateDirectories: false)
        try Data("Synthetic metadata".utf8).write(to: longFolder.appending(path: "workspace.json"))
        let found = WorkspaceMigration.discoverSources(in: [fixture.source.deletingLastPathComponent(), longFolder])
        #expect(found.candidates.count == 2)
        let permissions = AppPermissions(microphone: MicrophoneAuthorization(readStatus: { .denied }, prompt: { false }),
                                         isAccessibilityGranted: { false }, promptForAccessibility: {}, openSettings: { _ in })
        let model = AppModel(store: fixture.store, startsServices: false, permissions: permissions)
        for viewport in [CGSize(width: 360, height: 320), CGSize(width: 600, height: 510)] {
            let view = WorkspaceImportView(model: model, result: .constant(nil), discovery: found)
            let host = NSHostingController(rootView: view)
            let fitted = host.sizeThatFits(in: viewport)
            #expect(fitted.width <= viewport.width && fitted.height <= viewport.height)
        }
        #expect(!FileManager.default.fileExists(atPath: fixture.store.directory.path))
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
