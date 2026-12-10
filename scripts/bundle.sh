#!/usr/bin/env bash
# Assemble and sign a .app bundle for a SwiftPM executable product.
#
#   scripts/bundle.sh [product]        product: VillageApp (default) | DVSpike
#
# Environment:
#   DV_BUNDLE_ID      base bundle id (default dev.desktopvillage.app; DVSpike appends .spike)
#   DV_SIGN_IDENTITY  codesign identity (default "-" = ad-hoc, no hardened runtime; prefer "Apple Development"
#                     so TCC grants such as Full Disk Access survive rebuilds)
#   DV_VERSION        what people see, such as 1.2.0 (default 0.1.0)
#   DV_BUILD          what the updater compares, a whole number that only ever goes up (default 1)
#   DV_FEED_URL       where new versions are announced, https only (default none: the app never goes online)
#   DV_SPARKLE_KEY    public key the updates are signed with; needed with DV_FEED_URL
#   DV_RELEASE=1      build a copy for other people, as a "Developer ID" identity always does: for both kinds
#                     of Mac, and without the development switches (DV_DATA_DIR, DV_DEMO, ...)
#
# How to share the app: docs/release.md
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCT="${1:-VillageApp}"
BASE_ID="${DV_BUNDLE_ID:-dev.desktopvillage.app}"
SIGN_IDENTITY="${DV_SIGN_IDENTITY:--}"
VERSION="${DV_VERSION:-0.1.0}"
BUILD="${DV_BUILD:-1}"
FEED_URL="${DV_FEED_URL:-}"
SPARKLE_KEY="${DV_SPARKLE_KEY:-}"

fail() { echo "bundle.sh: $1" >&2; exit 2; }
warn() { echo "bundle.sh: WARNING: $1" >&2; }

case "$PRODUCT" in
    VillageApp) APP_NAME="DesktopVillage"; BUNDLE_ID="$BASE_ID" ;;
    DVSpike)    APP_NAME="DVSpike";        BUNDLE_ID="$BASE_ID.spike" ;;
    *) fail "unknown product '$PRODUCT' (expected VillageApp or DVSpike)" ;;
esac

[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] || fail "DV_VERSION '$VERSION' is not a version (expected something like 1.2.0)"
[[ "$BUILD" =~ ^[1-9][0-9]*$ ]] || fail "DV_BUILD '$BUILD' is not a whole number from 1 up"

# Both or neither, and as the app itself wants them (see UpdateFeed): it would silently not update otherwise.
AUTO_CHECKS=false
if [[ -n "$FEED_URL$SPARKLE_KEY" ]]; then
    [[ "$FEED_URL" =~ ^https://[A-Za-z0-9._~:/?%=+,@-]+$ ]] || fail "DV_FEED_URL '$FEED_URL' is not an https address"
    [[ "$SPARKLE_KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]] || fail "DV_SPARKLE_KEY is not a public key (44 characters, ends in '=')"
    AUTO_CHECKS=true
fi

IS_DEVELOPER_ID=false
[[ "$SIGN_IDENTITY" == "Developer ID"* ]] && IS_DEVELOPER_ID=true
IS_RELEASE=false
if [[ "$PRODUCT" == "VillageApp" ]]; then
    if [[ "$IS_DEVELOPER_ID" == true || "${DV_RELEASE:-}" == 1 ]]; then IS_RELEASE=true; fi
fi
if [[ "$IS_RELEASE" == true && "$AUTO_CHECKS" == false ]]; then
    warn "no DV_FEED_URL: this copy can never update itself"
fi

cd "$ROOT"
BUILD_ARGS=(-c release)
if [[ "$IS_RELEASE" == true ]]; then
    BUILD_ARGS+=(--arch arm64 --arch x86_64 -Xswiftc -DDV_RELEASE)
fi
swift build "${BUILD_ARGS[@]}" --product "$PRODUCT"
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"

APP="$ROOT/build/$APP_NAME.app"
BIN="$APP/Contents/MacOS/$PRODUCT"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN_DIR/$PRODUCT" "$BIN"

# The two flavours share a build folder, so make sure that the right one came out of it.
if [[ "$PRODUCT" == "VillageApp" ]]; then
    has_switches=false
    if LC_ALL=C grep -q DV_DEMO_SNAPSHOT "$BIN"; then has_switches=true; fi
    [[ "$has_switches" != "$IS_RELEASE" ]] || fail "wrong flavour of $PRODUCT in $BIN_DIR; run 'swift package clean' and try again"
fi

plist="$(<"$ROOT/Resources/Info.plist")"
plist="${plist//'$(BUNDLE_ID)'/$BUNDLE_ID}"
plist="${plist//'$(EXECUTABLE)'/$PRODUCT}"
plist="${plist//'$(APP_NAME)'/$APP_NAME}"
plist="${plist//'$(VERSION)'/$VERSION}"
plist="${plist//'$(BUILD)'/$BUILD}"
plist="${plist//'$(DV_FEED_URL)'/$FEED_URL}"
plist="${plist//'$(DV_SPARKLE_KEY)'/$SPARKLE_KEY}"
plist="${plist//'$(DV_AUTO_CHECKS)'/$AUTO_CHECKS}"
printf '%s\n' "$plist" > "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# Full path: other toolchains (e.g. conda) put their own install_name_tool first in PATH.
# SwiftPM leaves the path of this Mac's Xcode behind. Nothing must be loaded from there.
/usr/bin/otool -l "$BIN" | awk '$1 == "cmd" { rpath = $2 == "LC_RPATH" } rpath && $1 == "path" { sub(/^ *path /, ""); sub(/ \(offset [0-9]+\)$/, ""); print }' \
    | sort -u | while IFS= read -r path; do
    case "$path" in
        /usr/lib/swift | @*) ;;
        *) /usr/bin/install_name_tool -delete_rpath "$path" "$BIN" ;;
    esac
done

SIGN=(codesign --force --sign "$SIGN_IDENTITY")
# Notarization wants a time stamp from Apple's server. Development builds can do without one, and offline.
if [[ "$IS_DEVELOPER_ID" == true ]]; then SIGN+=(--timestamp); else SIGN+=(--timestamp=none); fi
# The hardened runtime only loads frameworks signed by the same team. An ad-hoc signature has no
# team, so an ad-hoc hardened app would crash while loading Sparkle.
if [[ "$SIGN_IDENTITY" == "-" ]]; then
    warn "ad-hoc signature: built WITHOUT the hardened runtime, and permissions such as Full Disk Access are lost with every build. Not for sharing. Set DV_SIGN_IDENTITY=\"Apple Development\"."
else
    SIGN+=(--options runtime)
fi

if [[ "$PRODUCT" == "VillageApp" ]]; then
    cp -R "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/"   # -R keeps the symlinks
    # Its license asks for a copy to go along.
    cp "$ROOT/.build/artifacts/sparkle/Sparkle/LICENSE" "$APP/Contents/Resources/Sparkle-LICENSE.txt"
    /usr/bin/install_name_tool -add_rpath "@executable_path/../Frameworks" "$BIN"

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

flavour="development"; [[ "$IS_RELEASE" == true ]] && flavour="release"
updates="no updates"; [[ "$AUTO_CHECKS" == true ]] && updates="updates from $FEED_URL"
echo "bundle.sh: built $APP ($BUNDLE_ID $VERSION ($BUILD), $flavour, $(/usr/bin/lipo -archs "$BIN"), $updates, signed with '$SIGN_IDENTITY')"
