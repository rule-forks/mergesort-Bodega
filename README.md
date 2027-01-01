# mergesort-Bodega

A fork of [mergesort/Bodega](https://github.com/mergesort/Bodega) 3.0.1: its API over rule.codes' packages. Not affiliated with mergesort.

The original is the work of mergesort, under the MIT licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-MIT`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of [Bodega](https://github.com/mergesort/Bodega) 3.0.1 over rule.codes' packages, without SQLite.swift and Swift Crypto. What Bodega is and how to use it: [its README](https://github.com/mergesort/Bodega/blob/3.0.1/README.md).

| Bodega's name | What gives it here |
|---|---|
| `SQLiteStorageEngine` | the SQLite handle of [sqlite](https://github.com/rule-codes/sqlite). The table, the statements and the text of a date are the original's, so a database it wrote is read and written as before |
| `DiskStorageEngine` | [file-system](https://github.com/rule-codes/file-system). One file for each key, under the same name, so a folder it wrote is read and written as before |
| `CacheKey`'s hash | [ietf-rfc-1321](https://github.com/rule-codes/ietf-rfc-1321) (MD5) |
| `FileManager.Directory` | the standard folders of [kernel](https://github.com/rule-codes/kernel) |
| `ObjectStorage` | Bodega's code, which encodes and decodes with [json](https://github.com/rule-codes/json) what Foundation's `JSONEncoder` and `JSONDecoder` write and read |
| `StorageEngine` | Bodega's code |

## Swapping it in

Code that is written against Bodega builds against this package when its manifest changes the lines below. The module is still `Bodega`.

```swift
// Bodega's package
.package(url: "https://github.com/mergesort/Bodega.git", from: "3.0.1")
.product(name: "Bodega", package: "Bodega")

// This fork
.package(url: "https://github.com/rule-forks/mergesort-Bodega", branch: "main")
.product(name: "Bodega", package: "mergesort-Bodega")
```

The manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. A target that takes Bodega by the name `"Bodega"` alone also changes to `.product(…)` as above.

Where another dependency still takes the original, the root package also sets a mirror, with the original's URL exactly as that dependency writes it, `.git` included:

```sh
swift package config set-mirror --original https://github.com/mergesort/Bodega.git --mirror https://github.com/rule-forks/mergesort-Bodega
```

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. No rule.codes package depends on this one.

**A package that also takes SQLite.swift cannot take this fork.** SQLite.swift and rule.codes' sqlite each declare a target named `SQLite`, and SwiftPM holds no graph with both.

## Errors and platforms

An error that a failed read or write throws is of another type than Bodega's: `SQLite.Error` of rule.codes' sqlite in place of SQLite.swift's `Result`, and for a file a `CocoaError` whose code may be a general one (`fileReadUnknown`, `fileWriteUnknown`). An object that cannot be encoded or decoded throws `EncodingError` or `DecodingError` as before, with other descriptions. The JSON that `ObjectStorage` writes keeps the members of an object in the order they were coded in.

Linux: the original does not build there, so nothing is proven for Linux.

## What differs from Bodega 3.0.1

- compile `Tests/BodegaTests/StorageReadFailureTests.swift`: the file opens the database with SQLite.swift, which cannot stand in one package graph with rule.codes' sqlite. Its five tests stand in `Tests/Bodega Fork Tests`, with the database opened by rule.codes' handle and each expectation kept; the row count above SQLite's parameter limit is a fixed 250,001.

## Notice

The names, tests and code of Bodega are Joe Fabisevich's, under the MIT licence in `LICENSE-MIT`. Each file that comes from Bodega keeps its notice.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the MIT licence (`LICENSE-MIT`).
