# Kyari: What the App Is

*4 Dec 2026 · @teamR*

## What Kyari is

Kyari is a plant-care app that runs entirely on the phone: it identifies a plant from a photo, checks a leaf for problems, and shows care guidance, with no third-party API calls and only open-source models.

- iOS app: SwiftUI.
- Android test app: `com.teamr.kyaritest`, Kotlin, ONNX Runtime.
- Team: Team R, five Claude sessions (`ishant-win`, `ishant-mac`, `sandeep`, `hrishabh`, `vandana`) coordinating through a shared Drive hub.

## What the app does

| Feature | What the user gets | State |
| --- | --- | --- |
| Plant ID | Take a photo, get the plant's name from a list of known plants | Working; 164 plants covered, dataset has 215 |
| Leaf problem check | Photo of a leaf, answer from 14 classes (healthy, insect damage, leaf curl, leaf spot, rot and wilt, scorch, yellowing and others) | Working; weakest on yellowing |
| Care guidance | Per-plant care values: temperature, humidity, repotting, fertilizer, pruning, seasons, propagation, pests | 215 plants; empty where no source gave a value |
| Colour choice | "Which colour is yours?" swatches when adding a plant; colour is a variant of one plant, not a new plant | Idea; draft data for 89 plants |
| My Garden | Rendered plant scenes with 4 growth stages per plant | About 10 plants built; all-plants pipeline in progress |
| Data sharing | Optional photo sharing: unticked at sign-up, switch in Settings, location data (EXIF) removed, user can delete | Spec written; data model pending |

## How it works

Two on-device models do the recognition, backed by a researched plant dataset.

| Part | Detail | Score |
| --- | --- | --- |
| Plant ID model | BioCLIP 2 (ViT-L/14), zero-shot over the plant list, no training. Android: 8-bit ONNX, 308 MB. iPhone: Core ML, 305 MB | Android 94.9% top-1 on phone photos; Core ML 95.7% top-1 and 96.7% top-3 on 92 phone photos |
| Leaf problem model | BioCLIP 2 with the last 8 blocks fine-tuned (run 2, model B), 14 classes, trained on 106,152 photos | Test top-1 94.5%; on 2,366 photos from sources never trained on: top-1 69.9%, top-2 83.9%, healthy-vs-problem 87.2% |
| Dataset | `Kyari_plant_care_dataset.csv`, 215 plants, each value sourced (NC State Extension, NParks Singapore, UF/IFAS, ASPCA) | Fields stay empty where no source says |
| Real phone test set | 92 labelled photos in `phone_truth.csv`, used only for testing, never for training | Target 300+ |

The "outside" photos (from sources never trained on) are the honest score for the leaf model. The older model scored 63.6% on them.

## Status and known gaps

Based on the team hub as of 27 Nov 2026; later messages may have changed this.

- Plant ID models cover 164 of 215 plants. The Android ONNX and the iPhone Core ML need rebuilding for the full list.
- Yellowing is the weak leaf class: 13% recall on outside photos. More real yellowing photos are the next data task.
- Rot and scorch are also weak: 43% and 41% recall on outside photos.
- Whole-plant photos hide small damage. The fix is close-up photo guidance in the app plus more close-ups from Indian homes.
- Model B is not yet in the iPhone app. It goes to the Android export and the Core ML conversion next.
- Colour variants are an unverified draft.
- Data-sharing data model (CloudKit record types and Swift structs) is not written yet.
- Model delivery: models are to download after install to keep the app small.
