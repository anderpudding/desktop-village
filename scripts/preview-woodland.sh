#!/usr/bin/env bash
# Show 1...8 research art using a disposable village and a dummy Trash folder.
# Build a development .app first with scripts/bundle.sh. No real save or wallpaper is changed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/DesktopVillage.app"
BIN="$APP/Contents/MacOS/VillageApp"
case "${1:-cycle}" in
    cycle) ART_LEVEL=1; CYCLE=1 ;;
    [1-8]) ART_LEVEL="$1"; CYCLE=0 ;;
    *) echo "Usage: bash scripts/preview-woodland.sh [1-8|cycle] [village-level 1-8] [dawn|day|sunset|night]" >&2; exit 2 ;;
esac
VILLAGE_LEVEL="${2:-4}"
case "$VILLAGE_LEVEL" in
    [1-8]) ;;
    *) echo "Village level must be 1...8" >&2; exit 2 ;;
esac
SKY="${3:-sunset}"
case "$SKY" in
    dawn|day|sunset|night) ;;
    *) echo "Sky must be dawn, day, sunset or night" >&2; exit 2 ;;
esac
if [[ ! -x "$BIN" ]] || ! LC_ALL=C grep -q DV_DEMO_SNAPSHOT "$BIN"; then
    echo "preview-woodland.sh: build a development app with 'bash scripts/bundle.sh' first" >&2
    exit 1
fi

PREVIEW_DIR="$(mktemp -d "${TMPDIR:-/private/tmp}/desktop-village-preview.XXXXXX")"
mkdir -p "$PREVIEW_DIR/Trash"
/usr/bin/open -n "$APP" \
    --env "DV_DEMO_LEVEL=$VILLAGE_LEVEL" \
    --env DV_DEMO_LEADER=mystic \
    --env "DV_DEMO_RESEARCH_ART=$ART_LEVEL" \
    --env "DV_DEMO_RESEARCH_CYCLE=$CYCLE" \
    --env "DV_DEMO_SKY=$SKY" \
    --env DV_DEMO=1 \
    --env "DV_DATA_DIR=$PREVIEW_DIR" \
    --env "DV_TRASH_DIR=$PREVIEW_DIR/Trash" \
    --stdout "$PREVIEW_DIR/stdout.log" \
    --stderr "$PREVIEW_DIR/stderr.log"
echo "Opened woodland village $VILLAGE_LEVEL; sky: $SKY; research art: level $ART_LEVEL, cycle=$CYCLE (every 5 seconds). Quit from the house menu when done."
echo "Preview logs: $PREVIEW_DIR"
