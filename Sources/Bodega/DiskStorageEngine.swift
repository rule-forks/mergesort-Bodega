public import Foundation

public actor DiskStorageEngine: StorageEngine {
    private let directory: FileManager.Directory

    public init(directory: FileManager.Directory) {
        self.directory = directory
    }
}

extension DiskStorageEngine {
    fileprivate func concatenatedPath(key: CacheKey) -> URL {
        return self.directory.url.appendingPathComponent(key.value)
    }
}

extension DiskStorageEngine {

    public func write(_ data: Data, key: CacheKey) throws {
        let fileURL = self.concatenatedPath(key: key)
        let folderURL = fileURL.deletingLastPathComponent()

        if !FileSystem.exists(at: folderURL) {
            try FileSystem.createDirectory(at: folderURL)
        }

        try FileSystem.write(data, to: fileURL)
    }

    public func write(_ dataAndKeys: [(key: CacheKey, data: Data)]) throws {
        for dataAndKey in dataAndKeys {
            try self.write(dataAndKey.data, key: dataAndKey.key)
        }
    }

    public func read(key: CacheKey) throws -> Data? {
        try FileSystem.read(at: self.concatenatedPath(key: key))
    }

    public func readDataAndKeys(keys: [CacheKey]) async throws -> [(key: CacheKey, data: Data)] {
        var dataAndKeys: [(key: CacheKey, data: Data)] = []

        for key in keys {
            if let data = try self.read(key: key) {
                dataAndKeys.append((key, data))
            }
        }

        return dataAndKeys
    }

    public func readAllData() async throws -> [Data] {
        let allKeys = try self.allKeys()

        return try await self.read(keys: allKeys)
    }

    public func readAllDataAndKeys() async throws -> [(key: CacheKey, data: Data)] {
        let allKeys = try self.allKeys()

        return try await self.readDataAndKeys(keys: allKeys)
    }

    public func remove(key: CacheKey) throws {
        try FileSystem.remove(at: self.concatenatedPath(key: key))
    }

    public func removeAllData() throws {
        try FileSystem.remove(at: self.directory.url)
    }

    public func keyExists(_ key: CacheKey) throws -> Bool {
        try FileSystem.isFile(at: self.concatenatedPath(key: key))
    }

    public func keyCount() throws -> Int {
        return try self.allKeys().count
    }

    public func allKeys() throws -> [CacheKey] {
        try FileSystem.files(in: self.directory.url).map(CacheKey.init(verbatim:))
    }

    public func createdAt(key: CacheKey) throws -> Date? {
        try FileSystem.creationDate(at: self.concatenatedPath(key: key))
    }

    public func updatedAt(key: CacheKey) throws -> Date? {
        try FileSystem.modificationDate(at: self.concatenatedPath(key: key))
    }

    public func lastAccessed(key: CacheKey) throws -> Date? {
        try FileSystem.accessDate(at: self.concatenatedPath(key: key))
    }
}
