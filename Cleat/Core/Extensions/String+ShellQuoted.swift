extension String {
    /// Safe as one argument of a POSIX shell, which `adb shell` always goes through.
    var shellQuoted: String {
        "'" + replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
