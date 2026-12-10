# Tool Paths are owned by the user; detection only suggests

Every external tool's location is a user setting. During Onboarding the app detects likely locations (environment variables such as `ANDROID_HOME`, the login shell's PATH, `xcode-select -p`, standard install folders, version-manager shims such as puro or fvm) and offers them as the initial values. The user confirms or edits them, and can change any Tool Path at any time in settings. Once saved, the setting always wins: the app never silently replaces it with a newly detected value.

We chose this over launchdot's approach of capturing the login shell environment on every launch. A menu bar app launched from Finder does not get the shell PATH, tools like `emulator` are usually not on PATH anyway, and Flutter is often behind shims, so an explicit setting is predictable where automatic capture is not.

## Consequences

- If a saved Tool Path stops working (for example, the SDK moved), the app reports it and may offer the newly detected location, but changes nothing until the user accepts.
