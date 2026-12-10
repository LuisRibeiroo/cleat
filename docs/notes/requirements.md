# Cleat — requirements captured during grilling

Running list. Decisions with lasting weight go to `docs/adr/`; terms go to `CONTEXT.md`.

## v1

- Menu bar (status bar) app. No keyboard shortcuts.
  - **Menu**: quick actions only — active Runs (stop, hot reload), boot/shut down Devices, start last Run Configuration, open the window.
  - **One window**: the single view to manage everything. Sidebar with Devices, Projects/Runs, Logs. Resizable, stays open while the user works in the emulator or editor.
- Open, manage, connect Android and iOS Physical Devices, Simulators and Emulators.
- Stream logs of Flutter and native app runs (ADR-0002 for physical devices).
- **Device logs without a Run** (apps started from editor/terminal) are in v1. Log Scope **app by default** (pick installed app or a Project's app): Android `logcat --pid` re-attached on app restart; Simulator `log stream --predicate 'process == …'`; Flutter `flutter logs -d`. **Whole Device** is a separate, explicit option.
  - Physical iPhone: no whole-Device scope (ADR-0002). Native iOS app scope only via relaunch with `devicectl --console`; Flutter via `flutter logs`.
- **Runs from the app (v1).** Add a Project (select a folder or drop it on the window; no disk scanning), detect its Stack and tooling, offer Run Configurations, start/stop any of them.
- **Stack detection in v1: mobile only** — Flutter (`pubspec.yaml`), native Android (Gradle), native iOS (`.xcodeproj` / `.xcworkspace`).
- **Any `tasks.json` task runs as-is** in v1, whatever its language (npm, python, make…). No detection needed: a task is already a command.
- **Native Run Configurations without editor config**: schemes/configurations (iOS, `xcodebuild -list -json`) and modules/variants (Android, `./gradlew :<module>:tasks --group install`) are detected and cached per Project. Gradle detection runs in the background (first run 10–60 s); `debug` offered meanwhile; manual refresh.
  - iOS Run: `xcodebuild` for the chosen Device → install + launch (`simctl` on Simulator, `devicectl --console` on Physical Device).
  - Android Run: `./gradlew :<module>:install<Variant>` → `adb shell am start` → logcat filtered to the package.
- **Flutter Run Configurations without editor config**: `flutter run --machine -d <device>` (hot reload/restart available). Entry points = every `lib/main*.dart` (`-t`); flavors from the native detection of `android/` and `ios/`; `dart.flutterRunAdditionalArgs` / `dart.flutterSdkPath` from `.vscode/settings.json` when present. `--dart-define` only from `launch.json`.
- **Flutter SDK per Project**: the Flutter Tool Path may be a version-manager shim (puro/fvm/spmx). Every Run starts in the Project folder so the shim resolves the pinned SDK; `dart.flutterSdkPath` in `.vscode/settings.json` overrides for that Project. The app does not parse `.puro.json` / `.fvmrc`. The Project view shows the SDK path + version actually resolved (`flutter --version --machine`). [unverified: that `~/.spmx/shims/flutter` resolves per working directory — test before relying on it.]
- Editor config as input: if `.vscode/launch.json`, `.vscode/tasks.json`, `.vscode/settings.json` exist, use them to build Run Configurations (args, env, cwd, flavors, SDK paths). launch.json entries are translated to commands, no debugger (ADR-0005).
- On quit: confirm, then stop active Runs; Emulators and Simulators keep running (ADR-0006). After a crash, offer to stop Runs left behind.
- Running a Run Configuration again on the same Device (or again, without a Device): **default restarts** the existing Run; a secondary action **starts a new Run alongside**. Old Log Stream stays readable until closed.
  - Caveat to show in UI: two Runs of the same app on the same Device share one install; the older Run's hot reload and logs then target an app that was replaced.
- **Android Wi-Fi connect**: list phones discovered via `adb mdns services`; first time Pairing with the 6-digit code (pair port ≠ connect port), then one-click connect; manual `ip:port` fallback. iOS Wi-Fi: list only, Pairing happens in Xcode/Finder.
- **Device actions v1**: boot / shut down, cold boot, wipe data, create / delete Emulator & Simulator, copy ID / name, screenshot (to chosen folder + clipboard), screen recording (start/stop), open deep link (per-Project history), install build `.apk` / `.aab` / `.app` / `.ipa` (picker or drop on window), launch installed app.
  - Physical iPhone screenshot + recording via `devicectl device capture screenshot|screen-record` (present in Xcode 27.2; launchdot's matrix marks these Android-only, outdated).
  - `.aab` needs bundletool + a JDK → both become Tool Paths in Onboarding. This Mac: bundletool not installed; JDKs at Homebrew openjdk 26 and Android Studio's bundled JBR.
- A handset visible through two connections appears as two Devices; the user picks.
- Log Buffer capped by default at **50 MB in memory per Log Stream** (each Run or attached stream has its own cap). Cap is user configurable.
- Easy switch from Log Buffer to Log File; Export of the buffer to a file on demand.
- **Log Files** live in `~/Library/Logs/Cleat/` — `<project>/<run>.log` for Runs, `devices/<device>/<stream>.log` for Device logs without a Run. Pruned after 7 days; folder and retention configurable. The window lists Log Files and opens them in-app (plus reveal in Finder).
- Onboarding detects and suggests Tool Paths; user confirms or edits, and can change them any time. Saved value always wins over detection (ADR-0004).
- Personal use, open source, unsandboxed, no distribution (ADR-0003).
- Swift 6 + SwiftUI, macOS 26+ (ADR-0007).

## Environment facts (this Mac, 2026-12-09)

- JDK: Homebrew openjdk 26.0.2.1; Android Studio JBR at `/Applications/Android Studio.app/Contents/jbr/Contents/Home`. bundletool absent.
- Flutter 3.50.2 via puro (`~/.puro/envs/stable/flutter`), reached through shim `~/.spmx/shims/flutter`. Flutter bundles `libimobiledevice`, `ios-deploy`.
- Android SDK `~/Library/Android/sdk`; `adb` on PATH, `emulator` not.
- Xcode 27.2; `devicectl` has no log stream command.

## Reference in launchdot now relevant (runs)

Since v1 runs apps, these launchdot plans are reference too (read, not copied): `01-core-run-engine`, `03-flutter-daemon-devices` (`flutter run --machine`), `09-command-provider` (generic command runs), `05-sessions-logs`.

## Open questions

