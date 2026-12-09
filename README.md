# KYARI_TEAM_R 🌱

**Kyari (क्यारी, "garden bed")** is an iPhone app that helps people in India look after the plants they keep at home: on balconies, terraces, windowsills and in rooms.

Point the phone at a plant and Kyari **names it**, **checks its leaves for problems**, and gives **care advice matched to the light in your space**. Everything runs **on the phone** with **open-source models**: no third-party AI services, and your photos are not uploaded.

Built by **Team R**. This repository holds **vandana's part** of the project (leaf model, evaluation, dataset build, iOS Diagnosis tab) together with the app it plugs into.

---

## Why Kyari

- Most plant apps are made for Western homes and plants. Kyari uses **Indian plants and names** (for example Tulsi, Marigold / Genda, Money plant) and Indian seasons.
- Care facts come from a **researched dataset of 215 plants**, where every value has a source (NC State Extension, NParks Singapore, UF/IFAS, ASPCA). If no source gives a value, the field stays empty instead of being guessed.
- Leaf problems are caught early from a **close-up photo**, with first steps taken from a sourced table.
- **Privacy first:** models run on the phone. Sharing photos to improve the models is opt-in, location data (EXIF) is removed, and the user can delete them.

---

## Features

| Feature | What the user gets | State in the prototype |
| --- | --- | --- |
| **Add a plant** | Take or pick a photo; the app suggests the plant's name; pick its growth stage and the space it lives in | Flow built; iPhone plant-ID model being rebuilt for all 215 plants (until then the user picks the name from a list) |
| **Diagnosis (leaf check)** | Close photo of a leaf → answer from 14 problem classes, how sure the model is, possible causes, what to look for, first steps, sources | **Working on the phone** with the leaf model (this repo) |
| **Home: today's care** | Water, Soil and Health tasks for today, upcoming care, mark as done | Built |
| **My Garden** | Your plants drawn in a scene of each space (balcony, terrace, room); plants can be moved between spots | Built; 3D plant renders for 10 plants, 4 growth stages each |
| **Spaces and sunlight** | Add a space, say which side the sun comes from, set the hours of direct sun with a slider | Built |
| **Find plants for my space** | Three questions (space, kind of plant, care time) → plants that suit that light | Built |
| **Plant profile and growth journey** | Care facts, Hindi name, pet safety, photos over time with a day count and a replay | Built |
| **Colour variants** | "Which colour is yours?" for plants with several flower or leaf colours | Idea; draft data |
| **Data sharing** | Opt-in photo sharing to improve the models | Spec written |

---

## The prototype

The iOS app is written in **SwiftUI** (iOS 17+) and follows the team's **Figma** design (UI page, iPhone frame 402 × 874 pt). It has three tabs:

| Tab | Screens |
| --- | --- |
| **Home** | Greeting, today's Water / Soil / Health cards, care sheets, upcoming care, "No plants yet" start |
| **My Garden** | Spaces with plant scenes, add a space, sunlight setup, plant profile, growth journey |
| **Diagnosis** | Pick a plant → camera → analysing → report, past reports (see [iOS Diagnosis tab](#ios-diagnosis-tab)) |

Other flows: sign-in (Google / Apple buttons, no account service yet), first-plant onboarding (growth-stage question), add plant (camera → name → stage → space), and Find plants.

Design: warm off-white background, Kyari green (`#0B6B35`) for buttons, SF Pro Rounded Heavy headings, a sprout mascot, and Blender-rendered plants. Colours live in one place (`ios-app/Kyari/App/Theme.swift`).

An Android test app (Kotlin, ONNX Runtime) is used by the team to try the same models; it is not in this repository.

---

## How it works

```
 Photo (camera or library)
        │
        ├──► Plant ID model ──► plant name ──► care facts from the 215-plant dataset
        │     BioCLIP 2, zero-shot
        │
        └──► Leaf model ─────► 1 of 14 leaf problems + confidence ──► causes & first steps
              BioCLIP 2, fine-tuned                                    (sourced table)
 All on the phone: Core ML (iPhone) / ONNX (Android). No photo leaves the phone.
```

### The models

| Model | What it does | How it is built | Score |
| --- | --- | --- | --- |
| **Plant ID** | Names the plant from a photo | **BioCLIP 2** (ViT-L/14, open-source, trained on the Tree of Life), used **zero-shot** over the plant list, so no training is needed | iPhone Core ML: **95.7% top-1**, 96.7% top-3 on 92 real phone photos (164-plant list) |
| **Leaf problem** | Says what is wrong with a leaf | BioCLIP 2 with the **last 8 transformer blocks fine-tuned** on about 106,000 leaf photos from 60+ open datasets, 14 classes; exported to Core ML, 8-bit | Phone photos: **90.9% top-1** (88 photos); outside photos: **69.7% top-1** (2,347 photos from datasets never used in training) |

The 14 leaf classes: Healthy, Leaf spot, Leaf blight, Leaf curl, Yellowing, Scorch and dry leaf, Rot and wilt, Powdery mildew, Downy mildew, Rust, Mosaic virus, Insect chewing damage, Visible pests, and Not a leaf or unclear.

"Outside" photos are the honest test: they come from datasets the model never saw. The weakest class is **Yellowing** (14% on outside photos); [`docs/model-improvements.md`](docs/model-improvements.md) explains why and what we are doing about it.

### The data

| Data | Size | Notes |
| --- | --- | --- |
| Plant care dataset | 215 plants | Light, watering, soil, pot, fertiliser, pests, pet toxicity, Hindi names, India seasons; every value sourced |
| Leaf training set | about 106,000 photos, 14 classes | 60+ open datasets, cleaned and relabelled (see `leaf-model/VEE_CHANGES.md` and `dataset-build/`) |
| Real phone test photos | 88 labelled leaf photos, 92 plant photos | Taken by the team at home; used only for testing, never for training |
| Causes and solutions | 33 rows | Cause, signs, first steps, when to get help, with sources (RHS, Clemson HGIC, UC IPM, NC State, ...) |

---

## What is in this repository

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

## Leaf model: details and newer runs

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
