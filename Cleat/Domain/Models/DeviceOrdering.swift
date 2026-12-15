import Foundation

/// Orders Devices by when each was last used for a Run, most recent first, so the ones used
/// most stay at the top. Devices never used come after, in the order they already had.
enum DeviceOrdering {
    static func byRecentUse(_ devices: [Device], lastUsed: [Device.ID: Date]) -> [Device] {
        // `sorted` is not stable, so the original position breaks ties.
        devices.enumerated().sorted { lhs, rhs in
            compare(lhs.element, rhs.element, lastUsed) ?? (lhs.offset < rhs.offset)
        }.map(\.element)
    }

    /// The same, with `fallback` ordering the Devices that tie (same date, or neither used).
    static func byRecentUse(
        _ devices: [Device], lastUsed: [Device.ID: Date], then fallback: (Device, Device) -> Bool
    ) -> [Device] {
        devices.sorted { compare($0, $1, lastUsed) ?? fallback($0, $1) }
    }

    /// True when `lhs` goes first, false when `rhs` does, nil when the dates do not decide.
    private static func compare(_ lhs: Device, _ rhs: Device, _ lastUsed: [Device.ID: Date]) -> Bool? {
        switch (lastUsed[lhs.id], lastUsed[rhs.id]) {
        case let (left?, right?): left == right ? nil : left > right
        case (_?, nil): true
        case (nil, _?): false
        case (nil, nil): nil
        }
    }
}
