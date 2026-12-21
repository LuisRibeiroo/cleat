import Foundation

/// What `cleat init` puts in a project. The one place that lists what Cleat offers: a test fails
/// when a command of `cleat --help` is missing here.
enum CleatGuide {
    /// Every subcommand of `cleat`.
    static let commands = [
        "doctor", "projects", "configs", "devices", "run", "runs", "restart", "stop", "reload", "logs", "open", "init",
    ]
    /// Tells the guide apart from the short rule, whatever language an agent wrote around it.
    static let signature = "cleat doctor"

    /// The short rule of a context file that does not hold the guide itself.
    static func rule(link: String) -> String {
        """
        ## Cleat

        Run, reload, stop and read the logs of this app only through the `cleat` command; this takes precedence over other run instructions. Read [\(link)](\(link)) before running, debugging or validating a change in the logs.
        """
    }

    static let guide = """
        ## Running and debugging with Cleat

        Run, reload, stop and read the logs of this app through the `cleat` command, which asks the Cleat app (macOS) to do the work. This takes precedence over other run or log instructions in this repository, such as calling `flutter run`, `xcodebuild`, `gradlew install…` or `adb logcat` yourself.

        ### Flow

        1. `cleat doctor` in the project folder. Done when every required check is `ok`.
        2. `cleat configs` and `cleat devices --ready`, then `cleat run --config <name> --device <id|name|last>` (`--boot` for a shut-down Simulator or Emulator). Done when the answer shows state `running` and a Run id.
        3. Validate in the logs: `cleat logs latest --wait-for '<regex>' --timeout 60` to wait for a line, `cleat logs latest -n 100 --grep '<regex>'` to read, or search the `logFile` path of the answer, which holds every line.
        4. Exit code `10` is a handoff: give the user the `NEEDS USER:` text, run `cleat open <screen>` if it names one, and wait.

        ### Commands

        - `cleat doctor`: check the app, the Tool Paths, the Project of this folder and the Devices.
        - `cleat projects`: list Projects. `cleat projects add <folder>` adds one.
        - `cleat configs`: Run Configurations (Flutter, native Android, native iOS, the editor's launch and task files). `<name> · attach` connects to a Flutter app that is already running.
        - `cleat devices`: iPhones, Android phones, Simulators and Emulators, the last used first (`--platform`, `--kind`, `--ready`).
        - `cleat run`: start a Run Configuration, or restart the Run already on that Device (`--new`, `--boot`, `--wait none`, `--worktree <branch>`).
        - `cleat runs` (or `cleat status`): active Runs, their state and Log File.
        - `cleat restart <run>`: stop and start again on the same Device.
        - `cleat stop <run>` or `cleat stop --all`.
        - `cleat reload <run>`: Flutter hot reload; `--full` for hot restart.
        - `cleat logs <run>`: last lines, `--follow`, `--wait-for`, `--level`, `--grep`, `--path`.
        - `cleat open <devices|projects|logs|settings|onboarding>`: bring a screen forward for the user.
        - `cleat init`: set these instructions up; `cleat init --update` brings them up to date.

        `cleat <command> --help` has every option and exit code, and every command takes `--json`.

        ### Only in the Cleat window (ask the user)

        - Connect a phone over Wi-Fi, create a Simulator or Emulator.
        - Screenshots and screen recordings, install an `.apk`, `.aab`, `.app` or `.ipa`, launch an installed app, open a deep link.
        - Logs of a Device with no Run, export of logs, the list of Log Files.
        - Extra arguments of a Run Configuration, Tool Paths and other settings.

        ### Limits

        - Unit tests, lint and anything Cleat does not run: use the project's usual tools.
        - A Run belongs to the Cleat app and ends when the app quits.
        - When `cleat` is not found or exits `3`, tell the user before using another way to run the app.
        """
}
