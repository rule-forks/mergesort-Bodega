import Bodega
import Foundation
import Testing

/// Engines over one folder that empty it at the same time: a file or a folder the other removed is removed.
struct RemovalTests {
    @Test func enginesOverOneFolderEmptyItTogether() async throws {
        let directory = FileManager.Directory.temporary(appendingPath: "Removal-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory.url) }

        for _ in 0..<20 {
            let storage = DiskStorageEngine(directory: directory)
            try await storage.write((0..<50).map({ (key: CacheKey(verbatim: "\($0)"), data: Data()) }))

            try await withThrowingTaskGroup(of: Void.self) { group in
                for _ in 0..<4 {
                    group.addTask { try await DiskStorageEngine(directory: directory).removeAllData() }
                }
                try await group.waitForAll()
            }

            let count = try await storage.keyCount()
            #expect(count == 0)
        }
    }
}
