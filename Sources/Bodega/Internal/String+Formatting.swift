internal import Byte
internal import Foundation
internal import IETF_RFC_1321

extension String {
    var md5: String {
        IETF.RFC.`1321`.MD5.digest([Byte](utf8: self)).hex
    }

    var uuidFormatted: String? {
        guard self.count == 32 else { return nil }

        var string = self.uppercased()
        var index = string.index(string.startIndex, offsetBy: 8)
        for _ in 0..<4 {
            string.insert("-", at: index)
            index = string.index(index, offsetBy: 5)
        }

        return string
    }
}
