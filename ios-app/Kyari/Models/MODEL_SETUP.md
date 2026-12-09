# Leaf model for the Diagnosis tab

The Diagnosis tab runs `KyariLeafProblem_B.mlpackage` on the phone (BioCLIP 2 leaf model, run 2 B, 14 classes, 8-bit, iOS 16+).
It is 291 MB, over GitHub's 100 MB file limit, so it is not in git.

To build with the model:
1. Get `KyariLeafProblem_B.mlpackage.zip` from Team R Drive: `Kyari_colab_results/coreml/` (or `~/kyari_out/` on vandana's Mac).
2. Unzip it into this folder, so the path is `Kyari/Models/KyariLeafProblem_B.mlpackage`.
3. Build. Xcode compiles it into the app as `KyariLeafProblem_B.mlmodelc`; `CoreMLLeafDiagnoser` loads it from there.

Without the file the app still builds; the Diagnosis flow then says "The leaf check isn't installed on this phone yet."
Later the model should be delivered after install (Apple Background Assets), as planned for the plant ID model.
