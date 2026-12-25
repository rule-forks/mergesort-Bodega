public import Foundation

public struct CacheKey: Codable, Equatable, Hashable, Sendable {
    public let value: String

    internal let rawValue: String

    public init(url: URL) {
        self.rawValue = url.absoluteString

        let md5HashedURLString = Self.sanitizedURLString(url).md5
        self.value = md5HashedURLString.uuidFormatted ?? md5HashedURLString
    }

    public init(_ value: String) {
        self.rawValue = value
        self.value = value.md5.uuidFormatted ?? value.md5
    }

    public init(verbatim value: String) {
        self.rawValue = value
        self.value = value
    }
}

extension CacheKey {
    fileprivate static func sanitizedURLString(_ url: URL) -> String {
        var urlComponents = URLComponents(string: url.absoluteString)

        urlComponents?.scheme = nil

        guard let url = urlComponents?.url else { return url.absoluteString }

        var normalizedURLString = url.absoluteString

        if normalizedURLString.hasPrefix("//") {
            normalizedURLString = String(normalizedURLString.dropFirst("//".count))
        }

        if normalizedURLString.hasSuffix("/") {
            normalizedURLString = String(normalizedURLString.dropLast("/".count))
        }

        normalizedURLString =
            normalizedURLString
            .replacingOccurrences(of: "www.", with: "")

        return normalizedURLString
    }
}

extension CacheKey {

    internal var stored: String { self.rawValue }
}
