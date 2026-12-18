/// The SF Symbol of each way to run, so every screen shows the same one for the same action.
enum RunSymbol {
    static let run = "play.fill"
    static let runAnother = "plus.square.on.square"
    static let stop = "stop.fill"
    /// Connects to an app that is already running.
    static let attach = "link"
    /// Lets go of an app that keeps running.
    static let detach = "eject.fill"
    /// Stops the Run and starts it again, building if the Stack builds.
    static let restart = "arrow.clockwise"
    /// Injects the changed code; the app keeps its state.
    static let hotReload = "bolt.fill"
    /// Starts the app over from its initial state, without building.
    static let hotRestart = "arrow.trianglehead.2.clockwise.rotate.90"
}

extension RunConfiguration {
    /// The command Extra Arguments are added to; `nil` when nothing of its own runs.
    var extraArgumentsTarget: String? {
        switch kind {
        case .flutter: attaches ? "flutter attach" : "flutter run"
        case .android: "the Gradle install task"
        case .ios: "xcodebuild"
        case let .command(step): step.displayText
        case .tasksOnly: nil
        }
    }
}

extension RunConfiguration {
    /// What starting it is called.
    var startTitle: String { attaches ? "Attach" : "Run" }
    var startSymbol: String { attaches ? RunSymbol.attach : RunSymbol.run }
    var restartTitle: String { attaches ? "Reattach" : "Restart" }
}

extension Run {
    /// Stopping an attached Run only lets go: the app keeps running.
    var stopTitle: String { configuration.attaches ? "Detach" : "Stop" }
    var stopSymbol: String { configuration.attaches ? RunSymbol.detach : RunSymbol.stop }
    var stopHelp: String {
        configuration.attaches ? "Detach: the app keeps running" : "Stop this Run"
    }
}
