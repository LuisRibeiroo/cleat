# Physical device logs come only from developer tools' own output

On Physical Devices, logs come only from what the developer tools already stream: Flutter's log command, Android logcat, and the console of an app launched by Xcode's device tooling. We do not stream the iPhone system log ourselves through reverse-engineered protocols (libimobiledevice, pymobiledevice3), because those break between iOS releases and Apple offers no supported CLI for live device logs.

## Consequences

- Native iOS apps on a Physical Device show only stdout/stderr of a launch we start, not `os_log`/`Logger` output of an already-running app.
- Flutter apps on a physical iPhone are covered through Flutter's own tooling, which bundles its own libimobiledevice; we do not ship or manage it.
