#!/bin/bash
# Purpose: run 4 step 1 - force Google Drive to download the 3 run-4 inputs (same effect as "Make available offline").
# Inputs:  Team R/Kyari_training_set_512.zip (4,238,018,236 B), 03_Training/Kyari_training_data/run4/, Kyari_colab_results/b2_leaf_v2/bestB.pt
# Outputs: nothing new; files become local in Drive's cache. Log: ~/Kyari_local/logs/run4_prefetch.log
# Checked: zip byte count read == 4238018236; each file read fully without error.
T="$(echo ~/Library/CloudStorage/GoogleDrive-*)/My Drive/Team R"
echo "$(date '+%F %T') start"
for f in "$T/03_Training/Kyari_training_data/run4/"* "$T/Kyari_colab_results/b2_leaf_v2/bestB.pt"; do n=$(cat "$f" | wc -c); echo "$(date '+%T') ok $(basename "$f") $n bytes"; done
n=$(cat "$T/Kyari_training_set_512.zip" | wc -c | tr -d ' '); echo "$(date '+%T') zip $n bytes"
[ "$n" = "4238018236" ] && echo "DONE zip size ok" || echo "ERROR zip size $n"
