# Personal use, unsandboxed, no distribution

The app is for personal use and open source, built and run locally; there is no Mac App Store, notarized DMG or update channel. It runs outside the App Sandbox because it must spawn adb, emulator, xcrun and flutter, which the sandbox forbids.

Superseded in part by [ADR-0010](0010-distribution-by-github-releases-curl-and-homebrew-tap.md): the app is now installed and updated from GitHub Releases, by a curl installer or a Homebrew tap, still unsandboxed and not notarized.
