public import Foundation
internal import Kernel

extension FileManager {
    public struct Directory: Sendable {
        public let url: URL

        public init(url: URL) {
            self.url = url
        }
    }
}

extension FileManager.Directory {
    public static func defaultStorageDirectory(appendingPath pathComponent: String) -> Self {
        #if os(macOS)
            .applicationSupport(appendingPath: pathComponent)
        #else
            .documents(appendingPath: pathComponent)
        #endif
    }

    public static func documents(appendingPath pathComponent: String) -> Self {
        self.init(folder: .documents, appendingPath: pathComponent)
    }

    public static func caches(appendingPath pathComponent: String) -> Self {
        self.init(folder: .caches, appendingPath: pathComponent)
    }

    public static func temporary(appendingPath pathComponent: String) -> Self {
        self.init(folder: .temporary, appendingPath: pathComponent)
    }

    #if canImport(Darwin)
        public static func sharedContainer(forAppGroupIdentifier identifier: String, appendingPath pathComponent: String) -> Self {
            guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
                preconditionFailure("the app has no entitlement for the group \(identifier)")
            }

            return self.init(url: container.appendingPathComponent(pathComponent))
        }
    #endif

    #if os(macOS)
        public static func applicationSupport(appendingPath pathComponent: String) -> Self {
            self.init(folder: .data, appendingPath: pathComponent)
        }
    #endif
}

extension FileManager.Directory {
    fileprivate init(folder: Kernel.Folder, appendingPath pathComponent: String) {
        let url: URL

        if let path = folder.path {
            url = URL(fileURLWithPath: path.description, isDirectory: true)
        } else {
            guard let home = Kernel.Folder.home.path else {
                preconditionFailure("the system names no home folder")
            }

            url = URL(fileURLWithPath: home.description, isDirectory: true).appending(path: "Documents", directoryHint: .isDirectory)
        }

        self.init(url: url.appending(path: pathComponent))
    }
}
