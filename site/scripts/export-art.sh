#!/bin/bash
# Redraws site/public/art from the app. Needed only when the village's art or layout changes.
set -euo pipefail
cd "$(dirname "$0")/../.."
DV_DEMO_SITE_EXPORT="$PWD/site/public/art" swift run VillageApp
