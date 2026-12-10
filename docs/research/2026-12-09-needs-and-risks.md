# Cleat — needs and risks

Research note, 2026-12-09. Input for the grilling session. Glossary lives in `CONTEXT.md`, decisions in `docs/adr/`.

Legend: **[verified]** checked on this Mac (macOS 27.2.1, Xcode 27.2, Android SDK at `~/Library/Android/sdk`). **[ref]** read in launchdot source/spec. **[unverified]** belief, must be tested before relying on it.

## 1. What launchdot gives as reference

Launchdot (MIT, Swift 6, macOS 14+, `LSUIElement` agent app, Sparkle updates) is a *run your app* tool. Device management is a side feature.

Reusable ideas **[ref]**:

- Typed wrappers per tool: `SimctlClient`, `AdbClient`, `AvdManagerClient`, `DevicectlClient`, `BundletoolClient` over one `ToolInvoker`.
- Device action matrix (spec §6): boot/shutdown, cold boot, wipe, create/delete, screenshot, record, deep link, location, appearance, network toggle, install `.apk/.aab/.app/.ipa`, launch after install.
- Login-shell environment capture (`$SHELL -ilc env`, 10 s timeout) plus fallback PATH, because Finder-launched apps do not inherit shell PATH.
- Diagnostics panel: which tools are missing and which features that disables.
- Discovery only while someone looks (panel open); cached last device list on disk.
- One long-lived `adb` server, never restarted per call.
- Process scanning via libproc, not `ps`.
- Strict idle budgets: no timers or animation at rest.
- Parser gotchas: `adb devices -l` prints daemon notices before the header; `adb shell am start` exits 0 on failure, so output must be checked for `Error:`.

What launchdot does **not** do **[ref]**:

- **No device log streaming.** Its logs are only the stdout of its own `flutter run` / command sessions. No `logcat`, no iOS `log stream`, no physical iPhone syslog.
- No wireless pairing/connect flow (Android `adb pair` / `adb connect`, iOS network devices).
- Physical iOS actions limited to install + launch.

So: **logs and connect are the new, hard part.** Device listing and actions are a solved pattern to copy.

## 2. Capabilities needed

| Area | iOS simulator | Android emulator | Android physical | iOS physical |
|---|---|---|---|---|
| List | `xcrun simctl list -j` | `emulator -list-avds` + `adb devices -l` | `adb devices -l` / `adb track-devices` | `xcrun devicectl list devices -j` |
| Open / close | `simctl boot` + `open -a Simulator`, `simctl shutdown` | `emulator -avd X` (detached), `adb emu kill` | — | — |
| Manage | create/delete/erase, runtimes | `avdmanager` create/delete, wipe, cold boot | — | — |
| Connect | n/a | n/a | USB; Wi-Fi: `adb pair ip:port code`, `adb connect`, `adb mdns services` | USB; Wi-Fi after Xcode pairing |
| Logs | `simctl spawn <udid> log stream --style ndjson --predicate …` | `adb -s X logcat -v threadtime` | same as emulator | **no Apple CLI live stream** (see §3.1) |
| Actions | screenshot, record, openurl, location, appearance, install | screencap, screenrecord, `am start -d`, `geo fix`, uimode, install | most adb actions | install, launch, openURL, `capture` (screen) |

Current machine **[verified]**: 1 AVD (`Pixel_10_Pro`), 3 iOS simulators, 1 paired physical iPhone 11. `adb` on PATH; **`emulator` not on PATH** (only at `$ANDROID_HOME/emulator/emulator`). No libimobiledevice, no pymobiledevice3, no scrcpy installed.

## 3. Risks and open issues

### 3.1 Physical iPhone logs — highest risk

- `xcrun devicectl` (Xcode 27.2) has no syslog/log-stream subcommand **[verified]**. Subcommands: capture, copy, info, install, process, sysdiagnose, …
- `devicectl device process launch --console` bridges stdout/stderr of an app *it launches* **[verified flag exists]**. Does not capture `os_log`/`Logger` output **[unverified]**, nor apps already running.
- `log collect --device` produces an archive, not a live stream, and needs root **[unverified on 27.x]**.
- Third-party options: `idevicesyslog` (libimobiledevice, brew) or `pymobiledevice3 syslog live` (Python). Both depend on reverse-engineered Apple protocols that break between iOS releases **[unverified for iOS 27]**. Some pymobiledevice3 services need a root tunnel on iOS 17+.
- Console.app works but is not scriptable.

Consequence: either ship physical-iOS logs with an external dependency and a breakage risk, or scope it out of v1.

### 3.2 Distribution and sandbox

Spawning `xcrun`, `adb`, `emulator` is not possible from the App Sandbox. App must be non-sandboxed, Developer ID signed, notarized, distributed outside the Mac App Store (DMG/brew cask). Personal-only use can skip notarization.

### 3.3 Tool discovery

- GUI app gets launchd PATH, not shell PATH. `emulator`, `avdmanager`, `sdkmanager` usually never on PATH anyway **[verified for emulator]**. Resolve from `ANDROID_HOME` → `ANDROID_SDK_ROOT` → `~/Library/Android/sdk`; `avdmanager` lives in `cmdline-tools/latest/bin` and needs a JDK (`JAVA_HOME`; launchdot has `JavaHomeResolver`).
- Multiple Xcodes: `xcrun` follows `xcode-select`; simulators/runtimes differ per Xcode.
- Multiple `adb` binaries (Homebrew vs SDK vs Android Studio) cause `adb server version doesn't match this client; killing...` loops. Must use one binary, ideally the SDK one Android Studio also uses.

### 3.4 Child process lifetime

- `emulator -avd` started as a child dies or gets orphaned oddly when the app quits or crashes. Needs a detached launch (new session/process group, stdio to file) so emulators survive app restarts.
- `simctl boot` is headless; showing the window needs `open -a Simulator --args -CurrentDeviceUDID <udid>`.
- Log streams (`logcat`, `log stream`) are long-lived children: must be killed on app quit, device disconnect, and panel close, or they leak.

### 3.5 Device identity

- One physical Android device can appear twice (USB serial + Wi-Fi `ip:port` or mDNS `adb-XXXX._adb-tls-connect._tcp`).
- iOS physical has a hardware UDID and a CoreDevice identifier; simctl UDIDs are different namespace.
- Emulator serial (`emulator-5554`) changes per boot; stable key is the AVD name (`adb emu avd name`).
- Needs a stable identity model so history, favorites, and open log windows survive reconnects.

### 3.6 Change detection

- `adb track-devices` gives push events **[unverified exact output format here]**.
- `simctl` and `devicectl` have no watch mode → poll on demand, or trigger refresh from IOKit USB attach/detach notifications.
- Polling while idle breaks the "nothing runs at rest" budget launchdot enforces. Decide: refresh only while the panel is open?

### 3.7 Log volume

- `logcat` and iOS `log stream` easily do thousands of lines/sec. Needs filtering at source (logcat filterspec, `--pid` via `pidof <package>`; iOS `--predicate 'subsystem == …'` / `process == …`), ring buffer in memory, batched UI updates, virtualized list.
- Unfiltered iOS simulator `log stream` is extremely noisy; app-scoped filter should be the default.
- Persisting to disk: size caps and pruning (launchdot: 7 days).
- `--pid` filter breaks when the app restarts (new PID). Need re-resolution or package-level filtering.

### 3.8 Wireless connect

- Android 11+ wireless debugging needs pairing code + port from the phone screen, then connect port (different from pair port). QR pairing uses mDNS.
- macOS Local Network privacy may prompt or block mDNS discovery from the app's process tree **[unverified]**.
- iOS wireless requires one-time pairing via Xcode/Finder; app can only list what CoreDevice already knows.

### 3.9 Overlap / build-vs-reuse

- Launchdot already covers listing, boot, actions, install, menu bar, MCP/CLI. It is MIT. Forking or contributing a "Logs" + "Connect" feature may be cheaper than a new app.
- MiniSim (menu bar sim/emulator launcher) exists **[unverified current state]**. Neither does device logs.

### 3.10 Platform floor

Mac is on macOS 27. Choosing a recent floor (e.g. 15+) unlocks newer SwiftUI `MenuBarExtra(.window)` behaviour and Observation; older floor only matters if others will use it.
