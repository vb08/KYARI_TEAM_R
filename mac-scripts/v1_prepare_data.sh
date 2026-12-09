#!/bin/bash
# Purpose: V1 step 1 - copy Kyari_training_set_512.zip from Drive to local disk and unzip to ~/kyari_data.
# Inputs:  Team R/Kyari_training_set_512.zip on the Google Drive mount (read only; never moved or changed).
# Outputs: ~/Kyari_local/Kyari_training_set_512.zip, ~/kyari_data/{train,val,test,test_unseen_source}
# Run:     bash ~/Kyari_local/scripts/v1_prepare_data.sh > ~/Kyari_local/logs/v1_prepare.log 2>&1
# Resumable: skips the copy if the local size already matches; unzip -n skips files already there.
# Checked: byte size equals the Drive size; the 4 split folders exist; prints image count per split.
set -euo pipefail
SRC="$(echo ~/Library/CloudStorage/GoogleDrive-*/"My Drive")/Team R/Kyari_training_set_512.zip"
DST=~/Kyari_local/Kyari_training_set_512.zip
OUT=~/kyari_data
EXPECTED_BYTES=4105238797
size() { stat -f %z "$1" 2>/dev/null || echo 0; }
echo "$(date '+%F %T') start"
if [ "$(size "$DST")" != "$EXPECTED_BYTES" ]; then echo "copying..."; cp "$SRC" "$DST.part" && mv "$DST.part" "$DST"; fi
[ "$(size "$DST")" = "$EXPECTED_BYTES" ] || { echo "ERROR size mismatch: $(size "$DST")"; exit 1; }
echo "$(date '+%F %T') copy ok ($EXPECTED_BYTES bytes); unzipping..."
mkdir -p "$OUT"; unzip -q -n "$DST" -d "$OUT"
# if zip has a single top folder, report where the splits are
ROOT=$(dirname "$(find "$OUT" -maxdepth 3 -type d -name train | head -1)")
echo "splits root: $ROOT"
for s in train val test test_unseen_source; do
  [ -d "$ROOT/$s" ] || { echo "ERROR missing $s"; exit 1; }
  echo "$s: $(ls "$ROOT/$s" | wc -l | tr -d ' ') classes, $(find "$ROOT/$s" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) | wc -l | tr -d ' ') images"
done
echo "$(date '+%F %T') DONE"
