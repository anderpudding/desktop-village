#!/usr/bin/env bash
# Assemble and sign a .app bundle for a SwiftPM executable product.
#
#   scripts/bundle.sh [product]        product: VillageApp (default) | DVSpike
#
# Environment:
#   DV_BUNDLE_ID      base bundle id (default dev.desktopvillage.app; DVSpike appends .spike)
#   DV_SIGN_IDENTITY  codesign identity (default "-" = ad-hoc, no hardened runtime; prefer "Apple Development"
#                     so TCC grants such as Full Disk Access survive rebuilds)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCT="${1:-VillageApp}"
BASE_ID="${DV_BUNDLE_ID:-dev.desktopvillage.app}"
SIGN_IDENTITY="${DV_SIGN_IDENTITY:--}"

case "$PRODUCT" in
    VillageApp) APP_NAME="DesktopVillage"; BUNDLE_ID="$BASE_ID" ;;
    DVSpike)    APP_NAME="DVSpike";        BUNDLE_ID="$BASE_ID.spike" ;;
    *) echo "bundle.sh: unknown product '$PRODUCT' (expected VillageApp or DVSpike)" >&2; exit 2 ;;
esac

cd "$ROOT"
swift build -c release --product "$PRODUCT"
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="$ROOT/build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN_DIR/$PRODUCT" "$APP/Contents/MacOS/$PRODUCT"

plist="$(<"$ROOT/Resources/Info.plist")"
plist="${plist//'$(BUNDLE_ID)'/$BUNDLE_ID}"
plist="${plist//'$(EXECUTABLE)'/$PRODUCT}"
plist="${plist//'$(APP_NAME)'/$APP_NAME}"
printf '%s\n' "$plist" > "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# NOTE: --timestamp=none is for local dev builds only. Developer ID / notarized release builds
# must use a secure timestamp (--timestamp) instead.
SIGN=(codesign --force --timestamp=none --sign "$SIGN_IDENTITY")
# The hardened runtime only loads frameworks signed by the same team. An ad-hoc signature has no
# team, so an ad-hoc hardened app would crash while loading Sparkle.
[[ "$SIGN_IDENTITY" == "-" ]] || SIGN+=(--options runtime)

if [[ "$PRODUCT" == "VillageApp" ]]; then
    cp -R "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/"   # -R keeps the symlinks
    # Full path: other toolchains (e.g. conda) put their own install_name_tool first in PATH.
    /usr/bin/install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/$PRODUCT"

    # Inside-out: helpers, then the framework, then (below) the app.
    SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
    "${SIGN[@]}" "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
    "${SIGN[@]}" --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
    "${SIGN[@]}" "$SPARKLE/Versions/B/Autoupdate"
    "${SIGN[@]}" "$SPARKLE/Versions/B/Updater.app"
    "${SIGN[@]}" "$SPARKLE"
fi

"${SIGN[@]}" "$APP"
codesign --verify --deep --strict "$APP"
echo "bundle.sh: built $APP ($BUNDLE_ID, signed with '$SIGN_IDENTITY')"
