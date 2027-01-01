public import Foundation
internal import JSON
internal import JSON_Foundation_Integration

public actor ObjectStorage<Object: Codable> {
    private let storage: any StorageEngine

    public init(storage: any StorageEngine) {
        self.storage = storage
    }
}

extension ObjectStorage {

    public func store(_ object: Object, forKey key: CacheKey) async throws {
        let data = try JSON.Foundation.encode(object)

        try await self.storage.write(data, key: key)
    }

    public func store(_ objectsAndKeys: [(key: CacheKey, object: Object)]) async throws {
        let dataAndKeys = try objectsAndKeys.map({ try ($0.key, JSON.Foundation.encode($0.object)) })

        try await self.storage.write(dataAndKeys)
    }

    public func object(forKey key: CacheKey) async throws -> Object? {
        guard let data = try await self.storage.read(key: key) else { return nil }

        return try JSON.Foundation.decode(Object.self, from: data)
    }

    public func objects(forKeys keys: [CacheKey]) async throws -> [Object] {
        let dataItems = try await self.storage.read(keys: keys)

        return try dataItems.map({ try JSON.Foundation.decode(Object.self, from: $0) })
    }

    public func objectsAndKeys(keys: [CacheKey]) async throws -> [(key: CacheKey, object: Object)] {
        guard self.storage.batchKeyError(for: keys) == nil else { return [] }

        var objectsAndKeys: [(key: CacheKey, object: Object)] = []

        for key in keys {
            if let object = try await self.object(forKey: key) {
                objectsAndKeys.append((key, object))
            }
        }

        return objectsAndKeys
    }

    public func allObjects() async throws -> [Object] {
        let dataItems = try await self.storage.readAllData()

        return try dataItems.map({ try JSON.Foundation.decode(Object.self, from: $0) })
    }

    public func allObjectsAndKeys() async throws -> [(key: CacheKey, object: Object)] {
        let records = try await self.storage.readAllDataAndKeys()

        return try records.map({ record in
            (key: record.key, object: try JSON.Foundation.decode(Object.self, from: record.data))
        })
    }

    public func removeObject(forKey key: CacheKey) async throws {
        try await self.storage.remove(key: key)
    }

    public func removeObject(forKeys keys: [CacheKey]) async throws {
        if let error = self.storage.batchKeyError(for: keys) {
            throw error
        }

        for key in keys {
            try await self.storage.remove(key: key)
        }
    }

    public func removeAllObjects() async throws {
        try await self.storage.removeAllData()
    }

    public func keyCount() async throws -> Int {
        return try await self.storage.keyCount()
    }

    public func allKeys() async throws -> [CacheKey] {
        return try await self.storage.allKeys()
    }

    public func createdAt(forKey key: CacheKey) async throws -> Date? {
        return try await self.storage.createdAt(key: key)
    }

    public func updatedAt(forKey key: CacheKey) async throws -> Date? {
        return try await self.storage.updatedAt(key: key)
    }
}
