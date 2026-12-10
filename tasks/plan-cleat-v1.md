# Cleat v1: implementation plan in waves

Source: [`prd-master.md`](prd-master.md) → [`prd-cleat-v1.md`](prd-cleat-v1.md) (US-001…US-035) · 2026-12-09

## How to execute

- One agent, one wave at a time, in the order below. No subagents unless the user asks.
- A wave is done when: the app builds with Swift 6 and no errors, the tests for the wave pass, UI stories are checked in Light and Dark, and the covered acceptance criteria are ticked in the PRD.
- A question unanswered for more than 15 minutes: take the recommended option, record it in [Decisions taken without the user](#decisions-taken-without-the-user), and report it at the end of the run.
- That rule never covers actions that destroy data or leave this Mac (wipe or delete a real Virtual Device, push, publish). Those wait.
- Manual checks that need the user's phone or a second Flutter environment are listed per wave and reported as not verified if they could not run.

## Execution order

Waves are grouped by Epic. The Epics are not run strictly one after another, because a Run (D) needs a Log Stream (E) from its first line.

| # | Wave | Stories | Needs |
|---|---|---|---|
| 1 | A1 Project skeleton and shell | US-001 | none |
| 2 | A2 Process engine and Tool Paths | US-002, US-003 | A1 |
| 3 | B1 Device list | US-004, US-009 | A2 |
| 4 | B2 Virtual Device lifecycle | US-005, US-006, US-007 | B1 |
| 5 | E1 Log engine and viewer | US-029, US-030 | A2 |
| 6 | C1 Projects and Stacks | US-016, US-018 | A2 |
| 7 | C2 Native detection | US-019, US-020 | C1 |
| 8 | C3 Run Configurations | US-017, US-021, US-022 | C2 |
| 9 | D1 Run lifecycle | US-023, US-024, US-028 | B1, C3, E1 |
| 10 | D2 Flutter Run | US-025 | D1 |
| 11 | D3 Native Runs | US-026, US-027 | D1 |
| 12 | B3 Wi-Fi connect | US-008 | B1 |
| 13 | B4 Capture and deep links | US-010, US-011, US-012 | B1, C1 |
| 14 | B5 Install and launch | US-013, US-014, US-015 | B1 |
| 15 | E2 Device logs | US-031, US-032 | E1, B5 (app list) |
| 16 | E3 Log Files | US-033, US-034 | E1, D1 |
| 17 | F1 Menu | US-035 | B2, B4, D2 |
| 18 | F2 Hardening | all | all |

Milestones: after wave 4 the app replaces Android Studio/Xcode for booting devices; after wave 11 it runs apps and shows their logs; after wave 18 v1 is complete.

## Epic A: App shell and setup

### Wave A1: skeleton and shell (US-001)

1. `git init`, `.gitignore` (Xcode, DerivedData, `.DS_Store`).
2. Hand-written `Cleat.xcodeproj` using folder-synchronized groups: app target + `CleatTests` (Swift Testing), Swift 6 language mode, macOS 26, `LSUIElement`, sandbox off.
3. Folders `Cleat/{UI,Data,Domain,Core}` per `AGENTS.md`; composition root in `Core/`.
4. `MenuBarExtra` with "Open Cleat", "Settings…", "Quit Cleat"; one `Window` with `NavigationSplitView` (Devices, Projects, Logs), each with an empty state; empty `Settings` scene.
5. Design tokens in `Core/Design/` (run state colors, spacing, sizes).
6. Verify: `xcodebuild build` and `test`; launch; screenshots in Light and Dark; close window keeps app running; no Dock icon with window closed.

### Wave A2: process engine and Tool Paths (US-002, US-003)

1. Read launchdot `CommandRunner`, `ProcessCommandRunner`, `ToolInvoker`, `JavaHomeResolver`; adapt with attribution header (MIT).
2. `ProcessService`: one-shot commands (stdout, stderr, exit code, timeout, cancel) and streaming children in their own process group; detached spawn.
3. `Command` primitive (running, error, result) and Application Support JSON store.
4. `ToolPath` model, `ToolDetectionService` (order from US-002), per-tool check command, `SettingsRepository` where the saved value wins (ADR-0004).
5. Onboarding view and Settings view sharing one row view; "Detect again"; missing-tool banner.
6. Tests: detection order, saved-wins, process timeout, process group kill.

## Epic B: Devices

### Wave B1: Device list (US-004, US-009)

1. Spike: capture real output of `simctl list -j`, `devicectl list devices -j`, `adb devices -l`, `emulator -list-avds` as test fixtures.
2. Port launchdot `SimctlParser`/`Client`, `AdbParser`/`Client`, `AvdParser`; write the `devicectl` list parser.
3. `Device` model (platform, kind, Connection, state); `DeviceRepository` merging sources, AVD-to-serial match, disk cache.
4. Devices view: grouped list, refresh on visible, "Copy ID" / "Copy Name", states with icon plus text.
5. Tests: full parser tests (daemon notices, CRLF `OK`), two Connections give two rows, one tool failing keeps the others.

### Wave B2: lifecycle (US-005, US-006, US-007)

1. Boot, shut down, cold boot, wipe commands; detached `emulator` launch with output to a file.
2. "New Simulator" and "New Emulator" sheets; delete with confirmation; arm64 images only.
3. Pending state on the row, stderr on failure.
4. Tests: exact arguments per action. Manual: boot and shut down only on throwaway devices created by the test (`cleat-tmp-*`); never wipe or delete the user's existing ones.

### Wave B3: Wi-Fi connect (US-008)

1. Spike for PRD Q2: `adb mdns services` from the app, observe the Local Network prompt.
2. Parser for mDNS services; pair, connect, manual `ip:port`; verbatim errors; iOS note.
3. Manual: needs the user's Android phone.

### Wave B4: capture and deep links (US-010, US-011, US-012)

1. Spike for PRD Q4: does SIGINT finalize `devicectl … screen-record`? Needs the iPhone.
2. Screenshot (file + clipboard), recording registry with elapsed time and finalize on quit, 3-minute Android limit.
3. Deep link sheet with 20-entry history; check `am start` output for `Error:`.

### Wave B5: install and launch (US-013, US-014, US-015)

1. Port `AppArtifact`, `AppInspector`, `BundletoolClient`, `InstallCoordinator` logic.
2. Picker and drop, compatible-Device chooser, install, installed app list, launch.
3. `.aab` disabled with reason when bundletool or JDK is missing (bundletool is not installed on this Mac).

## Epic C: Projects and Run Configurations

### Wave C1: Projects and Stacks (US-016, US-018)

1. Spike for PRD Q1: does the Flutter shim resolve the SDK from the working directory?
2. `Project` model and repository; add by picker or drop; Stack detectors; JSONC reader.
3. Projects view, "Re-detect", resolved Flutter SDK root and version.
4. Tests: detectors on temporary folder fixtures, JSONC (comments, trailing commas, `//` inside strings).

### Wave C2: native detection (US-019, US-020)

1. `xcodebuild -list -json` parser and cache with timestamp.
2. Gradle `tasks --group install` in the background, port `GradleFlavorParser`, `debug` offered meanwhile, last 20 lines on failure.
3. Tests: parsers from fixtures.

### Wave C3: Run Configurations (US-017, US-021, US-022)

1. `RunConfiguration` model (command, args, env, cwd, needs-Device, not-runnable reason).
2. Translators: Flutter-derived, `tasks.json` (with `dependsOn`), `launch.json` (ADR-0005), variable resolution.
3. List in the Project view. Full unit tests: this is critical code.

## Epic D: Runs

### Wave D1: Run lifecycle (US-023, US-024, US-028)

1. `Run` state machine, `RunRepository`; each Run gets a Log Stream from E1.
2. Start with Device chooser (remember last choice), stop (SIGTERM, 5 s, SIGKILL to the group), restart by default, "Start new Run" with warning.
3. Quit confirmation; PID record and leftover offer (match PID plus start time, so a reused PID is never killed).
4. Full unit tests with fake shell scripts.

### Wave D2: Flutter Run (US-025)

1. `flutter run --machine` protocol parser and writer; reload and restart; last reload duration.
2. Tests with a fake daemon script (launchdot `fake-daemon.sh` as reference).

### Wave D3: native Runs (US-026, US-027)

1. iOS: build, locate `.app`, read bundle ID, install, launch with console. Spike for PRD Q3 (`os_log` in `--console`).
2. Android: `install<Variant>`, `am start`, `logcat --pid` with re-attach.
3. Tests: command sequence and failure paths with a scripted runner.

## Epic E: Logs

### Wave E1: log engine and viewer (US-029, US-030)

1. `LogStream`, `LogBuffer` (byte cap, dropped-line count), batching at 100 ms, level parsing.
2. Spike for PRD Q6: measure SwiftUI `List` against `NSTableView` at 50 MB and 2,000 lines/s; pick by measurement.
3. Viewer: follow tail, "Jump to latest", filter, level filter, copy, clear, close; buffer cap in Settings.
4. Full unit tests for the buffer; load test with a flood script.

### Wave E2: Device logs (US-031, US-032)

1. Sources: `logcat --pid` with PID re-resolution, simulator `log stream` (ndjson), `flutter logs`, iPhone "Relaunch with console".
2. App chooser (default for a Project app: last Run's flavor, else ask; PRD Q7).
3. Whole-Device action, absent for Physical iPhones.

### Wave E3: Log Files (US-033, US-034)

1. Writer per stream, Export, Files list, read-only viewer, reveal in Finder.
2. Retention pruning on launch and daily, only `*.log` inside the configured Log Files folder.
3. Full unit tests for limits and pruning.

## Epic F: Menu

### Wave F1: quick actions (US-035)

Runs section, "Run again", Devices section, recordings, icon shape per state, cached-first open.

### Wave F2: hardening

Walk every PRD acceptance criterion and FR; measure idle CPU and launch time (§7); accessibility pass (labels, tooltips, VoiceOver order); README with launchdot credit (ADR-0001).

## Assumed answers to open questions

| Question | Assumption | Confirmed in |
|---|---|---|
| Q1 Flutter shim resolves per folder | yes; else the user sets `dart.flutterSdkPath` | C1 |
| Q2 Local Network | a usage description in `Info.plist` is enough | B3 |
| Q3 `devicectl --console` | stdout/stderr only | D3 |
| Q4 screen-record stop | SIGINT finalizes | B4 |
| Q5 bundle ID | `io.luisribeiroo.cleat` | A1 |
| Q6 log viewer | decided by measurement | E1 |
| Q7 app for Device logs | last Run's flavor, else ask | E2 |

## Decisions confirmed (2026-12-09)

- Bundle ID: `io.luisribeiroo.cleat` (chosen by the user).
- Xcode project: hand-written, folder-synchronized, no new dependency.
- Version control: `git init`, one local commit per wave, no push.

## Measurements (2026-12-10, Debug build, this Mac)

| Metric | Target (PRD §7) | Measured |
|---|---|---|
| Process start until the app can act | < 1 s | 0.16 to 0.21 s (3 launches) |
| Idle CPU, menu only | ~0% | 0.0% |
| Idle CPU, window open on Devices | ~0% | 0.0% |
| CPU with a Simulator whole-Device log stream | none set | about 4% |

## Not verified

These need hardware, a tool that is not installed, or a pointer on screen:

- Physical iPhone: screenshot, recording, deep link, install, launch, Run (US-026), console relaunch.
- Android phone: Wi-Fi pairing and connect (US-008).
- `.aab` install: `bundletool` is not installed.
- Drag and drop onto the window (Projects, builds).
- "Reveal in Finder" on a Log File.
- The 3-minute auto-stop of an Android recording.
- The menu bar menu and its icons as drawn, in Light and Dark. Their items were read from inside the app.
- The user's own Projects, and a second Flutter environment.

## Decisions taken without the user

None of them destroys data or leaves this Mac.

| Decision | Why | To undo |
|---|---|---|
| Child processes get the login shell's environment; Tool Paths still win | A GUI app has a bare `PATH`, so `gradlew` and Flutter would fail | `ShellEnvironment` |
| `xcrun` through `/usr/bin/xcrun` with `DEVELOPER_DIR` | Honors the Xcode Tool Path without another one | `ToolInvoker` |
| Xcode 27's `DeviceHub.app` opened when `Simulator.app` is absent | Xcode 27.2 no longer ships `Simulator.app` | Device boot code |
| iOS schemes limited to those with a scheme file | Otherwise package schemes flood the list | `OptionDetectionService` |
| Android application id read from `output-metadata.json` | Correct per variant, no Gradle parsing | `AndroidDriver` |
| `xcodebuild` never passes `-allowProvisioningUpdates` | It changes things in the Apple account | iOS Run driver |
| Stop ends the whole process tree; background tasks are not awaited | No orphans after a Run | Run session |
| `PYTHONUNBUFFERED=1` on Runs | Python output appeared only at exit | Run environment |
| Log viewer is `NSTableView` (Q6) | Decided by measurement | `LogTableView` |
| Q7: app for Device logs is asked, listing Project apps and installed apps | A "last Run flavor" memory was not built | `AppLogsViewModel` |
| Simulator app logs use `--level debug` | Otherwise app debug lines are missing | `DeviceLogDriver` |
| Multi-line `ndjson` messages are joined with ⏎ | One line per entry keeps filtering simple | `LogFormat` |
| Retention deletes only UUID-named `.log` files in the app's own layout | A chosen folder may hold other files | `LogFileStore` |
| The Log File viewer reads only the tail, up to the buffer cap | Bounded memory | `LogsViewModel` |
| With Runs active, quitting also stops log streams and recordings | No orphans | `AppDelegate` |
| Recordings are revealed in Finder when they finish | US-011 "revealed on completion" | `DeviceToolsViewModel` |
| Android launch uses `monkey --pct-syskeys 0` | Without it `monkey` exits 251 on an Emulator | `AppService` |
| Deep link history is global when opened from a Device | No Project in that context | `DeepLinkViewModel` |
| "Run again" without a ready last Device opens the Device chooser | Never starts on a Device the user did not pick | `MenuViewModel` |
| A failed Run keeps the menu icon in "failed" until its log is shown or it is dismissed | Otherwise the state clears unseen | `Run.isSeen` |
| The menu bar shows the Cleat glyph, with an SF Symbol badge beside it for starting, running and failed | US-035 asks for a different shape per state, and there is one glyph | `MenuViewModel.Icon.badge` |
| Integration tests are opt-in | They need booted Virtual Devices | `IntegrationSupport` |
| Debug-only launch arguments, including `--tool=` | Verifies the UI without touching real settings | `DebugTool` and `Debug*.swift` |
| Some waves share a commit (C, D, B3–B5) | Their files were built together | n/a |
