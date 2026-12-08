#!/bin/zsh
# Usage: scripts/shot.sh <milestone> <name> <wait-seconds> [launch args...]
# Relaunches Stepbop on the dedicated 390x844 simulator with developer launch args, waits, and saves
# docs/checkpoints/<milestone>/<name>.png at 390x844 plus the full-resolution capture in full/.
set -euo pipefail
ROOT=${0:A:h:h}
UDID=${STEPBOP_SIM:-9C2C41A8-108A-4D40-8534-A844EE1111C5}
M=$1 NAME=$2 WAIT=$3; shift 3
OUT="$ROOT/docs/checkpoints/$M"; mkdir -p "$OUT/full"
xcrun simctl terminate "$UDID" ai.zoraneon.humtime >/dev/null 2>&1 || true
xcrun simctl launch "$UDID" ai.zoraneon.humtime "$@" >/dev/null
sleep "$WAIT"
xcrun simctl io "$UDID" screenshot --type=png "$OUT/full/$NAME.png" >/dev/null 2>&1
sips -z 844 390 "$OUT/full/$NAME.png" --out "$OUT/$NAME.png" >/dev/null
echo "$OUT/$NAME.png"
