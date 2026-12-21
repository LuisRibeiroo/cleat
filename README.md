# Cleat

Personal macOS menu bar app for a mobile developer: boot Virtual Devices, run Projects
(Flutter, native Android, native iOS), read logs and capture screens without keeping
Android Studio or Xcode open.

It drives the tools already installed (`xcrun simctl`, `xcrun devicectl`, `xcodebuild`,
`adb`, `emulator`, `avdmanager`, `gradlew`, `flutter`, `bundletool`) and replaces none of them.

Unsandboxed and not notarized: installed from GitHub Releases ([ADR-0003](docs/adr/0003-personal-unsandboxed-no-distribution.md), [ADR-0010](docs/adr/0010-distribution-by-github-releases-curl-and-homebrew-tap.md)).

## Install and update

With curl (run it again to update; it stops if a Run is active, since quitting Cleat ends its Runs):

```bash
curl -fsSL https://raw.githubusercontent.com/LuisRibeiroo/cleat/main/scripts/install.sh | bash
```

With Homebrew:

```bash
brew install --cask luisribeiroo/tap/cleat
brew upgrade --cask cleat
```

The app also checks for a newer release on launch and once a day, and asks before it installs (a Homebrew copy is only told the `brew upgrade` command). Turn it off in Settings › Updates.

Both put `Cleat.app` in `/Applications` and the `cleat` command for agents on your `PATH`
(`cleat --version`, then `cleat doctor`). Uninstall: `install.sh --uninstall`, or
`brew uninstall --cask cleat`. The app is signed ad hoc, not notarized; install it with one
of the two commands above, not from a browser download.

Releases are made with `scripts/release.sh` (raise `MARKETING_VERSION` in the Xcode project first); `scripts/test-install.sh` tests the installer against a packed release.

## Set a project up for agents

In the project folder, run `cleat init`, or press **Set Up Agents…** on the Project in the window. Your agents then run the app and read its logs through Cleat. You are asked whether the guide goes in a separate `CLEAT.md` or inside an existing `AGENTS.md`, `CLAUDE.md` or `GEMINI.md`. Inside an agent, `cleat init` writes nothing and tells the agent what to change ([ADR-0012](docs/adr/0012-agent-setup-writes-only-for-a-person.md)).

## Requirements

- macOS 26 or later
- Xcode 26 or later
- For Android: the Android SDK and a JDK. For Flutter: a Flutter SDK. For `.aab`: `bundletool`.

## Build and test

```bash
xcodebuild -scheme Cleat -destination 'platform=macOS' -derivedDataPath build build
```

```bash
xcodebuild -scheme Cleat -destination 'platform=macOS' -derivedDataPath build test
```

The app is at `build/Build/Products/Debug/Cleat.app`. On first launch it suggests the
Tool Paths it detects; nothing is used until saved.

Integration tests are off by default. They need `TEST_RUNNER_CLEAT_INTEGRATION=1`, and the
Device ones only touch Virtual Devices whose name starts with `cleat-tmp`.

## Where things are

- [`CONTEXT.md`](CONTEXT.md): glossary
- [`docs/adr/`](docs/adr/): settled decisions
- [`tasks/prd-master.md`](tasks/prd-master.md): requirements
- App data: `~/Library/Application Support/Cleat`; Log Files: `~/Library/Logs/Cleat`

## Credits

Parsers for `simctl` and Android tool output
(`SimctlParser.swift`, `AndroidParsers.swift`) are adapted from [launchdot](https://github.com/Samuelbrandani/launchdot), MIT License,
Copyright (c) 2026 Samuel Brandani.

```text
MIT License

Copyright (c) 2026 Samuel Brandani

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
