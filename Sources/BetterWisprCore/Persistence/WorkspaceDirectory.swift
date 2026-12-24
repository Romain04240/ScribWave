// ScribWave uses descriptor-relative I/O for workspace migration.
import Darwin
import Foundation

/// A directory opened without following any symlink in its path.
struct WorkspaceDirectory {
    private let descriptor: Int32

    struct Identity: Equatable {
        let device: dev_t
        let inode: ino_t
    }

    func identity() throws -> Identity {
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { throw Self.systemError() }
        return Identity(device: info.st_dev, inode: info.st_ino)
    }

    /// Ordinary saves accept the system’s aliases (such as /var). Migration never
    /// canonicalizes a selected path, so links in the import source are still rejected.
    static func canonicalExistingURL(_ url: URL) throws -> URL {
        guard let path = realpath(url.path, nil) else { throw systemError() }
        defer { free(path) }
        return URL(fileURLWithPath: String(cString: path), isDirectory: true)
    }

    static func open<Result>(_ url: URL, create: Bool = false, locked: Bool = false,
                             _ body: (Self) throws -> Result) throws -> Result? {
        guard url.isFileURL, url.path.hasPrefix("/") else { throw WorkspaceMigrationError.invalidLocation }
        var fd = Darwin.open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw systemError() }
        defer { Darwin.close(fd) }

        let components = url.path.split(separator: "/")
        guard !components.isEmpty else { throw WorkspaceMigrationError.invalidLocation }
        for (index, component) in components.enumerated() {
            let name = String(component)
            guard name != ".", name != ".." else { throw WorkspaceMigrationError.invalidLocation }
            let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
            var child = openat(fd, name, flags)
            if child < 0, errno == ENOENT, create, index == components.count - 1 {
                if mkdirat(fd, name, 0o700) != 0, errno != EEXIST { throw systemError() }
                child = openat(fd, name, flags)
            }
            if child < 0 {
                if errno == ENOENT { return nil }
                if errno == ELOOP || errno == ENOTDIR { throw WorkspaceMigrationError.invalidLocation }
                throw systemError()
            }
            Darwin.close(fd)
            fd = child
        }

        if locked {
            while flock(fd, LOCK_EX) != 0 {
                if errno != EINTR { throw systemError() }
            }
        }
        return try body(Self(descriptor: fd))
    }

    func requireLocalVolume() throws {
        var volume = statfs()
        guard fstatfs(descriptor, &volume) == 0 else { throw Self.systemError() }
        guard volume.f_flags & UInt32(MNT_LOCAL) != 0 else { throw WorkspaceMigrationError.invalidLocation }
    }

    /// Inspects a directory entry without opening the file or following a link.
    func containsRegularFile(_ name: String) -> Bool {
        var info = stat()
        return fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0
            && Self.isRegularFileWithOneLink(info)
    }

    func read(_ name: String, limit: Int) throws -> Data? {
        let fd = openat(descriptor, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if fd < 0 {
            if errno == ENOENT { return nil }
            if errno == ELOOP || errno == ENOTDIR { throw WorkspaceMigrationError.invalidLocation }
            throw Self.systemError()
        }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0 else { throw Self.systemError() }
        guard Self.isRegularFileWithOneLink(info) else {
            throw WorkspaceMigrationError.invalidLocation
        }
        guard info.st_size <= limit else { throw WorkspaceMigrationError.fileTooLarge }
        var bytes = Data()
        while let chunk = try handle.read(upToCount: min(1_048_576, limit + 1 - bytes.count)), !chunk.isEmpty {
            try Task.checkCancellation()
            bytes.append(chunk)
            guard bytes.count <= limit else { throw WorkspaceMigrationError.fileTooLarge }
        }
        var after = stat()
        guard fstat(fd, &after) == 0 else { throw Self.systemError() }
        guard bytes.count == info.st_size, after.st_size == info.st_size,
              after.st_mtimespec.tv_sec == info.st_mtimespec.tv_sec,
              after.st_mtimespec.tv_nsec == info.st_mtimespec.tv_nsec else {
            throw WorkspaceMigrationError.fileChanged
        }
        return bytes
    }

    private static func isRegularFileWithOneLink(_ info: stat) -> Bool {
        info.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG) && info.st_nlink == 1
    }

    func replace(_ name: String, with bytes: Data, beforeCommit: () throws -> Void = {}) throws {
        let temp = ".scribwave-write-\(UUID().uuidString)"
        let fd = openat(descriptor, temp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Self.systemError() }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer {
            try? handle.close()
            _ = unlinkat(descriptor, temp, 0)
        }
        try handle.write(contentsOf: bytes)
        try handle.synchronize()
        try beforeCommit()
        guard renameat(descriptor, temp, descriptor, name) == 0 else { throw Self.systemError() }
        _ = fsync(descriptor)
    }

    func remove(_ name: String) throws {
        guard unlinkat(descriptor, name, 0) == 0 else { throw Self.systemError() }
        _ = fsync(descriptor)
    }

    private static func systemError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}
