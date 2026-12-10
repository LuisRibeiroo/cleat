/// One Tool Path the user configures (FR-2).
enum ToolKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case androidSDK, adb, emulator, avdmanager, xcodeDeveloper, flutter, jdk, bundletool

    var id: String { rawValue }

    var title: String {
        switch self {
        case .androidSDK: "Android SDK"
        case .adb: "adb"
        case .emulator: "emulator"
        case .avdmanager: "avdmanager"
        case .xcodeDeveloper: "Xcode developer directory"
        case .flutter: "Flutter"
        case .jdk: "JDK"
        case .bundletool: "bundletool"
        }
    }

    var isFolder: Bool {
        switch self {
        case .androidSDK, .xcodeDeveloper, .jdk: true
        case .adb, .emulator, .avdmanager, .flutter, .bundletool: false
        }
    }

    /// Where the tool sits inside the Android SDK, for the tools that live there.
    var pathInAndroidSDK: String? {
        switch self {
        case .adb: "platform-tools/adb"
        case .emulator: "emulator/emulator"
        case .avdmanager: "cmdline-tools/latest/bin/avdmanager"
        default: nil
        }
    }

    /// What stops working while this Tool Path is unset.
    var disabledFeatures: String {
        switch self {
        case .androidSDK: "all Android features are disabled"
        case .adb: "Android Devices and logs are disabled"
        case .emulator: "listing and booting Emulators is disabled"
        case .avdmanager: "creating and deleting Emulators is disabled"
        case .xcodeDeveloper: "iOS Devices, Simulators and Runs are disabled"
        case .flutter: "Flutter Runs and Flutter logs are disabled"
        case .jdk: "Gradle Runs, Emulator creation and `.aab` install are disabled"
        case .bundletool: "`.aab` install is disabled"
        }
    }

    var installHint: String? {
        self == .bundletool ? "brew install bundletool" : nil
    }
}
