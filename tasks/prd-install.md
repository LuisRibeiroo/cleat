# PRD: Install and update Cleat

Status: built and tested against a local release; not published (needs the GitHub repositories, see section 6). Decision record: ADR-0010.

## 1. What and why

Today Cleat is built by hand with Xcode. To give the `cleat` command to agents and to keep both current, one command must install the app and the command, and one command must update them, on any Mac with macOS 26 or later.

## 2. Goals

1. **Install in one line**, by curl or by Homebrew, with the app in `/Applications` and `cleat` on the `PATH`.
2. **Update in one line**: the same curl line, or `brew upgrade --cask cleat`.
3. **Safe to run**: the download is checked against a published SHA-256; an update never ends a Run without `--force`; nothing outside the app folder and `~/.local/bin` is touched.
4. **One release process**: `scripts/release.sh` is the only way to publish, and the version has one source.

## 3. The two paths

| | curl | Homebrew |
|---|---|---|
| Install | `curl -fsSL …/scripts/install.sh \| bash` | `brew install --cask luisribeiroo/tap/cleat` |
| Update | the same line | `brew upgrade --cask cleat` |
| Pin a version | `… \| bash -s -- --version X.Y.Z` | not offered (the tap carries the latest) |
| Uninstall | `… \| bash -s -- --uninstall` | `brew uninstall --cask cleat` |
| The `cleat` command | linked to `~/.local/bin/cleat` | linked into the Homebrew `bin` |
| Active Runs | refuses unless `--force` | quits the app without asking |

`install.sh` stops when Homebrew owns the install and says to use `brew upgrade`. It leaves a file that is not a link at `~/.local/bin/cleat` alone, and removes only a link that points into the app it removes.

## 4. Release

`scripts/release.sh`: checks a clean tree and an unused tag, builds Release (universal), verifies the signature and that `cleat --version` equals `MARKETING_VERSION`, packs `Cleat.zip` and `Cleat.zip.sha256`, renders `scripts/templates/cleat.rb` into the cask, tags `vX.Y.Z`, creates the GitHub Release and commits the cask to the tap. `--no-publish` stops after packing.

## 5. Tests

- `scripts/test-install.sh` (after `scripts/release.sh --no-publish`) runs `install.sh` against a local server with the real release, in temporary folders: fresh install, signature, no quarantine flag, second run (already installed), explicit version (update in place, no leftover copy), a file in the way of the link, uninstall, uninstall when absent, no-link, checksum mismatch (refuses, installs nothing), unreachable server.
- The release builds universal, passes `codesign --verify --deep --strict`, and the packed `cleat --version` matches.
- Active-Run guard of `install.sh` (a helper that reports a running Run).
- The cask passes `brew style`, and installs and uninstalls from a local tap (done by hand with a throwaway tap and `--appdir`): the app lands without a quarantine flag (Homebrew sets it, the cask's `postflight_steps` removes it), `cleat` is linked into the Homebrew `bin`, `install.sh` then refuses and points at `brew upgrade`.
- Homebrew 7 asks for tap trust: `brew install --cask luisribeiroo/tap/cleat` (fully qualified) trusts that one cask, which is why the documents give that form.

## 6. Open: needs the user

- Done: `LuisRibeiroo/cleat` (public: `curl` and `releases/latest/download` need it) is on GitHub with release v0.1.0, and the cask lives in the shared tap `LuisRibeiroo/homebrew-tap` (`Casks/cleat.rb`, next to the formulae of other projects).
- A Developer ID Application certificate would allow notarization and drop the quarantine workaround; not available now.
- The app checks and installs updates itself (section 7). `cleat` has no update check yet; `docs/notes/future.md`.

## 7. Updates inside the app

Decision record: ADR-0010, "In-app update".

- Settings › Updates: **Check for updates automatically** (on by default) and **Check Now**. Off means no check by itself.
- A newer release adds a badge to the menu bar icon and an "Update to X…" row in the popover; a version is offered once per launch with a confirmation that lists the Runs that will stop.
- Homebrew installs only get the `brew upgrade --cask cleat` command; the curl and manual installs are replaced by the app.
- Tests: version and release parsing and the checksum in full; the check, the Homebrew guard and the installer's refusals (checksum, wrong app, wrong version, bad signature, unwritable folder) basic. The swap script was run against fake apps by hand; a full update from a published newer release has not been run.
