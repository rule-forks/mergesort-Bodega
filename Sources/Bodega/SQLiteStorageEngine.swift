public import Foundation
internal import SQLite_Handle
internal import SQLite_Handle_Error

public actor SQLiteStorageEngine: StorageEngine {
    private var database: Database

    private let directory: FileManager.Directory

    public init?(directory: FileManager.Directory, databaseFilename filename: String = "data") {
        self.directory = directory

        do {
            if !FileSystem.exists(at: directory.url) {
                try FileSystem.createDirectory(at: directory.url)
            }

            let databaseURL = directory.url.appendingPathComponent(filename).appendingPathExtension("sqlite3")

            var database = try Database(filename: SQLite.Handle.Filename(rawValue: databaseURL.absoluteString))
            try database.prepare()
            self.database = database
        } catch {
            return nil
        }
    }
}

extension SQLiteStorageEngine {
    fileprivate static func isValid(_ key: CacheKey) -> Bool {
        !key.stored.utf8.contains(0)
    }

    fileprivate static func placeholders(_ keys: [CacheKey]) -> String {
        Array(repeating: "?", count: keys.count).joined(separator: ", ")
    }

    fileprivate static func values(_ keys: [CacheKey]) -> [Database.Value] {
        keys.map({ .text($0.stored) })
    }

    fileprivate static func record(_ row: borrowing SQLite.Statement.Row) throws -> (key: CacheKey, data: Data) {
        (
            key: CacheKey(verbatim: try Database.text(row, at: .zero)),
            data: try Database.data(row, at: Ordinal(UInt(1)))
        )
    }
}

extension SQLiteStorageEngine {

    public func write(_ data: Data, key: CacheKey) throws {
        guard Self.isValid(key) else { throw KeyError.embeddedNUL }

        let updatedAt = Date()

        if try self.keyExists(key) {
            try self.database.run(
                #"UPDATE "data" SET "key" = ?, "value" = ?, "updatedAt" = ? WHERE ("key" = ?)"#,
                [.text(key.stored), .blob(data), self.database.value(updatedAt), .text(key.stored)]
            )
        } else {
            try self.database.run(
                #"INSERT INTO "data" ("key", "value", "updatedAt") VALUES (?, ?, ?)"#,
                [.text(key.stored), .blob(data), self.database.value(updatedAt)]
            )
        }
    }

    public func write(_ dataAndKeys: [(key: CacheKey, data: Data)]) throws {
        guard !dataAndKeys.isEmpty else { return }
        guard dataAndKeys.allSatisfy({ Self.isValid($0.key) }) else { throw KeyError.embeddedNUL }

        var values: [Database.Value] = []

        for item in dataAndKeys {
            values.append(contentsOf: [.text(item.key.stored), .blob(item.data), self.database.value(Date())])
        }

        let rows = Array(repeating: "(?, ?, ?)", count: dataAndKeys.count).joined(separator: ", ")

        try self.database.run(#"INSERT OR REPLACE INTO "data" ("key", "value", "updatedAt") VALUES \#(rows)"#, values)
    }

    public func read(key: CacheKey) throws -> Data? {
        guard Self.isValid(key) else { return nil }

        return try self.database.rows(
            #"SELECT "value" FROM "data" WHERE ("key" = ?) LIMIT 1"#,
            [.text(key.stored)],
            { try Database.data($0, at: .zero) }
        ).first
    }

    public func read(keys: [CacheKey]) async throws -> [Data] {
        guard keys.allSatisfy(Self.isValid) else { return [] }

        return try self.database.rows(
            #"SELECT "value" FROM "data" WHERE ("key" IN (\#(Self.placeholders(keys)))) LIMIT \#(keys.count)"#,
            Self.values(keys),
            { try Database.data($0, at: .zero) }
        )
    }

    public func readDataAndKeys(keys: [CacheKey]) throws -> [(key: CacheKey, data: Data)] {
        guard keys.allSatisfy(Self.isValid) else { return [] }

        return try self.database.rows(
            #"SELECT "key", "value" FROM "data" WHERE ("key" IN (\#(Self.placeholders(keys)))) LIMIT \#(keys.count)"#,
            Self.values(keys),
            Self.record
        )
    }

    public func readAllData() async throws -> [Data] {
        try self.database.rows(#"SELECT "value" FROM "data""#, [], { try Database.data($0, at: .zero) })
    }

    public func readAllDataAndKeys() async throws -> [(key: CacheKey, data: Data)] {
        try self.database.rows(#"SELECT "key", "value" FROM "data""#, [], Self.record)
    }

    public func remove(key: CacheKey) throws {
        guard Self.isValid(key) else { throw KeyError.embeddedNUL }

        try self.database.run(#"DELETE FROM "data" WHERE ("key" = ?)"#, [.text(key.stored)])
    }

    public func remove(keys: [CacheKey]) throws {
        guard !keys.isEmpty else { return }
        guard keys.allSatisfy(Self.isValid) else { throw KeyError.embeddedNUL }

        try self.database.run(#"DELETE FROM "data" WHERE ("key" IN (\#(Self.placeholders(keys))))"#, Self.values(keys))
    }

    public func removeAllData() throws {
        try self.database.run(#"DELETE FROM "data""#)

        do {
            try self.database.run("VACUUM")
        } catch {
        }
    }

    public func keyExists(_ key: CacheKey) throws -> Bool {
        guard Self.isValid(key) else { return false }

        return try !self.database.rows(
            #"SELECT "key" FROM "data" WHERE ("key" = ?) LIMIT 1"#,
            [.text(key.stored)],
            { _ in () }
        ).isEmpty
    }

    public func keysExist(_ keys: [CacheKey]) async throws -> [CacheKey] {
        guard keys.allSatisfy(Self.isValid) else { return [] }

        return try self.database.rows(
            #"SELECT "key" FROM "data" WHERE ("key" IN (\#(Self.placeholders(keys))))"#,
            Self.values(keys),
            { CacheKey(verbatim: try Database.text($0, at: .zero)) }
        )
    }

    public func keyCount() async throws -> Int {
        let counts = try self.database.rows(
            #"SELECT count(DISTINCT "key") FROM "data""#,
            [],
            { Int(try $0.integer(at: .zero)) }
        )

        return counts.first ?? 0
    }

    public func allKeys() throws -> [CacheKey] {
        try self.database.rows(
            #"SELECT "key" FROM "data""#,
            [],
            { CacheKey(verbatim: try Database.text($0, at: .zero)) }
        )
    }

    public func createdAt(key: CacheKey) throws -> Date? {
        guard Self.isValid(key) else { return nil }

        return try self.database.date(#"SELECT "createdAt" FROM "data" WHERE ("key" = ?) LIMIT 1"#, key.stored)
    }

    public func updatedAt(key: CacheKey) throws -> Date? {
        guard Self.isValid(key) else { return nil }

        return try self.database.date(#"SELECT "updatedAt" FROM "data" WHERE ("key" = ?) LIMIT 1"#, key.stored)
    }
}

extension StorageEngine {
    nonisolated func batchKeyError(for keys: [CacheKey]) -> SQLiteStorageEngine.KeyError? {
        guard self is SQLiteStorageEngine else { return nil }

        return keys.allSatisfy(SQLiteStorageEngine.isValid) ? nil : .embeddedNUL
    }
}
