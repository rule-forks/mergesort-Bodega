import Bodega
import Foundation
import Testing

/// Names that a file system takes and that a path type may not: the original writes each of them.
struct NameTests {
    @Test(arguments: ["a\nb", "tab\t", "\\", "\\ b\n#", "key\\", "é🏪", String(repeating: "n", count: 255)])
    func diskKeepsAFileUnderAnyName(name: String) async throws {
        let directory = FileManager.Directory.temporary(appendingPath: "Names-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory.url) }

        let storage = DiskStorageEngine(directory: directory)
        let key = CacheKey(verbatim: name)
        let bytes = Data("saved".utf8)

        try await storage.write(bytes, key: key)
        try await storage.write(bytes, key: key)
        let saved = try await storage.read(key: key)
        let keys = try await storage.allKeys()

        #expect(saved == bytes)
        #expect(keys.map(\.value) == [name])
    }
}
