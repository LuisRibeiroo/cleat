import Foundation

/// The version of this command, which is the version of the app that holds it: both read the same
/// build setting. It is stored in the binary's embedded Info.plist.
enum AppVersion {
    static var text: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleShortVersionString"] as? String ?? "unknown"
    }
}
