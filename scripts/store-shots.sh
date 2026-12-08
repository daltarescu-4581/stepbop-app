#!/bin/zsh
# Usage: scripts/store-shots.sh <udid> <folder-name>
# App Store screenshots at the simulator's native resolution, fake family (Theo), no simulated backend.
# Writes docs/checkpoints/M8/store/<folder-name>/NN-name.png. Debug build only (uses developer launch args).
set -euo pipefail
ROOT=${0:A:h:h}
U=$1; OUT="$ROOT/docs/checkpoints/M8/store/$2"; mkdir -p "$OUT"
shot() { local name=$1 wait=$2; shift 2
  xcrun simctl terminate "$U" ai.zoraneon.humtime >/dev/null 2>&1 || true
  xcrun simctl launch "$U" ai.zoraneon.humtime -StepbopReset YES "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$U" screenshot --type=png "$OUT/$name.png" >/dev/null 2>&1
  echo "$OUT/$name.png"; }
shot 01-landing 7 -StepbopScreen landing -StepbopClock 17:00
shot 02-evening 7 -StepbopFamily Theo -StepbopRoutines bath,teeth,bedtime -StepbopScreen evening -StepbopClock 18:30 -StepbopPaid YES
shot 03-song 9 -StepbopFamily Theo -StepbopRoutines bath,teeth,bedtime -StepbopPaid YES -StepbopScreen today -StepbopClock 18:30 -StepbopStart bath -StepbopSeek 30
shot 04-done 9 -StepbopFamily Theo -StepbopRoutines bath,teeth,bedtime -StepbopPaid YES -StepbopScreen today -StepbopClock 18:30 -StepbopStart bath -StepbopSeek 83 -StepbopEndCardFreeze 1.2
shot 05-today 7 -StepbopFamily Theo -StepbopRoutines bath,teeth,bedtime -StepbopDone bath -StepbopScreen today -StepbopClock 19:05 -StepbopPaid YES
shot 06-morning 7 -StepbopFamily Theo -StepbopRoutines wake,dressed,shoes -StepbopDone wake -StepbopScreen today -StepbopClock 07:25 -StepbopPaid YES
