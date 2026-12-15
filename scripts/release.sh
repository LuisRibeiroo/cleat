#!/usr/bin/env bash
# Builds Cleat.app in Release, packs it, writes the Homebrew cask for it, and publishes both.
#
#   scripts/release.sh                 build, tag vX.Y.Z, create the GitHub release, update the tap
#   scripts/release.sh --no-publish    build and pack only; nothing leaves this Mac
#
# The version is MARKETING_VERSION of the Xcode project: raise it, commit, then release.
# The app is signed ad hoc (no Developer ID is available, so it is not notarized): the curl
# installer and the cask both place it without a quarantine flag. See ADR-0010.
set -euo pipefail

REPO="${CLEAT_REPO:-LuisRibeiroo/cleat}"
TAP_REPO="${CLEAT_TAP_REPO:-LuisRibeiroo/homebrew-cleat}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/build/release"
PUBLISH=1
ALLOW_DIRTY=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-publish) PUBLISH=0 ;;
    --allow-dirty) ALLOW_DIRTY=1 ;;
    --out) OUT="$2"; shift ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

die() { echo "error: $*" >&2; exit 1; }

cd "$ROOT"
if (( PUBLISH )); then
  command -v gh >/dev/null || die "gh is needed to publish (brew install gh)"
  [[ -z "$(git status --porcelain)" ]] || die "the working tree is not clean: commit first"
elif (( ! ALLOW_DIRTY )) && [[ -n "$(git status --porcelain)" ]]; then
  echo "note: the working tree is not clean; this build is not from a commit" >&2
fi

VERSION="$(xcodebuild -showBuildSettings -scheme Cleat -configuration Release 2>/dev/null \
  | awk '$1 == "MARKETING_VERSION" { print $3 }')"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "MARKETING_VERSION is '$VERSION', not X.Y.Z"
TAG="v$VERSION"
echo "Cleat $VERSION"

if (( PUBLISH )); then
  git rev-parse "$TAG" >/dev/null 2>&1 && die "tag $TAG exists: raise MARKETING_VERSION"
  gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1 && die "release $TAG exists on $REPO"
fi

# Only a folder this script made (or none) is emptied.
[[ ! -e "$OUT" || "$(basename "$OUT")" == release ]] || die "--out must be a new folder, or one named release"
rm -rf "$OUT"
mkdir -p "$OUT"
echo "Building (Release)…"
xcodebuild -scheme Cleat -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$OUT/derived" build -quiet >"$OUT/build.log" 2>&1 \
  || { tail -30 "$OUT/build.log" >&2; die "the build failed (log: $OUT/build.log)"; }

APP="$OUT/derived/Build/Products/Release/Cleat.app"
HELPER="$APP/Contents/Helpers/cleat"
[[ -d "$APP" ]] || die "no Cleat.app was built"
[[ -x "$HELPER" ]] || die "the command line is not in the app: $HELPER"
codesign --verify --deep --strict "$APP" || die "the signature of Cleat.app is not valid"
[[ "$("$HELPER" --version)" == "$VERSION" ]] || die "the command line says $("$HELPER" --version), not $VERSION"
echo "Architectures: $(lipo -archs "$HELPER")"

ZIP="$OUT/Cleat.zip"
ditto -c -k --keepParent "$APP" "$ZIP"
(cd "$OUT" && shasum -a 256 Cleat.zip >Cleat.zip.sha256)
SHA="$(awk '{ print $1 }' "$OUT/Cleat.zip.sha256")"

sed -e "s/@VERSION@/$VERSION/g" -e "s/@SHA256@/$SHA/g" -e "s#@REPO@#$REPO#g" \
  "$ROOT/scripts/templates/cleat.rb" >"$OUT/cleat.rb"
if command -v ruby >/dev/null; then ruby -c "$OUT/cleat.rb" >/dev/null || die "the cask is not valid Ruby"; fi

echo "Packed: $ZIP ($SHA)"
echo "Cask:   $OUT/cleat.rb"
(( PUBLISH )) || { echo "Not published (--no-publish)."; exit 0; }

echo "Publishing $TAG to ${REPO}…"
git tag "$TAG"
git push origin "$TAG"
gh release create "$TAG" "$ZIP" "$OUT/Cleat.zip.sha256" --repo "$REPO" --title "Cleat $VERSION" --generate-notes

echo "Updating the tap ${TAP_REPO}…"
TAP="$OUT/tap"
gh repo clone "$TAP_REPO" "$TAP" -- --quiet
mkdir -p "$TAP/Casks"
cp "$OUT/cleat.rb" "$TAP/Casks/cleat.rb"
git -C "$TAP" add Casks/cleat.rb
git -C "$TAP" commit -q -m "cleat $VERSION"
git -C "$TAP" push -q
echo "Done: brew upgrade --cask cleat, or re-run the curl installer."
