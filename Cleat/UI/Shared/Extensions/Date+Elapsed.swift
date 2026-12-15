import Foundation

extension Date {
    /// Time since this date as `2:14`, or `1:02:14` from the first hour on.
    func elapsedText(now: Date = .now) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(self)))
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
    }
}
