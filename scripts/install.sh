#!/usr/bin/env bash
# Installs or updates Cleat, and links its `cleat` command for agents.
#
#   curl -fsSL https://raw.githubusercontent.com/LuisRibeiroo/cleat/main/scripts/install.sh | bash
#   curl -fsSL …/install.sh | bash -s -- --version 0.2.0      a given version
#   curl -fsSL …/install.sh | bash -s -- --uninstall
#
# Run it again to update. It refuses while a Run is active (quitting Cleat ends its Runs), unless
# --force. Options: --version X.Y.Z, --app-dir DIR (default /Applications, else ~/Applications),
# --bin-dir DIR (default ~/.local/bin), --no-link, --force, --uninstall.
# Environment: CLEAT_REPO (owner/name), CLEAT_BASE_URL (where Cleat.zip is served; for tests).
set -euo pipefail

REPO="${CLEAT_REPO:-LuisRibeiroo/cleat}"
VERSION=""
APP_DIR=""
BIN_DIR="$HOME/.local/bin"
LINK=1
FORCE=0
UNINSTALL=0

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version) VERSION="${2:?--version needs X.Y.Z}"; shift ;;
    --app-dir) APP_DIR="${2:?--app-dir needs a folder}"; shift ;;
    --bin-dir) BIN_DIR="${2:?--bin-dir needs a folder}"; shift ;;
    --no-link) LINK=0 ;;
    --force) FORCE=1 ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
  shift
done

[[ "$(uname -s)" == Darwin ]] || die "Cleat is a macOS app"
MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
(( MAJOR >= 26 )) || die "Cleat needs macOS 26 or later (this is $(sw_vers -productVersion))"

if [[ -z "$APP_DIR" ]]; then
  if [[ -w /Applications ]]; then APP_DIR=/Applications; else APP_DIR="$HOME/Applications"; fi
fi
APP="$APP_DIR/Cleat.app"
LINK_PATH="$BIN_DIR/cleat"

if command -v brew >/dev/null 2>&1 && brew list --cask cleat >/dev/null 2>&1; then
  die "Cleat is installed by Homebrew: update it with 'brew upgrade --cask cleat'"
fi

# Quitting Cleat ends its Runs (ADR-0006), so an update waits for a quiet moment.
active_runs() {
  [[ -x "$APP/Contents/Helpers/cleat" ]] || { echo 0; return; }
  # No match is the normal case: grep exits 1 then, which must not stop the script.
  { "$APP/Contents/Helpers/cleat" runs --no-launch --json 2>/dev/null || true; } \
    | { grep -o '"state":"\(running\|starting\)"' || true; } | wc -l | tr -d ' '
}

is_running() { pgrep -x Cleat >/dev/null 2>&1; }

quit_app() {
  is_running || return 0
  osascript -e 'tell application id "io.luisribeiroo.cleat" to quit' >/dev/null 2>&1 || true
  for _ in $(seq 1 40); do is_running || return 0; sleep 0.25; done
  die "Cleat did not quit; quit it and run this again"
}

guard_runs() {
  local active
  active="$(active_runs)"
  if (( active > 0 && FORCE == 0 )); then
    die "$active Run(s) are active and would end when Cleat quits. Stop them, or use --force."
  fi
}

remove_link() {
  # Only a link into this app; anything else at that path is the user's.
  if [[ -L "$LINK_PATH" && "$(readlink "$LINK_PATH")" == "$APP/Contents/Helpers/cleat" ]]; then
    rm "$LINK_PATH"
  fi
}

if (( UNINSTALL )); then
  [[ -d "$APP" ]] || die "Cleat is not at $APP"
  guard_runs
  quit_app
  remove_link
  rm -rf "$APP"
  say "Removed $APP. Its data stays in ~/Library/Application Support/Cleat."
  exit 0
fi

if [[ -n "$VERSION" ]]; then
  BASE="${CLEAT_BASE_URL:-https://github.com/$REPO/releases/download/v$VERSION}"
else
  BASE="${CLEAT_BASE_URL:-https://github.com/$REPO/releases/latest/download}"
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

say "Downloading Cleat${VERSION:+ $VERSION}…"
curl -fsSL --retry 2 -o "$WORK/Cleat.zip" "$BASE/Cleat.zip" || die "could not download $BASE/Cleat.zip"
curl -fsSL --retry 2 -o "$WORK/Cleat.zip.sha256" "$BASE/Cleat.zip.sha256" || die "could not download the checksum"
EXPECTED="$(awk '{ print $1 }' "$WORK/Cleat.zip.sha256")"
ACTUAL="$(shasum -a 256 "$WORK/Cleat.zip" | awk '{ print $1 }')"
[[ -n "$EXPECTED" && "$EXPECTED" == "$ACTUAL" ]] || die "the checksum does not match: the download is not what was released"

mkdir -p "$WORK/unpacked"
ditto -x -k "$WORK/Cleat.zip" "$WORK/unpacked"
NEW="$WORK/unpacked/Cleat.app"
[[ -x "$NEW/Contents/Helpers/cleat" ]] || die "the download has no Cleat.app with its command line"
NEW_VERSION="$("$NEW/Contents/Helpers/cleat" --version)"
OLD_VERSION=""
[[ -x "$APP/Contents/Helpers/cleat" ]] && OLD_VERSION="$("$APP/Contents/Helpers/cleat" --version 2>/dev/null || true)"

if [[ "$OLD_VERSION" == "$NEW_VERSION" && -z "$VERSION" ]]; then
  say "Cleat $NEW_VERSION is already installed at $APP."
  exit 0
fi

WAS_RUNNING=0
if [[ -d "$APP" ]]; then
  guard_runs
  is_running && WAS_RUNNING=1
  quit_app
fi

mkdir -p "$APP_DIR"
# The new copy is put next to the old one first, so a failure leaves the old one in place.
rm -rf "$APP.new" "$APP.old"
ditto "$NEW" "$APP.new"
[[ -d "$APP" ]] && mv "$APP" "$APP.old"
mv "$APP.new" "$APP"
rm -rf "$APP.old"
# A download by curl carries no quarantine flag; this covers a copy that came another way.
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

if (( LINK )); then
  mkdir -p "$BIN_DIR"
  if [[ -e "$LINK_PATH" && ! -L "$LINK_PATH" ]]; then
    say "note: $LINK_PATH is a file, not a link; left as it is. Call $APP/Contents/Helpers/cleat"
  else
    ln -sfn "$APP/Contents/Helpers/cleat" "$LINK_PATH"
    case ":$PATH:" in
      *":$BIN_DIR:"*) ;;
      *) say "note: $BIN_DIR is not on your PATH. Add: export PATH=\"$BIN_DIR:\$PATH\"" ;;
    esac
  fi
fi

if [[ -n "$OLD_VERSION" ]]; then say "Updated Cleat $OLD_VERSION → $NEW_VERSION at $APP"; else say "Installed Cleat $NEW_VERSION at $APP"; fi
if (( WAS_RUNNING )); then
  open -g "$APP"
  say "Cleat is running again in the menu bar."
else
  say "Open it with: open -a Cleat      Then check an agent's setup with: cleat doctor"
fi
