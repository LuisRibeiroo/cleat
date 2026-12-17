/// How the log viewer draws lines: kept between launches.
struct LogDisplay: Codable, Equatable, Sendable {
    static let fontSizeRange = 9...24
    static let defaultFontSize = 11

    /// Long lines continue on the next row instead of being cut at the edge.
    var wrapsLines = true
    var fontSize = defaultFontSize

    /// `steps` points larger (negative for smaller), within `fontSizeRange`.
    func zoomed(by steps: Int) -> LogDisplay {
        var result = self
        result.fontSize = min(max(fontSize + steps, Self.fontSizeRange.lowerBound), Self.fontSizeRange.upperBound)
        return result
    }
}
