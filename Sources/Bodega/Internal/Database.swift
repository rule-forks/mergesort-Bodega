internal import Foundation
internal import SQLite_Handle
internal import SQLite_Handle_Error

struct Database: ~Copyable {
    enum Value {
        case text(String)
        case blob(Data)
    }

    private var handle: SQLite.Handle
    private let dates: DateFormatter

    init(filename: SQLite.Handle.Filename) throws {
        self.handle = try SQLite.Handle(
            filename: filename,
            options: [.readwrite, .create, .fullmutex, .uri]
        )

        let dates = DateFormatter()
        dates.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        dates.locale = Locale(identifier: "en_US_POSIX")
        dates.timeZone = TimeZone(secondsFromGMT: 0)
        self.dates = dates
    }

    mutating func prepare() throws {
        try self.run("PRAGMA busy_timeout = 3000")

        let made = self.dates.string(from: Date())
        try self.run(
            """
            CREATE TABLE IF NOT EXISTS "data" ("key" TEXT PRIMARY KEY NOT NULL, "value" BLOB NOT NULL, \
            "createdAt" TEXT NOT NULL DEFAULT ('\(made)'), "updatedAt" TEXT NOT NULL DEFAULT ('\(made)'))
            """
        )
    }

    func value(_ date: Date) -> Value {
        .text(self.dates.string(from: date))
    }

    mutating func run(_ sql: String, _ values: [Value] = []) throws {
        _ = try self.rows(sql, values, { _ in () })
    }

    mutating func rows<Element>(
        _ sql: String,
        _ values: [Value],
        _ read: (borrowing SQLite.Statement.Row) throws -> Element
    ) throws -> [Element] {
        var rest = Substring(sql)

        guard var statement = try self.handle.prepare(&rest) else { return [] }

        var position = Ordinal(UInt(1))

        for value in values {
            switch value {
            case .text(let text): try statement.bind(text: text, at: position)
            case .blob(let data): try statement.bind(blob: [UInt8](data).span.bytes, at: position)
            }

            position = position.successor.saturating()
        }

        var elements: [Element] = []

        while let row = try statement.step() {
            elements.append(try read(row))
        }

        return elements
    }

    mutating func date(_ sql: String, _ key: String) throws -> Date? {
        let texts = try self.rows(sql, [.text(key)], { try Self.text($0, at: .zero) })

        guard let text = texts.first else { return nil }
        guard let date = self.dates.date(from: text) else {
            throw SQLite.Error(extendedCode: .mismatch, message: "\(text) is not a date")
        }

        return date
    }

    static func text(_ row: borrowing SQLite.Statement.Row, at index: Ordinal) throws -> String {
        guard try row.kind(at: index) == .text, let text = try row.text(at: index) else {
            throw SQLite.Error(extendedCode: .mismatch, message: "column \(index) holds no text")
        }

        return String(copying: text)
    }

    static func data(_ row: borrowing SQLite.Statement.Row, at index: Ordinal) throws -> Data {
        guard try row.kind(at: index) == .blob, let blob = try row.blob(at: index) else {
            throw SQLite.Error(extendedCode: .mismatch, message: "column \(index) holds no bytes")
        }

        return blob.withUnsafeBytes { unsafe Data($0) }
    }
}
