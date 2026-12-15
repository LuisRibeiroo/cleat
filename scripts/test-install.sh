#!/usr/bin/env bash
# Tests scripts/install.sh against a local server, in temporary folders: nothing is installed
# on this Mac. It needs a packed release: run `scripts/release.sh --no-publish` first.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RELEASE="${1:-$ROOT/build/release}"
INSTALL="$ROOT/scripts/install.sh"
[[ -f "$RELEASE/Cleat.zip" && -f "$RELEASE/Cleat.zip.sha256" ]] || { echo "no release in $RELEASE" >&2; exit 2; }

WORK="$(mktemp -d)"
PORT=$((20000 + RANDOM % 20000))
APPS="$WORK/apps"; BIN="$WORK/bin"
FAILED=0
SERVERS=()
cleanup() {
  for pid in "${SERVERS[@]:-}"; do
    [[ -n "$pid" ]] && { kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; }
  done
  rm -rf "$WORK"
}
trap cleanup EXIT

serve() { # folder port
  (cd "$1" && exec python3 -m http.server "$2" --bind 127.0.0.1 >/dev/null 2>&1) &
  SERVERS+=("$!")
  sleep 1
}

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; FAILED=1; }
check() { # description, command...
  local what="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$what"; else bad "$what"; fi
}
install() { CLEAT_BASE_URL="http://127.0.0.1:$PORT" "$INSTALL" --app-dir "$APPS" --bin-dir "$BIN" "$@"; }
version_of() { "$APPS/Cleat.app/Contents/Helpers/cleat" --version; }
EXPECTED="$("$(ditto -x -k "$RELEASE/Cleat.zip" "$WORK/ref" >/dev/null 2>&1; echo "$WORK/ref/Cleat.app/Contents/Helpers/cleat")" --version)"

serve "$RELEASE" "$PORT"

install >/dev/null 2>&1; check "fresh install exits 0" test $? -eq 0
check "the app is installed at the version released" test "$(version_of)" = "$EXPECTED"
check "the command is linked into the app" test "$(readlink "$BIN/cleat")" = "$APPS/Cleat.app/Contents/Helpers/cleat"
check "the signature is valid" codesign --verify --deep --strict "$APPS/Cleat.app"
check "no quarantine flag" bash -c "! xattr '$APPS/Cleat.app' | grep -q quarantine"

out="$(install 2>&1)"; check "a second run says it is already installed" grep -q "already installed" <<<"$out"

out="$(install --version "$EXPECTED" 2>&1)"; check "an explicit version updates in place" grep -q "Updated Cleat $EXPECTED" <<<"$out"
check "the update leaves no .old or .new copy" bash -c "[[ ! -e '$APPS/Cleat.app.old' && ! -e '$APPS/Cleat.app.new' ]]"

rm "$BIN/cleat"; echo mine >"$BIN/cleat"
install --version "$EXPECTED" >/dev/null 2>&1
check "a file that is not a link is left alone" test "$(cat "$BIN/cleat")" = mine
rm "$BIN/cleat"

install --uninstall >/dev/null 2>&1
check "uninstall removes the app" test ! -e "$APPS/Cleat.app"
check "uninstall removes its link" test ! -e "$BIN/cleat"
install --uninstall >/dev/null 2>&1; check "uninstall with nothing installed fails" test $? -ne 0

install --no-link >/dev/null 2>&1
check "--no-link installs without a link" bash -c "[[ -d '$APPS/Cleat.app' && ! -e '$BIN/cleat' ]]"
install --uninstall >/dev/null 2>&1

mkdir -p "$WORK/bad"; cp "$RELEASE/Cleat.zip" "$WORK/bad/"; echo "deadbeef  Cleat.zip" >"$WORK/bad/Cleat.zip.sha256"
BAD_PORT=$((PORT + 1)); serve "$WORK/bad" "$BAD_PORT"
out="$(CLEAT_BASE_URL="http://127.0.0.1:$BAD_PORT" "$INSTALL" --app-dir "$APPS" --bin-dir "$BIN" 2>&1)"; code=$?
check "a checksum mismatch is refused" test $code -ne 0
check "…with a message that says why" grep -q "checksum does not match" <<<"$out"
check "…and installs nothing" test ! -e "$APPS/Cleat.app"

out="$(CLEAT_BASE_URL="http://127.0.0.1:1" "$INSTALL" --app-dir "$APPS" --bin-dir "$BIN" 2>&1)"; code=$?
check "an unreachable server fails" test $code -ne 0
check "…and says what it could not download" grep -q "could not download" <<<"$out"

(( FAILED )) && { echo "Some checks failed."; exit 1; }
echo "All checks passed."
