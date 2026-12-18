# PRD: Cleat v1

Status: draft · 2026-12-09
Inputs: [`CONTEXT.md`](../CONTEXT.md) (glossary, every capitalized term below is defined there), [`docs/adr/`](../docs/adr/) (ADR-0001…0007), [`docs/notes/requirements.md`](../docs/notes/requirements.md), [`docs/research/2026-12-09-needs-and-risks.md`](../docs/research/2026-12-09-needs-and-risks.md).

## 1. Introduction

Cleat is a personal, open-source macOS menu bar app for a mobile developer. It replaces keeping Android Studio or Xcode open just to:

- open, manage and connect Android and iOS Physical Devices, Simulators and Emulators;
- start and stop app Runs from a Project (Flutter, native Android, native iOS, or any editor task);
- read the logs of those Runs, and of apps started elsewhere, in one place.

It lives in the menu bar (quick actions) and opens one window (full management). It drives existing developer tools (`xcrun simctl`, `xcrun devicectl`, `xcodebuild`, `adb`, `emulator`, `avdmanager`, `gradlew`, `flutter`, `bundletool`) and never replaces them.

## 2. Goals

- Boot, shut down, create and delete any Emulator or Simulator without opening Android Studio or Xcode.
- Connect an Android phone over Wi-Fi in under 30 s the first time, and in one click afterwards.
- Start a Flutter, native Android or native iOS Run from a Project in at most 3 clicks once its Run Configuration exists.
- Read the Log Stream of any Run, or of an app on a Device, filtered to that app by default.
- Never lose a Run's log because of memory: each Log Stream is capped (50 MB default) and can be written to a Log File.
- Zero setup surprises: every Tool Path is detected, shown, and editable.

## 3. User stories

Conventions for every story:

- "Builds cleanly" means: `xcodebuild` builds the app with Swift 6 language mode and no errors.
- UI stories also require: visually verified on macOS 26+ in both Light and Dark appearance.
- Every command the app runs uses the configured Tool Path (ADR-0004), never a bare name resolved from `PATH`.

### Epic A — App shell and setup

#### US-001: Menu bar app shell

**Description:** As the user, I want Cleat to live in the menu bar with one window, so it is always reachable without a Dock icon.

**Acceptance Criteria:**

- [x] App runs as an agent app (no Dock icon while only the menu is in use).
- [x] A menu bar item opens the menu; the menu has an "Open Cleat" item that brings the window to front.
- [x] The window has a sidebar with exactly three sections: Devices, Projects, Logs.
- [x] Closing the window does not quit the app; "Quit Cleat" in the menu does.
- [x] App is unsandboxed (ADR-0003) and requires macOS 26 (ADR-0007).
- [x] No keyboard shortcuts are registered beyond the system defaults of standard controls.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-002: Onboarding detects and suggests Tool Paths

**Description:** As the user, I want first launch to find my tools and let me confirm them, so I do not type paths by hand.

**Acceptance Criteria:**

- [x] On first launch (no saved settings), Onboarding opens in the window.
- [x] For each Tool Path it shows the detected value and where it came from. Tools and detection order:
  - Android SDK: `ANDROID_HOME`, `ANDROID_SDK_ROOT`, login-shell environment, `~/Library/Android/sdk`.
  - adb, emulator, avdmanager: inside the chosen Android SDK (`platform-tools/adb`, `emulator/emulator`, `cmdline-tools/latest/bin/avdmanager`).
  - Xcode developer directory: `xcode-select -p`.
  - Flutter: login-shell `PATH` lookup of `flutter` (may be a shim, kept as-is, not resolved to its target).
  - JDK: `JAVA_HOME`, `/usr/libexec/java_home`, Android Studio's bundled JBR.
  - bundletool: login-shell `PATH` lookup; if missing, shows "Not found" with the hint `brew install bundletool`.
- [x] Each value is editable via text field and a folder/file picker.
- [x] Each row shows a check result: ✓ found and runs (`--version` or equivalent succeeds), or the error text.
- [x] A missing tool can be skipped; the row then lists the features it disables (e.g. "bundletool missing: `.aab` install disabled").
- [x] "Continue" saves the values; the saved values are authoritative from then on.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-003: Edit Tool Paths at any time

**Description:** As the user, I want to change any Tool Path later, so moving an SDK or switching Flutter does not break the app.

**Acceptance Criteria:**

- [x] Settings shows the same rows as Onboarding, with current saved values.
- [x] "Detect again" fills suggestions next to each row but changes nothing until the user accepts a row.
- [x] When a command fails because its saved Tool Path no longer exists, the app shows a non-blocking banner naming the tool and offering "Open Settings". The saved value is never replaced automatically.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

### Epic B — Devices

#### US-004: Unified Device list

**Description:** As the user, I want one list of every Device I can use, so I stop switching between tools.

**Acceptance Criteria:**

- [x] Devices section lists, grouped by platform (iOS, Android) then kind (Physical Device, Simulator, Emulator):
  - Simulators from `xcrun simctl list devices -j` (with state: booted / shutdown).
  - Physical iPhones/iPads from `xcrun devicectl list devices -j` (USB or network Connection).
  - Emulators: every AVD from `emulator -list-avds`; a running one is matched to its `adb` serial via `adb -s <serial> emu avd name`.
  - Android Physical Devices from `adb devices -l` (USB serials and Wi-Fi `ip:port` / mDNS serials).
- [x] Devices are ordered by the last Run started on each, most recent first, so the ones used most stay on top (the Devices list, the menu, the Run Device chooser, Install and Deep link). Devices never used come after: ready ones first, then the ones changing state, then the rest, by name. The date is kept per Device in `device-usage.json`.
- [x] A handset reachable through two Connections appears as two rows, each labeled with its Connection (USB / Wi-Fi). No merging.
- [x] Each row shows: name, OS version, kind, Connection (physical only), state.
- [x] Unauthorized or offline Android devices show that state with a one-line hint (e.g. "Accept the debugging prompt on the phone").
- [x] The list refreshes when the Devices section or the menu opens, and on a manual "Refresh" button. No polling while neither is visible.
- [x] The last list is cached and shown immediately on open, marked as refreshing until fresh data arrives.
- [x] `adb` is used through its single server; the app never runs `adb kill-server`.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-005: Boot, shut down, cold boot, wipe

**Description:** As the user, I want to open and reset Virtual Devices from the list.

**Acceptance Criteria:**

- [x] Simulator: Boot (`simctl boot` then Simulator.app, or DeviceHub.app on Xcode 27), Shut down (`simctl shutdown`), Wipe (`simctl erase`, Simulator must be shut down first; the app shuts it down after confirmation).
- [x] Emulator: Boot (`emulator -avd <name>`), Cold boot (`-no-snapshot-load`), Wipe data (`-wipe-data`, confirmation required), Shut down (`adb -s <serial> emu kill`).
- [x] Emulators are launched detached from Cleat (own process group, output to a file) so they survive app quit (ADR-0006).
- [x] Each action shows progress on the row and an error message with the tool's stderr on failure.
- [x] Wipe and delete actions require a confirmation dialog naming the Device.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-006: Create and delete Simulators

**Description:** As the user, I want to create a Simulator from a runtime and device type, and delete one I no longer need.

**Acceptance Criteria:**

- [x] "New Simulator" sheet: name, device type, runtime (both from `simctl list -j`).
- [x] Create runs `simctl create`; the new Simulator appears in the list.
- [x] Delete runs `simctl delete` after confirmation.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-007: Create and delete Emulators

**Description:** As the user, I want to create an AVD from an installed system image, and delete one.

**Acceptance Criteria:**

- [x] "New Emulator" sheet: name, device profile, installed system image (from `avdmanager list device` / `avdmanager list target` or the SDK's `system-images/` folder).
- [x] Only system images matching the Mac's architecture are offered (arm64 on Apple silicon).
- [x] Create runs `avdmanager create avd` with the configured JDK; delete runs `avdmanager delete avd` after confirmation.
- [x] If the JDK Tool Path is missing, the sheet explains that `avdmanager` needs a JDK and links to Settings.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-008: Connect an Android phone over Wi-Fi

**Description:** As the user, I want to pair and connect an Android phone over Wi-Fi without the terminal.

**Acceptance Criteria:**

- [ ] "Connect over Wi-Fi" view lists phones advertising Wireless debugging, from `adb mdns services`, refreshed while the view is open.
- [ ] Not-yet-paired phone: the user enters the pairing `ip:port` (pre-filled when discovered) and the 6-digit code; the app runs `adb pair <ip:port> <code>`.
- [x] The view explains that the pairing port differs from the connect port, both shown on the phone.
- [ ] Paired phone: one "Connect" button runs `adb connect <ip:port>`.
- [ ] A manual `ip:port` field connects when discovery finds nothing.
- [ ] After connecting, the phone appears in the Device list with Connection "Wi-Fi".
- [x] iOS: wireless iPhones appear automatically once paired in Xcode or Finder; the view says so and offers no iOS pairing.
- [x] Errors from `adb pair` / `adb connect` are shown verbatim.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-009: Copy Device ID and name

**Description:** As the user, I want to copy a Device's identifier for use in scripts.

**Acceptance Criteria:**

- [x] Row context menu: "Copy ID" (UDID for Apple devices, serial for Android) and "Copy Name".
- [x] Builds cleanly.

#### US-010: Screenshot

**Description:** As the user, I want a screenshot of any booted or connected Device, saved and on my clipboard.

**Acceptance Criteria:**

- [ ] Simulator: `simctl io <udid> screenshot <file>`. Android: `adb -s <serial> exec-out screencap -p`. Physical iPhone: `devicectl device capture screenshot`.
- [x] File saved as PNG to the configured folder (default `~/Desktop`), named `<device>-<yyyyMMdd-HHmmss>.png`.
- [x] The file is copied to the clipboard as a file.
- [x] A confirmation shows the file name with "Reveal in Finder".
- [x] Builds cleanly.

#### US-011: Screen recording

**Description:** As the user, I want to start and stop a screen recording of a Device.

**Acceptance Criteria:**

- [x] Simulator: `simctl io <udid> recordVideo <file>`, stopped with SIGINT so the file is finalized.
- [x] Android: `adb shell screenrecord` to a device path, then `adb pull` and remove the device file on stop. The UI states the tool's 3-minute limit and stops cleanly when it is reached.
- [ ] Physical iPhone: `devicectl device capture screen-record --device <id> --destination <file>` (no `--duration`, stopped by the user).
- [x] The row shows a recording indicator with elapsed time and a Stop button; the menu lists active recordings.
- [x] Recordings are stopped and finalized when the app quits.
- [x] Output saved like screenshots (`.mp4`), revealed on completion.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-012: Open a deep link

**Description:** As the user, I want to open a URL on a Device and reuse recent ones.

**Acceptance Criteria:**

- [ ] Simulator: `simctl openurl`. Android: `adb shell am start -a android.intent.action.VIEW -d <url>`; output is checked for `Error:` because the command exits 0 on failure. Physical iPhone: `devicectl device process openURL`.
- [x] History of the last 20 URLs, per Project when opened from a Project, otherwise global.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-013: Install a build

**Description:** As the user, I want to install an `.apk`, `.app` or `.ipa` by picking or dropping it.

**Acceptance Criteria:**

- [ ] A file can be chosen with a picker or dropped onto the window.
- [x] A Device chooser lists only Devices compatible with the file (`.apk` → Android; Simulator `.app` → Simulators; `.ipa` / device `.app` → Physical iPhones).
- [ ] Install uses `adb install -r`, `simctl install`, or `devicectl device install app`.
- [x] Progress and errors shown; on success, offers "Launch" (US-015).
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-014: Install an `.aab`

**Description:** As the user, I want to install an Android App Bundle on a connected Android Device.

**Acceptance Criteria:**

- [ ] `.aab` accepted by picker and drop.
- [ ] Runs `bundletool build-apks --connected-device --device-id=<serial> --adb=<adb Tool Path>` then `bundletool install-apks`, with the configured JDK.
- [x] If bundletool or the JDK is missing, the action is disabled with the reason and a link to Settings.
- [x] Builds cleanly.

#### US-015: Launch an installed app

**Description:** As the user, I want to launch an app already on a Device.

**Acceptance Criteria:**

- [x] Bundle ID / package name read from the installed artifact or chosen from the Device's app list.
- [ ] Simulator: `simctl launch`. Android: launcher activity via `adb shell monkey -p <package> -c android.intent.category.LAUNCHER 1` or `am start`. Physical iPhone: `devicectl device process launch`.
- [x] Builds cleanly.

### Epic C — Projects and Run Configurations

#### US-016: Add a Project

**Description:** As the user, I want to add a project folder by selecting or dropping it, so Cleat can run it.

**Acceptance Criteria:**

- [ ] "Add Project…" opens a folder picker; dropping a folder on the Projects section also adds it.
- [x] On add, the app detects Stacks: Flutter (`pubspec.yaml` with a `flutter` dependency), native Android (`settings.gradle` / `settings.gradle.kts` with an `android` application module), native iOS (`*.xcworkspace` or `*.xcodeproj`). A Flutter Project's own `android/` and `ios/` folders are not listed as separate Stacks.
- [x] It also reads `.vscode/launch.json`, `.vscode/tasks.json`, `.vscode/settings.json` when present (JSON with comments and trailing commas accepted).
- [x] A Project with no detected Stack and no editor config is still added, showing an empty state that explains what was looked for.
- [x] The app never scans folders the user did not add.
- [x] "Re-detect" repeats detection on demand.
- [x] Removing a Project removes it from the list only; nothing on disk changes.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-017: Flutter Run Configurations

**Description:** As the user, I want Flutter Run Configurations derived from my project, so I do not need a `launch.json`.

**Acceptance Criteria:**

- [x] One entry point choice per `lib/main*.dart` file (passed as `-t`).
- [x] Flavor choices from the Android variants (US-020) and iOS schemes (US-019) of the Flutter Project's `android/` and `ios/` folders.
- [x] `dart.flutterRunAdditionalArgs` from `.vscode/settings.json` appended when present.
- [x] `--dart-define` values come only from `launch.json` (US-022); the app never guesses them.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-018: Flutter SDK per Project

**Description:** As the user, I want each Project to use its pinned Flutter SDK, and to see which one was used.

**Acceptance Criteria:**

- [x] Every Flutter command runs with the Project folder as working directory, so a version-manager shim (puro, fvm, spmx) resolves the Project's pinned SDK.
- [x] `dart.flutterSdkPath` in `.vscode/settings.json` overrides the Flutter Tool Path for that Project.
- [x] The Project view shows the resolved SDK root and version from `flutter --version --machine`, run in the Project folder.
- [x] The app does not read `.puro.json` or `.fvmrc` itself.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-019: Detect iOS schemes

**Description:** As the user, I want to pick a scheme and configuration from a list for native iOS Projects.

**Acceptance Criteria:**

- [x] Runs `xcodebuild -list -json` (workspace preferred over project when both exist) and caches schemes and configurations per Project.
- [x] Default selection: first scheme, `Debug`.
- [x] Cache refreshed by "Re-detect"; stale cache shown with its timestamp.
- [x] Builds cleanly.

#### US-020: Detect Android modules and variants

**Description:** As the user, I want to pick a module and variant from a list for Android Projects, without blocking the app.

**Acceptance Criteria:**

- [x] Runs `./gradlew :<module>:tasks --group install` in the background, with the configured JDK as `JAVA_HOME`; variants come from the `install<Variant>` task names.
- [x] While detection runs (can take 10–60 s on first run), `debug` is offered and a progress indicator is shown.
- [x] Result cached per Project; "Re-detect" runs it again.
- [x] Gradle failure shows its last 20 output lines and keeps `debug` available.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-021: Import `tasks.json`

**Description:** As the user, I want every task in my `tasks.json` available as a Run Configuration, whatever its language.

**Acceptance Criteria:**

- [x] Each task with `type` `shell`, `process` or `npm` becomes a Run Configuration named by its `label`.
- [x] Resolves `command`, `args`, `options.cwd`, `options.env`, the `osx` override block, `${workspaceFolder}` and `${env:NAME}`.
- [x] `dependsOn` tasks run first, in order (`dependsOrder: sequence`) or together (default parallel).
- [x] Tasks using `${input:…}` or `${command:…}` are listed as not runnable, with that reason.
- [x] Builds cleanly.

#### US-022: Translate `launch.json`

**Description:** As the user, I want my editor launch configurations runnable from Cleat, without a debugger (ADR-0005).

**Acceptance Criteria:**

- [x] `dart` → `flutter run --machine` with `program` (`-t`), `args`, `toolArgs`, `flutterMode` (`--debug`/`--profile`/`--release`), `deviceId`, `env`, `cwd`.
- [x] `node`, `pwa-node` → `runtimeExecutable` (default `node`) + `runtimeArgs` + `program` + `args`.
- [x] `python`, `debugpy` → interpreter (`python` field, else `python3`) + `program` or `-m <module>` + `args`.
- [x] `preLaunchTask` runs its task (US-021) first; the Run starts only if it succeeds.
- [x] Entries with `request: attach`, unknown `type`, `compounds`, or unresolvable variables appear as not runnable, each with the reason. None is silently dropped.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

### Epic D — Runs

#### US-023: Start and stop a Run

**Description:** As the user, I want to start any Run Configuration on a chosen Device and stop it.

**Acceptance Criteria:**

- [x] Run Configurations that need a Device ask for one, filtered to compatible Devices; the last choice per Run Configuration is remembered.
- [x] Each Run shows: Run Configuration, Device (if any), state (starting / running / stopped / failed), uptime.
- [x] Each Run has its own Log Stream from its first output line.
- [x] Stop sends SIGTERM to the Run's process group, then SIGKILL after 5 s.
- [x] A Run whose process exits on its own moves to stopped (exit code 0) or failed (non-zero), with the exit code shown.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-024: Restart by default, new Run as an option

**Description:** As the user, I want running a Run Configuration again to restart it, with an option to start another one alongside.

**Acceptance Criteria:**

- [x] When a Run exists for the same Run Configuration and Device (or the same Run Configuration with no Device), the primary action is "Restart": it stops the old Run (US-023) and starts a new one.
- [x] A secondary action "Start new Run" starts another Run alongside.
- [x] When the new Run targets the same Device as an existing Run of the same app, the secondary action shows a warning: the newer install replaces the app, so the older Run's hot reload and logs target an app that is no longer there.
- [x] The previous Run's Log Stream stays readable until the user closes it.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-025: Flutter hot reload and hot restart

**Description:** As the user, I want hot reload and hot restart for Flutter Runs from the window and the menu.

**Acceptance Criteria:**

- [x] Flutter Runs start with `flutter run --machine`; hot reload and hot restart are sent through the machine protocol on the Run's stdin (`app.restart`, `fullRestart` false/true).
- [x] Reload / Restart buttons on the Run row and in the menu, enabled only once the app has started.
- [x] The duration of the last reload is shown on the Run row.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-026: Native iOS Run

**Description:** As the user, I want to build and run a native iOS scheme on a Simulator or iPhone.

**Acceptance Criteria:**

- [x] Build: `xcodebuild -scheme <s> -configuration <c> -destination id=<udid> -derivedDataPath <app-managed folder> build`.
- [x] The `.app` is found in the derived data products folder; bundle ID read from its `Info.plist`.
- [x] Simulator: `simctl install` + `simctl launch --console-pty --terminate-running-process`, whose output is the Run's Log Stream.
- [ ] Physical iPhone: `devicectl device install app` + `devicectl device process launch --console --terminate-existing`, whose output is the Run's Log Stream.
- [x] Build output appears in the Run's Log Stream before launch; build failure moves the Run to failed.
- [x] Builds cleanly.

#### US-027: Native Android Run

**Description:** As the user, I want to build, install and run an Android variant on a Device.

**Acceptance Criteria:**

- [x] Runs `./gradlew :<module>:install<Variant>` with `ANDROID_SERIAL=<serial>` and the configured JDK.
- [x] Launches the app's launcher activity with `adb shell am start` (package from the built APK via `aapt2 dump packagename`, or the Gradle `applicationId` when available).
- [x] After launch, the Run's Log Stream continues with `adb logcat --pid=<pid>`, re-attaching when the app process restarts.
- [x] Builds cleanly.

#### US-028: Quit and crash behavior

**Description:** As the user, I want quitting to clean up Runs but keep my Virtual Devices running.

**Acceptance Criteria:**

- [x] Quit with active Runs shows a confirmation listing them; confirming stops each Run (US-023), then quits.
- [x] Emulators and Simulators keep running after quit and appear as booted on next launch (ADR-0006).
- [x] The app records the PIDs of its Runs; on next launch, any still alive (after a crash) are listed with an offer to stop them.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

### Epic E — Logs

#### US-029: Log viewer

**Description:** As the user, I want a fast log view for any Log Stream.

**Acceptance Criteria:**

- [x] Logs section shows open Log Streams by app: a rail with the Projects in their order (and one entry for logs without a Project), then a card per Device, then a chip per Log Stream of that Device, with the Run actions beside them.
- [x] Viewer shows lines in a monospaced font, auto-scrolls while at the bottom, and pauses auto-scroll when the user scrolls up (a "Jump to latest" control resumes it).
- [x] Filter field narrows visible lines by text (case-insensitive); level filter (error / warning / info / debug) when the Log Source provides levels.
- [x] Error lines are visually distinct by more than color (icon or weight).
- [x] Copy selected lines; Clear view.
- [x] Stays responsive at 50 MB in the Log Buffer with sustained input of 2,000 lines/s (UI batched, not one update per line).
- [x] A stopped Log Stream remains readable and is marked stopped; "Close" removes it.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-030: Log Buffer cap

**Description:** As the user, I want each Log Stream capped in memory, so the app never eats my RAM.

**Acceptance Criteria:**

- [x] Each Log Stream has its own Log Buffer, default cap 50 MB, configurable in Settings.
- [x] When the cap is reached, oldest lines are dropped; the viewer shows a "N lines dropped" marker at the top.
- [x] Builds cleanly.

#### US-031: Device logs without a Run (app scope)

**Description:** As the user, I want logs of an app I started elsewhere, filtered to that app by default.

**Acceptance Criteria:**

- [x] From a Device row: "Show app logs…" asks for an app (installed app list or a Project's app).
- [x] Android: `adb logcat -v threadtime --pid=<pid>`; when the app restarts, the PID is resolved again (`pidof`) and the stream continues.
- [x] Simulator: `simctl spawn <udid> log stream --style ndjson --predicate 'process == "<executable>"'`.
- [x] Flutter app on any Device: `flutter logs -d <device id>`, run in the Project folder.
- [ ] Physical iPhone, native app: offered only as "Relaunch with console" (`devicectl device process launch --console --terminate-existing`), with an explanation that already-running native apps cannot be attached (ADR-0002).
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-032: Whole-Device logs

**Description:** As the user, I want a separate option to see everything a Device logs.

**Acceptance Criteria:**

- [x] "Show device logs" is a separate action from "Show app logs…".
- [x] Android: unfiltered `adb logcat -v threadtime`. Simulator: unfiltered `log stream --style ndjson`.
- [x] Not offered for Physical iPhones (ADR-0002); the menu item is absent, not disabled-without-reason.
- [x] Builds cleanly.

#### US-033: Log File and Export

**Description:** As the user, I want to switch a Log Stream to a file and export what I see.

**Acceptance Criteria:**

- [x] Per Log Stream toggle "Write to file". When on, every new line is appended to its Log File; the Log Buffer keeps working as usual.
- [x] Log File location: `~/Library/Logs/Cleat/<project>/<run-id>.log` for Runs, `~/Library/Logs/Cleat/devices/<device>/<stream-id>.log` otherwise.
- [x] "Export…" saves the current Log Buffer contents to a user-chosen file.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-034: Log Files list

**Description:** As the user, I want to find and open past Log Files from the app.

**Acceptance Criteria:**

- [x] Logs section has a "Files" tab per rail entry, newest first, with size and date; logs without a Project are grouped by Device or removed Project. Log Files of a Project do not record their Device.
- [x] Opening a Log File shows it in the log viewer (read-only, with filter).
- [ ] "Reveal in Finder" for each file.
- [x] Log Files older than the retention (default 7 days, configurable) are deleted on app launch and once a day while running. Folder location configurable.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Light and Dark appearance.

### Epic F — Menu

#### US-035: Menu quick actions

**Description:** As the user, I want the menu to cover the actions I do many times a day.

**Acceptance Criteria:**

- [x] Section "Runs": each active Run with state, Stop, and (Flutter) Reload / Restart.
- [x] "Run again" of the last started Run Configuration on its last Device.
- [x] Section "Devices": booted / connected Devices with Shut down; shut-down Virtual Devices with Boot.
- [x] Active screen recordings with Stop.
- [x] "Open Cleat", "Settings…", "Quit Cleat".
- [x] Menu opens with cached data instantly and updates in place.
- [x] The menu bar icon reflects state: idle, any Run starting, any Run running, any Run failed (shape differs, not only color).
- [x] Builds cleanly.
- [ ] Visually verified on macOS 26+ in Light and Dark appearance.

#### US-036: Run from a Worktree

**Description:** As the user, I want to run a Project from any of its Worktrees, wherever they are on disk, so I can try a branch without leaving Cleat.

**Acceptance Criteria:**

- [x] Cleat asks git (`git worktree list --porcelain`) for the Worktrees of a Project, so those inside the Project, in an editor's folder (`~/.cursor/worktrees`) or anywhere else are all found. It does not scan folders.
- [x] With two or more Worktrees, the Project screen shows a "Worktree" choice with each branch (a detached one by its commit), above the Run choices. With one, nothing is shown.
- [x] Picking one reads its Run Configurations, editor files and Flutter SDK from its folder; a Run starts there. Cleat never switches branches, nor creates, moves or removes a Worktree.
- [x] A Worktree that is gone (pruned, folder deleted) is not offered; a Project folder that is a subfolder of the repository is found inside every Worktree that has it.
- [x] Extra Arguments, the last Device and "Run again" are kept per Worktree. The folder the user added keeps what was saved before.
- [x] A Run of one Worktree is never restarted by starting the same Run Configuration in another; both can run side by side. The Run's name ends with its branch.
- [x] The `.vscode` files come from the Worktree, else from the folder added. Files git ignores that the folder added has and the Worktree lacks (`.env`, `google-services.json`…) are listed as a warning.
- [x] `cleat` finds the Project and Worktree of the working folder, wherever the Worktree is; `--worktree <branch|folder>` chooses one on `run` and `configs`.
- [x] Builds cleanly.
- [x] Visually verified on macOS 26+ in Dark appearance.
- [ ] Visually verified on macOS 26+ in Light appearance.

## 4. Functional requirements

- FR-1: The app must run as an unsandboxed menu bar agent app on macOS 26+, with one window containing Devices, Projects and Logs.
- FR-2: The app must store a Tool Path for: Android SDK, adb, emulator, avdmanager, Xcode developer directory, Flutter, JDK, bundletool. Onboarding must suggest detected values; saved values must always win over detection.
- FR-3: The app must invoke tools only through their Tool Path.
- FR-4: The app must list Simulators, Emulators (running and not), and Physical Devices (iOS via devicectl, Android via adb), one row per Connection.
- FR-5: The app must refresh Devices only when the Devices section or menu is visible, or on request.
- FR-6: The app must boot, shut down, wipe, create and delete Simulators and Emulators; Emulators must be launched detached.
- FR-7: The app must pair (`adb pair`) and connect (`adb connect`) Android phones over Wi-Fi, from discovered phones or a manual `ip:port`.
- FR-8: The app must take screenshots and screen recordings of Simulators, Emulators, Android Physical Devices and Physical iPhones.
- FR-9: The app must open deep links on any Device and keep the last 20 per Project or globally.
- FR-10: The app must install `.apk`, `.aab`, `.app`, `.ipa` (picker or drop) and launch installed apps.
- FR-11: The app must add Projects only by explicit user selection or drop, and detect Flutter, native Android and native iOS Stacks.
- FR-12: The app must build Run Configurations from detected Stacks, from `tasks.json`, and from `launch.json` (translated to commands, ADR-0005), and must list unsupported entries with a reason.
- FR-13: The app must cache iOS schemes and Android variants per Project, detecting Android variants in the background.
- FR-14: The app must run Flutter commands in the Project folder and honor `dart.flutterSdkPath`.
- FR-15: Starting a Run Configuration that already has a Run on the same Device (or with no Device) from the same Worktree must restart it by default; starting an additional Run must be a secondary action.
- FR-16: Stopping a Run must send SIGTERM to its process group, then SIGKILL after 5 s.
- FR-17: Flutter Runs must use `flutter run --machine` and expose hot reload and hot restart.
- FR-18: On quit, the app must confirm, stop all Runs, and leave Virtual Devices running; after a crash it must offer to stop leftover Runs.
- FR-19: Each Run must have its own Log Stream; Device logs without a Run must default to app scope, with whole-Device scope as a separate action (not for Physical iPhones).
- FR-20: Each Log Stream must have its own Log Buffer, default 50 MB, configurable, dropping oldest lines first.
- FR-21: Each Log Stream must be switchable to a Log File under `~/Library/Logs/Cleat/`, exportable on demand, and listed in-app; Log Files older than the retention (default 7 days) must be deleted.
- FR-22: The menu must show active Runs (with stop and Flutter reload/restart), Run again, Device boot/shut down, active recordings, open window, settings, quit.
- FR-23: The app must find a Project's Worktrees through git, run it from the one the user picks, and keep what is remembered per Run Configuration apart for each Worktree.

## 5. Non-goals (out of scope for v1)

- Debugging: breakpoints, stepping, variables, debug adapters (ADR-0005).
- Reading the system log of Physical iPhones through reverse-engineered protocols (libimobiledevice, pymobiledevice3) (ADR-0002).
- Stack detection for Node, Python or other non-mobile projects (they run only as `tasks.json` tasks). See `docs/notes/future.md`.
- Android QR pairing; iOS pairing.
- Set location, light/dark appearance toggle, Android Wi-Fi/data toggle.
- Keyboard shortcuts.
- Scanning disk folders for Projects.
- Distribution: Mac App Store, notarized DMG, auto-update (ADR-0003). Now requested, without them: install and update by curl or Homebrew, see `prd-install.md` and ADR-0010.
- CLI or MCP server for agents (launchdot has one). Now requested: see `prd-cli.md`.
- Creating, moving or removing Worktrees, and switching a branch in a folder (US-036).
- Keeping Runs alive after quit or re-attaching to them (ADR-0006).
- Merging two Connections of the same handset into one Device.

## 6. Design considerations

**Source of the guidance:** `ui-ux-pro-max` (configured in `tasks/.prd-generator.json`), queried with `--design-system --density 8 --variance 2 --motion 2` plus the `swiftui` stack and `ux` domain. Its output targets web pages (landing-page pattern, Google Fonts, GSAP motion); those parts do not apply to a native macOS app and were dropped. Kept: dense layout, minimal motion, dark/light parity, a "run green" accent, monospace for logs, UX rules below. App inspiration reference: [seesaw.website](https://www.seesaw.website/) (curated web design gallery; use its Developer Tools and Productivity categories for mood only, not for copying any product). Launchdot's identity (moon dot, its palette and fonts) is not reused (ADR-0001).

**Style and visual direction**

- Nautical (ADR-0008): standard SwiftUI controls and `NavigationSplitView`, with a solid petrol sidebar, sand content and paper cards. The same style in the window and in the menu bar popover (a `MenuBarExtra` in window style). Quiet and dense, with one accent.
- Popover: the header has the app icon of the active appearance, the version and a summary. A Run card says its state on a band in the state's color; a Device that is up or on its way tints its whole row. Every item washes in the accent under the pointer and does its action on a click anywhere on it: a Device row does what its button does (a Physical Device opens the Devices section), a Run card opens its log, a recording row stops it, and the Boot row opens the list. The body scrolls with no scroll bar, with a fade while there is more below.
- Information-dense rows (density 8/10): compact list rows, secondary text for metadata.
- Motion minimal (2/10): only state changes (row progress, reload result). No decorative animation. Respect Reduce Motion: replace transitions with crossfade or none. Extended on 2026-12-18 with Apple's Motion guidelines: see `docs/design-system.md#motion`.
- Anti-patterns to avoid: custom-drawn controls replacing native ones; oversized "hero" typography; color as the only state indicator; emoji as icons; light-only or dark-only design.

**Color palette**

- Follow system appearance (Light and Dark). Surfaces and accents are the Nautical tokens of `Core/Design/Palette.swift` (sand, paper, petrol, accent), each with a light and a dark value; text uses system semantic styles.
- One accent for "running / success": the `good` token, a rope green (`#2E9F4F` light, `#3DD68C` dark). The app accent is petrol (`#145A6B`, `#2FB6C9` dark).
- Destructive / failed: the `bad` token.
- Starting / in progress: the `warn` token.
- No hard-coded hex in views; colors are tokens defined once in `Core/Design/` (`StateStyle` for Run and Device states). Platform identity: `ios` blue and `android` green, at the same visual weight.

**Typography**

- UI: system font (SF Pro) at standard macOS sizes; no bundled fonts.
- Logs, IDs, commands, paths: system monospaced font (SF Mono via `.monospaced()`), one size step smaller than body, adjustable in Settings.
- Hierarchy by weight and secondary color, not by size jumps.

**UX rules to enforce (add to acceptance criteria of UI stories)**

- Every state is shown by shape/icon plus text, not color alone (run state, Device state, error lines).
- Every list has an empty state that says what is missing and offers the next action (e.g. no Projects → "Add Project…").
- Every action that takes > 300 ms shows progress on the item it affects; failures show the tool's error text and keep the UI usable.
- Destructive actions (wipe, delete, stop all on quit) require confirmation naming the target.
- Selected sidebar section and selected row are clearly indicated.
- All icon-only buttons have help tooltips and accessibility labels; VoiceOver order follows visual order.
- Large lists (Devices, Runs, log lines) are virtualized; updates are batched.
- Pointer targets follow macOS control sizes (no custom tiny hit areas). Mobile-only rules from the skill (safe areas, 44 pt touch targets, haptics) do not apply.

**Existing components to reuse**

- No codebase yet. Use SwiftUI system components: `MenuBarExtra` (menu), `NavigationSplitView`, `List`, `Table`, `Form`/`Settings` scene, `.searchable`, `ContentUnavailableView` (empty states), `ProgressView`, `.confirmationDialog`, `.fileImporter` / `.dropDestination`, SF Symbols for icons.
- Log viewer: evaluate SwiftUI `List` versus an AppKit `NSTableView` / `NSTextView` wrapped in `NSViewRepresentable` against the US-029 load target; pick by measurement.

**Mockups:** none yet.

## 7. Technical considerations

- **Reuse from launchdot (MIT, ADR-0001):** only core device code: tool wrappers and parsers for simctl, adb, avdmanager, devicectl (`DeviceActions/*Client.swift`, `*Parser.swift`). Every feature is written from scratch. Its plans `01-core-run-engine`, `03-flutter-daemon-devices`, `05-sessions-logs`, `09-command-provider` are read as reference only.
- **Process model:** Runs and Log Streams are child processes in their own process group (so stop reaches `gradlew`/`flutter` children). Virtual Devices are spawned detached. Output read asynchronously, decoded as UTF-8 with replacement, split into lines, batched to the UI (e.g. every 100 ms).
- **Known parser gotchas (from launchdot):** `adb devices -l` prints daemon notices before the header; `adb emu avd name` ends with `OK` and CRLF; `adb shell am start` exits 0 on failure.
- **JSON with comments:** `.vscode/*.json` are JSONC; strip comments and trailing commas before decoding.
- **Persistence:** settings, Projects, caches (schemes, variants, Device list), deep link history, and Run PIDs stored in Application Support; Log Files in `~/Library/Logs/Cleat/`.
- **Performance:** nothing runs while idle (no polling when neither menu nor window is visible). Target: idle CPU ~0%, launch to menu ready < 1 s (targets, to be measured).
- **This Mac (2026-12-09):** macOS 27.2.1, Xcode 27.2, Flutter 3.50.2 via puro behind `~/.spmx/shims/flutter`, Android SDK at `~/Library/Android/sdk` (`emulator` not on `PATH`), JDKs: Homebrew openjdk 26 and Android Studio JBR, bundletool not installed.

## 8. Success metrics

- Android Studio and Xcode are no longer opened just to boot a Virtual Device, connect a phone, or read logs (self-reported after 2 weeks of use).
- First Wi-Fi connect of an Android phone < 30 s; reconnect = 1 click.
- From menu: re-run last Run Configuration = 1 click; Flutter hot reload = 1 click.
- Log viewer keeps up with 2,000 lines/s without visible lag at a 50 MB buffer.
- Idle Cleat uses ~0% CPU with the window closed.

## 9. Open questions

1. **Flutter shim resolution [answered 2026-12-10: no].** `~/.spmx/shims/flutter` reported the `stable` SDK inside a Project whose `.puro.json` pins `personal`. A Project's own SDK is honored only through `dart.flutterSdkPath` in its `.vscode/settings.json`.
2. **Local Network permission [unverified]:** does `adb mdns services` (child of Cleat) trigger or get blocked by macOS Local Network privacy? Affects US-008.
3. **`devicectl --console` scope [unverified]:** does it include `os_log` / `Logger` output or only stdout/stderr? Sets expectations for US-026 and US-031.
4. **`devicectl device capture screen-record` stop [partly verified]:** `--destination` and optional `--duration` exist (Xcode 27.2); whether SIGINT finalizes an open-ended recording is untested. Affects US-011.
5. **Bundle identifier and repo name** for Cleat (e.g. reverse-DNS under the user's GitHub handle).
6. **Log viewer implementation: decided (2026-12-10).** `NSTableView`. At 250k lines one batch update takes 6 ms, against 60 ms for SwiftUI `List`. At 2,000 lines/s into a full 50 MB buffer the app uses about 35% of one core and stays responsive.
7. **Device logs per Project app:** for "Show app logs…" with a Project's app, which bundle ID / package is used when a Project has several flavors? Proposal: the one of the last Run's flavor, else ask.
