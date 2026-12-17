/// The SF Symbol of each way to run, so every screen shows the same one for the same action.
enum RunSymbol {
    static let run = "play.fill"
    static let runAnother = "plus.square.on.square"
    static let stop = "stop.fill"
    /// Injects the changed code; the app keeps its state.
    static let hotReload = "bolt.fill"
    /// Starts the app over from its initial state, without building.
    static let hotRestart = "arrow.trianglehead.2.clockwise.rotate.90"
}

extension RunConfiguration {
    /// A hammer where restarting builds the app again; a command is only started again.
    var restartSymbol: String {
        switch kind {
        case .flutter, .android, .ios: "hammer.fill"
        case .command, .tasksOnly: "arrow.clockwise"
        }
    }

    /// The command Extra Arguments are added to; `nil` when nothing of its own runs.
    var extraArgumentsTarget: String? {
        switch kind {
        case .flutter: "flutter run"
        case .android: "the Gradle install task"
        case .ios: "xcodebuild"
        case let .command(step): step.displayText
        case .tasksOnly: nil
        }
    }
}
