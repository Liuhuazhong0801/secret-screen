import Foundation

public struct AppVersion: Comparable, CustomStringConvertible, Sendable {
    private let components: [UInt64]

    public init?(_ rawValue: String) {
        var value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.first == "v" || value.first == "V" {
            value.removeFirst()
        }
        value = String(value.prefix { $0 != "-" && $0 != "+" })

        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        let parsed = parts.compactMap { UInt64($0) }
        guard parsed.count == parts.count else { return nil }

        var normalized = parsed
        while normalized.count > 1, normalized.last == 0 {
            normalized.removeLast()
        }
        components = normalized
    }

    public var description: String {
        components.map(String.init).joined(separator: ".")
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }
}
