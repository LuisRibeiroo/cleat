# Distribution by GitHub Releases, a curl installer and a Homebrew tap

Supersedes the "no distribution" half of ADR-0003 (the app stays unsandboxed and personal in scope). Cleat is installed and updated from the command line, in two ways that read the same release (`tasks/prd-install.md`):

- **curl:** `scripts/install.sh` downloads `Cleat.zip` from the latest GitHub Release, checks its SHA-256, replaces `Cleat.app` and links `~/.local/bin/cleat`. Running it again updates.
- **Homebrew:** a cask in the shared tap `LuisRibeiroo/homebrew-tap` (`luisribeiroo/tap`, which also holds formulae of other projects) installs the same zip and puts `cleat` on the `PATH`. `brew upgrade --cask cleat` updates.

`scripts/release.sh` is the only way a release is made: it builds Release, packs `Cleat.zip` and `Cleat.zip.sha256`, creates the tag and the GitHub Release, and writes the cask into the tap. The version is `MARKETING_VERSION` in the Xcode project, which the app and the `cleat` command share (`cleat --version`).

## Signing

The app is signed ad hoc and not notarized: this Mac holds Apple Development and Apple Distribution certificates only, and notarization needs a Developer ID Application certificate. macOS checks an app with the quarantine flag; a file fetched with `curl` has none, and the cask removes it in `postflight`, so both paths open the app without a Gatekeeper dialog. A zip downloaded by a browser would be refused until `xattr -dr com.apple.quarantine Cleat.app`; the documents do not offer that route.

## In-app update

Settings › Updates has **Check for updates automatically**, on by default. While it is on, Cleat asks the GitHub API for `releases/latest` on launch and once a day. A newer release puts a badge on the menu bar icon (after the Run states, which rank first), a row in the popover, and a question: install now, or later. Off, nothing is checked by itself; **Check Now** still works.

- The install is Cleat's own, no package: it downloads `Cleat.zip` and `Cleat.zip.sha256` from the release, refuses a mismatch, unpacks, checks that the app is Cleat at that version with a valid signature, then a detached script waits for Cleat to quit, swaps `Cleat.app` (the old one comes back if the swap fails) and opens it. Only `https://github.com` URLs are followed.
- The question lists the Runs that stop. After the user agrees, quitting does not ask a second time.
- A copy installed by Homebrew (a `Caskroom/cleat` folder exists) is never replaced by the app: the question offers `brew upgrade --cask cleat` to copy, so only one tool owns `Cleat.app`.
- A folder the user cannot write to (for example `/Applications` owned by root) fails before downloading, and points at the curl line.

## Considered Options

- Build from source in a Homebrew formula: rejected, it needs Xcode on the target Mac and minutes of compile per update; a cask installs the built app.
- Notarized DMG with a Developer ID: rejected for now, no such certificate; revisit if the app gains users who do not use `curl` or Homebrew.
- Sparkle: rejected. It needs an appcast and an EdDSA key per release, and it was not checked against an ad hoc signed, not notarized app. The in-app update below reads the same GitHub release instead.
- In-app updates: first rejected because an update ends the running Runs (ADR-0006). Accepted later (2026-12-16) on one condition: the app never installs without asking, and the question names the Runs that stop. See "In-app update".
- A tap inside the app repository: rejected, a tap must be a repository named `homebrew-<name>`.
- A tap only for Cleat (`homebrew-cleat`): rejected, `luisribeiroo/tap` already exists and one tap for all projects means one `brew tap` and one trust decision.

## Consequences

- The release assets keep fixed names (`Cleat.zip`, `Cleat.zip.sha256`), so `releases/latest/download/Cleat.zip` always points at the newest build.
- The release is universal (arm64 and x86_64), for macOS 26 or later.
- An update quits Cleat and so ends its Runs. `install.sh` refuses while a Run is active unless `--force`; the cask quits the app on upgrade without asking, and the documents say so.
- `install.sh` refuses to run over a Homebrew install and points at `brew upgrade`, so the two never fight over `Cleat.app`.
- Anyone installing runs a script from the repository: the script is short, checks the download and writes only to the app folder and `~/.local/bin`.
