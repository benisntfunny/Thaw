#!/usr/bin/env bash
#
# build-local.sh — Build a self-owned Thaw.app from source.
#
# This produces YOUR OWN build of Thaw, signed with YOUR identity, so you are
# never dependent on the upstream maintainer's release binaries or an acquirer.
#
# Usage:
#   ./build-local.sh                 # Release build, ad-hoc signed -> ./dist/Thaw.app
#   CONFIG=Debug ./build-local.sh    # Debug build
#   SIGN_ID="Thaw Local Signing" ./build-local.sh   # sign with a keychain identity
#   INSTALL=1 ./build-local.sh       # also copy the result into /Applications
#
# Signing notes:
#   * Default is ad-hoc ("-"). Ad-hoc works fine, BUT the code signature changes
#     on every rebuild, so macOS resets the app's Accessibility / Screen Recording
#     permissions each time you reinstall. You then have to re-grant them.
#   * For permissions that STICK across rebuilds, create a stable self-signed
#     code-signing certificate once (Keychain Access -> Certificate Assistant ->
#     "Create a Certificate", name it e.g. "Thaw Local Signing", Identity Type:
#     Self Signed Root, Certificate Type: Code Signing), then build with:
#         SIGN_ID="Thaw Local Signing" ./build-local.sh
#   * If you have an Apple Developer ID, pass its identity instead for a build you
#     could also notarize.

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${CONFIG:-Release}"
DERIVED="${DERIVED:-$PROJECT_DIR/.build-local}"
OUT_DIR="${OUT_DIR:-$PROJECT_DIR/dist}"
SIGN_ID="${SIGN_ID:--}"          # "-" = ad-hoc; or a keychain cert name
INSTALL="${INSTALL:-0}"

echo "▸ Project : $PROJECT_DIR"
echo "▸ Config  : $CONFIG"
echo "▸ Signing : $SIGN_ID"

xcodebuild \
  -scheme Thaw \
  -configuration "$CONFIG" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="$SIGN_ID" \
  DEVELOPMENT_TEAM="" \
  PROVISIONING_PROFILE_SPECIFIER="" \
  build

APP="$DERIVED/Build/Products/$CONFIG/Thaw.app"
if [[ ! -d "$APP" ]]; then
  echo "✗ Expected app not found at: $APP" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
rm -rf "$OUT_DIR/Thaw.app"
cp -R "$APP" "$OUT_DIR/Thaw.app"

echo "▸ Verifying signature..."
codesign --verify --verbose=2 "$OUT_DIR/Thaw.app"
codesign -dvv "$OUT_DIR/Thaw.app" 2>&1 | grep -E "Identifier|Signature|Authority" || true

echo "✓ Built: $OUT_DIR/Thaw.app"

if [[ "$INSTALL" == "1" ]]; then
  echo "▸ Installing to /Applications (quitting any running Thaw first)..."
  osascript -e 'tell application "Thaw" to quit' 2>/dev/null || true
  sleep 1; pkill -x Thaw 2>/dev/null || true; sleep 1
  rm -rf /Applications/Thaw.app
  cp -R "$OUT_DIR/Thaw.app" /Applications/Thaw.app
  open -a /Applications/Thaw.app
  echo "✓ Installed and launched /Applications/Thaw.app"
else
  echo "  To install: cp -R '$OUT_DIR/Thaw.app' /Applications/"
fi
