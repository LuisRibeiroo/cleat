/// `flutter run` looking for the Device named by `-d`, and giving up on it.
///
/// Over Wi-Fi an iPhone can take longer to answer than Flutter waits by default.
enum FlutterDeviceSearch {
    /// Flutter waits the whole time even after finding the Device, so only a second try pays it.
    static let longTimeout = 30

    private static let notFoundText = "No supported devices found with name or id matching"
    private static let timeoutFlag = "--device-timeout"

    static func isNotFound(_ line: String) -> Bool {
        line.contains(notFoundText)
    }

    /// The command for one more try, or `nil` when trying again would not change anything.
    static func secondTry(of arguments: [String], on device: Device?) -> [String]? {
        guard device?.connection == .wifi, !arguments.contains(where: { $0.hasPrefix(timeoutFlag) }) else { return nil }
        var longer = arguments
        // Next to the other tool flags: what follows them may belong to the app.
        longer.insert("\(timeoutFlag)=\(longTimeout)", at: min(2, longer.count))
        return longer
    }

    static func failure(for device: Device?, exitCode: Int32) -> RunFailure {
        let name = device.map { "“\($0.name)”" } ?? "the Device"
        let message = device?.connection == .wifi
            ? "Flutter did not find \(name) over Wi-Fi. Unlock it, keep it on the same network as this Mac, or connect it by cable."
            : "Flutter did not find \(name). Unlock it and check that it is connected."
        return RunFailure(message: message, exitCode: exitCode)
    }
}
