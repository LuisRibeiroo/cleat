import Foundation

/// Where a value sits on a slider that gives 1 to 10 as much room as 100 to 1000.
struct LogarithmicScale {
    /// Its lower bound must be above zero.
    let range: ClosedRange<Int>

    /// From 0 at the lower bound to 1 at the upper one.
    func position(of value: Int) -> Double {
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        return log(Double(clamped) / Double(range.lowerBound)) / log(ratio)
    }

    func value(at position: Double) -> Int {
        let clamped = min(max(position, 0), 1)
        return Int((Double(range.lowerBound) * pow(ratio, clamped)).rounded())
    }

    private var ratio: Double { Double(range.upperBound) / Double(range.lowerBound) }
}
