public import Foundation

public protocol StorageEngine: Actor {
    func write(_ data: Data, key: CacheKey) async throws
    func write(_ dataAndKeys: [(key: CacheKey, data: Data)]) async throws

    func read(key: CacheKey) async throws -> Data?
    func read(keys: [CacheKey]) async throws -> [Data]
    func readDataAndKeys(keys: [CacheKey]) async throws -> [(key: CacheKey, data: Data)]
    func readAllData() async throws -> [Data]
    func readAllDataAndKeys() async throws -> [(key: CacheKey, data: Data)]

    func remove(key: CacheKey) async throws
    func remove(keys: [CacheKey]) async throws
    func removeAllData() async throws

    func keyExists(_ key: CacheKey) async throws -> Bool
    func keysExist(_ keys: [CacheKey]) async throws -> [CacheKey]
    func keyCount() async throws -> Int
    func allKeys() async throws -> [CacheKey]

    func createdAt(key: CacheKey) async throws -> Date?
    func updatedAt(key: CacheKey) async throws -> Date?
}

extension StorageEngine {
    public func read(keys: [CacheKey]) async throws -> [Data] {
        var dataItems: [Data] = []

        for key in keys {
            if let data = try await self.read(key: key) {
                dataItems.append(data)
            }
        }

        return dataItems
    }

    public func remove(keys: [CacheKey]) async throws {
        if let error = self.batchKeyError(for: keys) {
            throw error
        }

        for key in keys {
            try await self.remove(key: key)
        }
    }

    public func readAllData() async throws -> [Data] {
        let allKeys = try await self.allKeys()

        return try await self.read(keys: allKeys)
    }

    public func readAllDataAndKeys() async throws -> [(key: CacheKey, data: Data)] {
        let allKeys = try await self.allKeys()

        return try await self.readDataAndKeys(keys: allKeys)
    }

    public func keysExist(_ keys: [CacheKey]) async throws -> [CacheKey] {
        let allKeys = try await self.allKeys()

        let keySet = Set(allKeys)

        return keys.filter({ keySet.contains($0) })
    }

    public func keyCount() async throws -> Int {
        return try await self.allKeys().count
    }
}
