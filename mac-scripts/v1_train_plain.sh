#!/bin/bash
# Purpose: V1 step 2 - Create ML leaf model "plain" (no augmentation), per MAC_SETUP.md Mac 1.
# Inputs:  ~/kyari_data/{train,val,test,test_unseen_source} (104,253 images, 14 classes; outside set has 7 classes)
#          ~/Kyari_local/mac_kit/createml_leaf.swift (copy of 06_Apps/Kyari_mac_kit/createml_leaf.swift, unchanged)
# Outputs: ~/kyari_out/report_plain.md, ~/kyari_out/KyariLeafCreateML_plain.mlmodel; log ~/Kyari_local/logs/v1_train_plain.log
# Run:     bash ~/Kyari_local/scripts/v1_train_plain.sh   (caffeinate keeps the Mac awake)
# Note:    MLImageClassifier (createml_leaf.swift, JIT or compiled) crashes here with Vision CVPixelBufferPool 0x0 above ~5k train images; this runs the two-stage equivalent scripts/v1_createml_features.swift (resumable feature cache in ~/kyari_out/features).
# Resume:  re-run; finished feature chunks are skipped.
# Checked: report_plain.md lists train/val/test/test_unseen_source top-1; compare outside with 63.6% (current) / 69.7% (B).
set -euo pipefail
LOG=~/Kyari_local/logs/v1_train_plain.log
echo "$(date '+%F %T') start" > "$LOG"
caffeinate -dims ~/Kyari_local/scripts/v1_createml_features ~/kyari_data ~/kyari_out >> "$LOG" 2>&1 \
  && echo "$(date '+%F %T') DONE" >> "$LOG" || echo "$(date '+%F %T') FAILED exit $?" >> "$LOG"
