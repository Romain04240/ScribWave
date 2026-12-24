// Modified for ScribWave. See NOTICE.
import Darwin
import Foundation

public struct SavedState: Codable, Equatable, Sendable {
    public var version = 1
    public var settings = AppSettings()
    public var history: [Transcript] = []
    public var vocabulary: [VocabularyEntry] = []
    public init() {}
}

public struct LocalStore: Sendable {
    public let directory: URL
    private let setWorkspacePermissions: @Sendable (URL) throws -> Void
    static let stateFilename = "workspace.json"
    public var stateURL: URL { directory.appendingPathComponent(Self.stateFilename) }

    public init(directory: URL? = nil) {
        self.init(directory: directory ?? ScribWaveIdentity.applicationSupport) { url in
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
    }

    init(directory: URL, setWorkspacePermissions: @escaping @Sendable (URL) throws -> Void) {
        self.directory = directory
        self.setWorkspacePermissions = setWorkspacePermissions
    }

    public func load() throws -> SavedState {
        guard FileManager.default.fileExists(atPath: stateURL.path) else { return SavedState() }
        return try Self.decode(Data(contentsOf: stateURL))
    }

    static func decode(_ bytes: Data) throws -> SavedState {
        let state = try JSONDecoder().decode(SavedState.self, from: bytes)
        guard state.version == 1 else { throw StoreError.unsupportedVersion(state.version) }
        return state
    }

    static func encode(_ state: SavedState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(state)
    }

    public func save(_ state: SavedState) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        // Normal saves and migrations serialize on the same workspace directory.
        let physicalDirectory = try WorkspaceDirectory.canonicalExistingURL(directory)
        let locked: Void? = try WorkspaceDirectory.open(physicalDirectory, locked: true) { _ in
            try saveWhileLocked(state)
        }
        guard locked != nil else { throw POSIXError(.ENOENT) }
    }

    private func saveWhileLocked(_ state: SavedState) throws {
        let staging = directory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false,
                                               attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: staging) }
        let temporary = staging.appendingPathComponent(stateURL.lastPathComponent)
        try Self.encode(state).write(to: temporary)
        try setWorkspacePermissions(temporary)
        // The replacement is the last fallible operation affecting the workspace.
        guard rename(temporary.path, stateURL.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}

public enum StoreError: LocalizedError {
    case unsupportedVersion(Int)
    public var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version): L10n.tr("This workspace uses version %@. Update ScribWave before opening it.", String(version))
        }
    }
}
