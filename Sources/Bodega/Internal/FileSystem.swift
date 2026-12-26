internal import Byte
internal import File_System
internal import Foundation
internal import Kernel

enum FileSystem {}

extension FileSystem {
    static func path(of url: URL) throws -> File.Path {
        let bytes = Array(url.path.utf8)

        guard !bytes.isEmpty, !bytes.contains(0) else {
            throw CocoaError(.fileReadInvalidFileName, userInfo: [NSFilePathErrorKey: url.path])
        }

        return unsafe File.Path(count: Cardinal(UInt(bytes.count))) { base in
            for (index, byte) in bytes.enumerated() {
                unsafe base[index] = File.Path.Char(byte)
            }
        }
    }

    static func info(at url: URL, links: File.System.Link.Resolution = .followed) throws -> File.System.Metadata.Info? {
        let path = try self.path(of: url)

        do throws(Kernel.File.Stats.Error) {
            return try File.System.Stat.info(at: path, links: links)
        } catch {
            if case .platform(let platform) = error {
                if platform.code.posix == ENOENT { return nil }
                throw self.readFailure(url, platform.code.posix, error)
            }
            throw self.readFailure(url, nil, error)
        }
    }

    static func isFile(at url: URL) throws -> Bool {
        guard let info = try self.info(at: url, links: .unfollowed) else { return false }

        return info.type != .directory
    }

    static func modificationDate(at url: URL) throws -> Date? {
        try self.info(at: url, links: .unfollowed).map({ Date($0.times.modification) })
    }

    static func accessDate(at url: URL) throws -> Date? {
        try self.info(at: url, links: .unfollowed).map({ Date($0.times.access) })
    }

    static func creationDate(at url: URL) throws -> Date? {
        guard try self.info(at: url, links: .unfollowed) != nil else { return nil }

        let path = try self.path(of: url)

        do throws(Kernel.File.Stats.Error) {
            return try File.System.Stat.creation(at: path, links: .unfollowed).map({ Date($0) })
        } catch {
            throw self.readFailure(url, nil, error)
        }
    }

    static func exists(at url: URL) -> Bool {
        do {
            return try self.info(at: url) != nil
        } catch {
            return false
        }
    }

    static func createDirectory(at url: URL) throws {
        let path = try self.path(of: url)

        do throws(File.System.Create.Directory.Error) {
            try File.System.Create.Directory.create(at: path, intermediates: .created)
        } catch {
            throw self.writeFailure(url, error)
        }
    }

    static func write(_ data: Data, to url: URL) throws {
        let path = try self.path(of: url)
        let bytes = [Byte](bitPatterns: data)

        do throws(File.System.Write.Atomic.Error) {
            try File.System.Write.Atomic.write(bytes.span, to: path, options: .init(durability: .dataOnly))
        } catch {
            throw self.writeFailure(url, error)
        }
    }

    static func read(at url: URL) throws -> Data? {
        let path = try self.path(of: url)

        do throws(File.System.Read.Full.Error) {
            return Data(try File.System.Read.Full.bytes(at: path).map(\.bitPattern))
        } catch {
            if case .open(let open) = error, open.code.posix == ENOENT { return nil }
            throw self.readFailure(url, nil, error)
        }
    }

    static func remove(at url: URL) throws {
        guard try self.info(at: url, links: .unfollowed) != nil else { return }

        let path = try self.path(of: url)

        do throws(File.System.Delete.Error) {
            try File.System.Delete.delete(at: path, contents: .deleted)
        } catch  where error.isNotFound {
            return
        } catch {
            throw self.writeFailure(url, error)
        }
    }

    static func files(in url: URL) throws -> [String] {
        guard let info = try self.info(at: url) else { return [] }
        guard info.type == .directory else { throw CocoaError(.fileReadUnknown, userInfo: [NSFilePathErrorKey: url.path]) }

        let path = try self.path(of: url)

        do {
            return try File.Directory.Contents.list(at: File.Directory(path))
                .filter({ $0.type != .directory })
                .map({ Swift.String(lossy: $0.name) })
        } catch {
            throw self.readFailure(url, nil, error)
        }
    }

    private static func readFailure(_ url: URL, _ code: Int32?, _ error: any Swift.Error) -> CocoaError {
        CocoaError(
            code == EACCES || code == EPERM ? .fileReadNoPermission : .fileReadUnknown,
            userInfo: [NSFilePathErrorKey: url.path, NSUnderlyingErrorKey: error]
        )
    }

    private static func writeFailure(_ url: URL, _ error: any Swift.Error) -> CocoaError {
        CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path, NSUnderlyingErrorKey: error])
    }
}

extension Date {
    init(_ instant: Time.Instant) {
        self.init(
            timeIntervalSinceReferenceDate: Double(instant.seconds) - Date.timeIntervalBetween1970AndReferenceDate
                + 1.0e-9 * Double(instant.nanoseconds)
        )
    }
}
