import Foundation

/// A release version, `X.Y.Z` (the form `MARKETING_VERSION` and the release tags use).
struct AppVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    let major: Int
    let minor: Int
    let patch: Int

    /// Reads `1.2.3`, `v1.2.3` or the same with surrounding spaces. Anything else is nil, so a
    /// tag that is not a version never counts as a newer one.
    init?(_ text: String) {
        var text = text.trimmed
        if text.hasPrefix("v") || text.hasPrefix("V") { text.removeFirst() }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Self.number(String($0)) }
        guard parts.count == 3, numbers.count == 3 else { return nil }
        let (major, minor, patch) = (numbers[0], numbers[1], numbers[2])
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    var description: String { "\(major).\(minor).\(patch)" }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }

    /// Digits only: no sign, no space, no empty part.
    private static func number(_ text: String) -> Int? {
        guard !text.isEmpty, text.allSatisfy(\.isASCII), text.allSatisfy(\.isNumber) else { return nil }
        return Int(text)
    }
}
