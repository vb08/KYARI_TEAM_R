# KYARI_TEAM_R 🌱

**Kyari** is an on-device plant-care app for Indian homes. Point the phone at a plant and Kyari names it, checks its leaves for problems, and tells you how to care for it. Everything runs on the phone with open-source models: no third-party API calls.

This repository holds **vandana's work on Team R**: the leaf-problem model (training, label cleaning, Core ML export, evaluation), the dataset build scripts, and the **Diagnosis tab** of the iOS app, which runs the leaf model on the phone.

The team's shared app repository is [space-cow-boy/Kyari](https://github.com/space-cow-boy/Kyari). `ios-app/` here is a copy of its `ios-ui-prototype` branch with the Diagnosis tab added (branch `vsb08/diagnose-screen` there).

---

## Contents

| Folder | What's in it |
| --- | --- |
| [`ios-app/`](ios-app) | SwiftUI app (Xcode project). The Diagnosis tab is in [`ios-app/Kyari/Diagnosis/`](ios-app/Kyari/Diagnosis) |
| [`leaf-model/`](leaf-model) | Colab notebooks (vee runs 5 to 8), the scripts that build them, label rules, extra-data lists, Core ML export |
| [`evaluation/`](evaluation) | Scoring scripts and answer files: run 2 B and vee8 on phone and outside photos, phone-photo labels |
| [`dataset-build/`](dataset-build) | Scripts that build and analyse the final leaf dataset (`FINAL_PLANT_DISEASE_DATASET`) |
| [`mac-scripts/`](mac-scripts) | Mac scripts: Create ML / Vision runs (task V1), run 4 setup, Core ML environment (V3) |
| [`docs/`](docs) | What needs to improve in the model, and the vee8 results |

```
KYARI_TEAM_R/
├── ios-app/
│   ├── Kyari/                    SwiftUI source (App, Home, Garden, Identify, Diagnosis, ...)
│   │   ├── Diagnosis/            ← Diagnosis tab (this work)
│   │   ├── Models/MODEL_SETUP.md where to put the 291 MB leaf model (not in git)
│   │   └── Resources/leaf_causes.json
│   ├── Kyari.xcodeproj
│   └── tools/                    import_leaf_causes.py, leaf_check_swift.swift, import_assets.py
├── leaf-model/
│   ├── notebooks/                vee.ipynb, vee6.ipynb, vee_7_final.ipynb, vee8.ipynb, ...
│   ├── notebook-builders/        build_vee_nb.py, build_v6/v7/v8_nb.py, ...
│   ├── label-rules/              vee_label_rules.csv, apply_vee_rules.py, moneyplant_labels.csv
│   ├── extra-data-lists/         v6 / v7 extra photo lists (licences checked)
│   ├── coreml/                   leaf_coreml.py, leaf_labels.txt
│   └── VEE_CHANGES.md            full change log of the vee runs
├── evaluation/
│   ├── run2b/  vee8/  phone-labels/
│   └── leaf_coreml_check.md
├── dataset-build/
├── mac-scripts/
└── docs/
```

---

## Leaf-problem model

- **Base:** BioCLIP 2 (ViT-L/14), image encoder only.
- **A:** frozen base + new `Linear(768→14)` head. **B:** last 8 transformer blocks + head fine-tuned (the one used in the app).
- **14 classes:** Downy mildew, Healthy, Insect chewing damage, Leaf blight, Leaf curl, Leaf spot, Mosaic virus, Not a leaf or unclear, Powdery mildew, Rot and wilt, Rust, Scorch and dry leaf, Visible pests, Yellowing.
- **Eval preprocessing:** shorter side to 224, centre crop 224, BioCLIP mean/std.
- **On the phone:** Core ML, 8-bit, iOS 16+ (`leaf-model/coreml/leaf_coreml.py`). Core ML gives the same answer as PyTorch on 140 of 140 check photos.

### Results (same photos for every model in a row)

| Test set | Photos | Run 2 B (in the app) | vee8 B | vee8 B + narrow Yellowing rule |
| --- | --- | --- | --- | --- |
| Outside photos, top-1 | 2,347 | 69.7% | 70.4% | **71.4%** |
| Outside Yellowing | 214 | 14% | 13% | **35%** |
| Team phone photos, top-1 | 88 | **90.9%** | **90.9%** | 88.6% |

"Outside" photos come from datasets never used in training. vee8 is not adopted yet: the team coordinator decides. Details: [`docs/vee8-results.md`](docs/vee8-results.md), [`leaf-model/VEE_CHANGES.md`](leaf-model/VEE_CHANGES.md).

Weak spots and fixes: [`docs/model-improvements.md`](docs/model-improvements.md). The biggest one is Yellowing.

---

## iOS Diagnosis tab

Built from the team Figma file (UI page): Diagnosis / Start, Camera, Analysing, Report, Photo not clear, and the first-plant / empty states.

| Screen | What it does |
| --- | --- |
| Start | Search, "Not diagnosed in a while", all plants by space, "Not in my garden", past reports |
| Empty garden | "Nothing to check yet" → **Add your first plant** (opens the app's add-plant / identify flow) |
| Camera | Live camera or photo library |
| Analysing | Runs the leaf model on the phone (Vision + Core ML), with Cancel |
| Report | Answer and how sure; under 60% it says "Maybe" and shows the second answer. Causes, what to look for, first steps and sources, all from the team's sourced table `02_Data/Kyari_causes_solutions.csv` |
| Photo not clear | Shown when the model's answer is "Not a leaf or unclear": Retake or Use it anyway |

Reports are saved on the phone only. Photos are never uploaded.

**Checked:** full flow in the iOS Simulator with the real model. The app's Vision code was also run on the Mac on the 88 team phone photos: **92.0% top-1**, same answer as the Python Core ML check on 85 of 88 (the 3 that differ are near-ties under 40% confidence). Right answers had median confidence 0.91, wrong ones 0.57.

### Run it

1. Open `ios-app/Kyari.xcodeproj` in Xcode 16 or later.
2. Put `KyariLeafProblem_B.mlpackage` into `ios-app/Kyari/Models/` (see [`MODEL_SETUP.md`](ios-app/Kyari/Models/MODEL_SETUP.md)). It is 291 MB, over GitHub's 100 MB limit, so it is not in this repo. Without it the app still builds and Diagnosis says the leaf check isn't installed.
3. Build and run on an iPhone or the Simulator. On the Simulator, pick a leaf photo from the library.

---

## What is not in this repo

- Training photos and dataset zips (sizes in GBs, and the source datasets have their own licences).
- Model weights (`bestB.pt`, the Core ML package).
- Team phone test photos.

Scripts that read these expect the team's Google Drive folder `Team R/`.

## Team R

| Member | Role |
| --- | --- |
| ishant-win | Coordinator, data research, Colab training, Android |
| ishant-mac | Blender, iOS app (app shell, Home, My Garden, Add plant) |
| sandeep | iOS plant ID, Blender batch render |
| hrishabh | Real phone test photos, data-sharing schema |
| **vandana** | Leaf model training and evaluation, Core ML export, dataset build, iOS Diagnosis tab |

## Rules we work by

- On-device and open-source only; no third-party API calls in the app.
- Plant names exactly as in the plant care dataset.
- Every script starts with a header: purpose, inputs, outputs, how it was checked. Numbers only from runs that actually happened, always with their test set.
- A teammate reviews a model or dataset before it goes into the app.
