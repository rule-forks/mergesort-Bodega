import Bodega
import Foundation

// One input is a list of steps on one empty storage engine. Each operation runs them and writes what every step gave.
// Times are written as how they stand to the times before them, and a refusal as the word alone.

struct Item: Codable, Equatable {
    var text: String
    var number: Double?
    var date: Date
    var bytes: Data
    var link: URL?
    var list: [Int]
}

enum Step {
    case write(Int, Int)
    case writeMany([Int], Int)
    case read(Int)
    case readMany([Int])
    case readPairs([Int])
    case readAll
    case readAllPairs
    case remove(Int)
    case removeMany([Int])
    case removeAll
    case exists(Int)
    case existMany([Int])
    case count
    case keys
    case times(Int)
}

struct Input {
    var keys: [String]
    var steps: [Step]
    var items: [Item]
}

/// Names of one path component and names that hold a slash. None is `.` or `..`, which would leave the directory.
let pieces = ["a", "b", "key", "Key", " ", "é", "e\u{301}", "🏪", "%20", "?", "#", ":", "'", "\"", "\\", ".h", "-", "\n", "0"]

func makeKey(_ random: inout Random) -> String {
    if random.chance(4) { return "" }
    if random.chance(2) { return String(repeating: "k", count: random.number(250...300)) }

    var key = ""

    for _ in 0..<random.number(1...5) {
        key += random.pick(pieces)
    }

    if random.chance(4) { key += "/inner" }

    return key == "." || key == ".." ? "dot" : key
}

func makeStep(_ random: inout Random) -> Step {
    let one = random.number(0...5)
    let many = (0..<random.number(0...4)).map { _ in random.number(0...5) }
    let value = random.number(0...3)

    switch random.number(0...15) {
    case 0, 1, 2: return .write(one, value)
    case 3: return .writeMany(many, value)
    case 4: return .read(one)
    case 5: return .readMany(many)
    case 6: return .readPairs(many)
    case 7: return random.chance(50) ? .readAll : .readAllPairs
    case 8: return .remove(one)
    case 9: return .removeMany(many)
    case 10: return random.chance(30) ? .removeAll : .count
    case 11: return .exists(one)
    case 12: return .existMany(many)
    case 13: return .keys
    default: return .times(one)
    }
}

func makeItem(_ random: inout Random) -> Item {
    Item(
        text: makeKey(&random),
        number: random.chance(50) ? Double(random.number(-1000...1000)) / 7 : nil,
        date: Date(timeIntervalSinceReferenceDate: Double(random.number(-1_000_000_000...1_000_000_000)) / 1000),
        bytes: Data((0..<random.number(0...8)).map { _ in UInt8(random.number(0...255)) }),
        link: random.chance(50) ? URL(string: "https://www.example.com/\(random.number(0...9))/") : nil,
        list: (0..<random.number(0...3)).map { _ in random.number(-5...5) }
    )
}

func text(_ data: Data) -> String { data.map { String($0) }.joined(separator: ".") }
func text(_ keys: [CacheKey]) -> String { keys.map { $0.value.debugDescription }.joined(separator: ",") }

/// Runs the steps and writes what each gave. `ordered` says that the engine is the database, which states the order
/// of what it gives.
func run(_ input: Input, ordered: Bool, on engine: any StorageEngine) async -> String {
    let keys = input.keys.map { CacheKey(verbatim: $0) }
    var lines: [String] = []
    var created: [Date] = []
    var updated: [Int: Date] = [:]

    func pairs(_ found: [(key: CacheKey, data: Data)]) -> String {
        let lines = found.map { "\($0.key.value.debugDescription)=\(text($0.data))" }
        return (ordered ? lines : lines.sorted()).joined(separator: ",")
    }
    func list(_ found: [Data]) -> String {
        let lines = found.map { text($0) }
        return (ordered ? lines : lines.sorted()).joined(separator: ",")
    }
    func names(_ found: [CacheKey]) -> String {
        let lines = found.map { $0.value.debugDescription }
        return (ordered ? lines : lines.sorted()).joined(separator: ",")
    }

    for step in input.steps {
        do {
            switch step {
            case .write(let key, let value):
                try await engine.write(Data((0..<value).map { UInt8($0 + key) }), key: keys[key])
                lines.append("wrote")
            case .writeMany(let many, let value):
                try await engine.write(many.map { (key: keys[$0], data: Data([UInt8($0), UInt8(value)])) })
                lines.append("wrote many")
            case .read(let key): lines.append(try await engine.read(key: keys[key]).map { text($0) } ?? "nil")
            case .readMany(let many): lines.append(list(try await engine.read(keys: many.map { keys[$0] })))
            case .readPairs(let many): lines.append(pairs(try await engine.readDataAndKeys(keys: many.map { keys[$0] })))
            case .readAll: lines.append(list(try await engine.readAllData()))
            case .readAllPairs: lines.append(pairs(try await engine.readAllDataAndKeys()))
            case .remove(let key):
                try await engine.remove(key: keys[key])
                lines.append("removed")
            case .removeMany(let many):
                try await engine.remove(keys: many.map { keys[$0] })
                lines.append("removed many")
            case .removeAll:
                try await engine.removeAllData()
                lines.append("removed all")
            case .exists(let key): lines.append(String(try await engine.keyExists(keys[key])))
            case .existMany(let many): lines.append(names(try await engine.keysExist(many.map { keys[$0] })))
            case .count: lines.append(String(try await engine.keyCount()))
            case .keys: lines.append(names(try await engine.allKeys()))
            case .times(let key):
                // A file's times move in steps of the file system's clock.
                try await Task.sleep(nanoseconds: 5_000_000)
                let made = try await engine.createdAt(key: keys[key])
                let changed = try await engine.updatedAt(key: keys[key])
                var line = "made \(made != nil) changed \(changed != nil)"
                if let made, let changed {
                    line += " made<=changed \(made <= changed)"
                    // A database states one moment for every row. Two files made in one tick of the clock may share one.
                    if ordered { line += " made before \(created.contains(made))" }
                    created.append(made)
                    // Two keys written in one tick of the clock may share a moment, so keys are not compared.
                    line += " changed no earlier \(updated[key].map { changed >= $0 } ?? true)"
                    updated[key] = changed
                }
                lines.append(line)
            }
        } catch {
            lines.append("threw")
        }
    }

    return lines.joined(separator: "\n")
}

func scratch<Result: Sendable>(_ body: (FileManager.Directory) async throws -> Result) async rethrows -> Result {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("same-input-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: url) }
    return try await body(FileManager.Directory(url: url))
}

Same(
    make: { random in
        Input(
            keys: (0..<6).map { _ in makeKey(&random) },
            steps: (0..<random.number(1...16)).map { _ in makeStep(&random) },
            items: (0..<random.number(1...4)).map { _ in makeItem(&random) }
        )
    },
    show: { input in
        "keys \(input.keys.map(\.debugDescription))\nsteps \(input.steps)\nitems \(input.items)"
    },
    causes: [],
    operations: [
        ("sqlite", { input in
            try waited {
                await scratch { directory in
                    guard let engine = SQLiteStorageEngine(directory: directory) else { return "no engine" }
                    return await run(input, ordered: true, on: engine)
                }
            }
        }),
        ("disk", { input in
            try waited {
                await scratch { directory in
                    await run(input, ordered: false, on: DiskStorageEngine(directory: directory))
                }
            }
        }),
        ("objects", { input in
            try waited {
                await scratch { directory in
                    var lines: [String] = []
                    let storage = ObjectStorage<Item>(storage: DiskStorageEngine(directory: directory))
                    do {
                        try await storage.store(input.items.enumerated().map { (key: CacheKey("\($0.offset)"), object: $0.element) })
                        let keys = input.items.indices.map { CacheKey("\($0)") }
                        lines.append("\(try await storage.objects(forKeys: keys))")
                        lines.append("\(try await storage.objectsAndKeys(keys: keys).map { "\($0.key.value) \($0.object)" })")
                        lines.append("\(try await storage.allObjects().map { "\($0)" }.sorted())")
                        try await storage.removeObject(forKey: CacheKey("0"))
                        lines.append("\(try await storage.object(forKey: CacheKey("0")) as Item?) \(try await storage.keyCount())")
                    } catch {
                        lines.append("threw")
                    }
                    return lines.joined(separator: "\n")
                }
            }
        }),
        ("cache key", { input in
            var lines: [String] = []
            for key in input.keys {
                lines.append(CacheKey(key).value)
                lines.append(CacheKey(verbatim: key).value)
                let link = "https://www.\(key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "x").org/www./"
                if let url = URL(string: link) { lines.append(CacheKey(url: url).value) }
                if let url = URL(string: key) { lines.append(CacheKey(url: url).value) }
            }
            return lines.joined(separator: "\n")
        }),
        ("directories", { input in
            var lines: [String] = []
            for key in input.keys where !key.isEmpty {
                lines.append(FileManager.Directory.documents(appendingPath: key).url.absoluteString)
                lines.append(FileManager.Directory.caches(appendingPath: key).url.absoluteString)
                lines.append(FileManager.Directory.temporary(appendingPath: key).url.absoluteString)
                lines.append(FileManager.Directory.defaultStorageDirectory(appendingPath: key).url.absoluteString)
            }
            return lines.joined(separator: "\n")
        }),
    ]
).run()
