# Things need to be improved in the model

Kyari leaf-problem model (BioCLIP 2 fine-tuned) · vandana · 5 Dec 2026
Full doc with live edits: https://claude.ai/artifact/1BzZsBBM57im8AV3DG2fzQ

The leaf model is BioCLIP 2 fine-tuned on our 14 leaf-problem classes in Google Colab. The latest notebook (run 4) reached 69.6% top-1 on outside photos, so run 2 B (69.8%) stays the model in the app.

## 1. Why accuracy is low in some classes, and how to fix it

The model fails mostly where it has **never seen that plant with that problem**: three of the four worst plant × problem groups on outside photos have 0 training photos of their own. This comes from comparing run 4 B's 2,347 outside predictions (`Kyari_colab_results/b2_leaf_run4/predictions_outside.csv`) with the training data (5 Dec). Real phone photos (H1) aren't labelled yet, so they couldn't be scored.

### Accuracy per class on outside photos

| Class | Photos | Correct | Most common wrong answers | Training photos (run 4) | Of the same plant |
| --- | --- | --- | --- | --- | --- |
| Leaf curl | 222 | 95% | Leaf blight 6 | 3,597 | 1% |
| Insect chewing damage | 354 | 93% | Healthy 10, Leaf spot 7 | 5,534 | 20% |
| Healthy | 641 | 87% | Leaf spot 26, Insect chewing 24, Mosaic 15 | 29,895 | 45% |
| Leaf spot | 569 | 65% | **Insect chewing 103**, Leaf blight 41, Healthy 32 | 19,734 | 15% |
| Rot and wilt | 58 | 47% | Yellowing 13, Healthy 8 | 3,314 | 19% |
| Scorch and dry leaf | 289 | 40% | **Leaf spot 76**, Rot 28, Leaf blight 25, Leaf curl 23 | 3,332 | 42% |
| Yellowing | 214 | **11%** | **Healthy 134**, Leaf spot 38, Insect chewing 14 | 2,587 | 27% |

The other 7 classes have no outside photos, so they are untested. Even so, the model predicted them 122 times (Leaf blight 72, Mosaic 20, Visible pests 8, …), and every one of those answers was wrong.

### Worst plant × problem groups

| Plant / true problem (original label) | Outside correct | Training photos of this plant + problem |
| --- | --- | --- |
| Snake Plant / Scorch ("Leaf withering") | **0 of 86** | **0** |
| Rose / Yellowing ("Yellow leaf") | **1 of 145** | **0** |
| Spider Plant / Leaf spot ("Fungal leaf spot") | 18 of 71 | **0** |
| Golden Pothos / Yellowing ("Manganese toxicity") | 22 of 69 | 132 |
| Golden Pothos / Rot ("Bacterial wilt") | 27 of 58 | 20 |
| Lemon / Scorch ("Dry leaf") | 55 of 100 | 197 |
| Spider Plant / Scorch ("Leaf tip necrosis") | 60 of 103 | **0** |
| Rose / Leaf spot ("Black spot") | 188 of 322 | 824 |
| Lemon / Leaf spot, Lemon / Leaf curl, Spider Plant / Healthy, Golden Pothos / Healthy | 96–100% | hundreds |

Where training has the same plant with the same problem (Lemon, Papaya, healthy leaves), outside accuracy is 94–100%. Where it has none, it is 0–25%.

### Problems and fixes

| # | Problem | Evidence | Fix |
| --- | --- | --- | --- |
| 1 | **No photos of the app plant with its problem.** The model learns diseases from crops (chilli, lemon, banana) and doesn't transfer them to houseplants. | Snake Plant scorch 0/86, Rose yellowing 1/145, Spider Plant leaf spot 25%, all with 0 training photos. Only 10 of 164 app plants have their own disease photos. | Collect real close-ups per plant × problem (`03_Training/Dataset_changed_by_vee/Dataset_changed_by_vee_MISSING/photos_needed_checklist.csv`, ~3,200 photos, 30 per gap). Move some outside-source plants (snake/spider plant) into train in a new split, keeping a separate test. |
| 2 | **Yellowing is learned as "yellow chilli leaf".** | 51% of Yellowing training photos are Chilli (1,332 of 2,587); 134 of 214 yellow outside leaves are called Healthy; marbled Golden Pothos looks yellow when healthy. | Yellow leaves of houseplants (pothos, rose, hibiscus, jasmine); per-plant context in the app ("pothos marbling is normal"); keep cleaning labels (run 4 removed 1,265). |
| 3 | **Class imbalance (13.7×).** | Healthy 29,895 vs Not-a-leaf 2,181 and Yellowing 2,587 in train. The 1/√(count) sampler only halves the gap, so uncertain photos fall to Healthy (Yellowing→Healthy 134, Rot→Healthy 8). | Cap Healthy and Leaf spot per plant (e.g. 1,500), or sample with 1/count; add photos to small classes; tune per-class thresholds on val. |
| 4 | **Overlapping classes.** Scorch, Leaf spot, Leaf blight and Rot look alike, and the source labels mix them. | Scorch→Leaf spot 76, →Rot 28, →Blight 25; Leaf spot→Blight 41. "Leaf tip necrosis" and "Leaf withering" are mapped to Scorch, "Anthracnose" to Leaf spot. (An earlier note about 153 rose "Downy mildew" photos in Leaf spot came from stale manifest rows; the 30 Nov zip already files them correctly.) Fixed in the vee notebook on 5 Dec: 8 unclear groups excluded or relabelled, 1,406 photos, see Team R/vee/VEE_CHANGES.md. | Write one visual rule per class (what the leaf looks like) and re-check `label_rules.csv` against it; consider merging Leaf spot + Leaf blight for the app, or show the top 2 answers (outside top-2 is 81–84%). |
| 5 | **Rose black spot read as insect damage.** | Leaf spot→Insect chewing 103, mostly rose black spot with holes. | Hand-check rose Insect chewing vs Leaf spot training photos for mixed labels; teach "spots with holes" as Leaf spot in the class rule. |
| 6 | **Narrow outside test.** | Only 7 of 14 classes, 4 sources, Bangladesh and India, mostly rose. 7 classes are never tested. | Add outside photos for the 7 untested classes; score every model on H1 real phone photos (task V2) before trusting any number. |
| 7 | **Confident wrong answers.** | 163 of 713 wrong outside answers have confidence above 0.8 (median: correct 0.83, wrong 0.59). | In the app, below a confidence threshold say "not sure, take a closer photo" and show the top 2; calibrate (temperature scaling on val). |
| 8 | **Photos differ from app photos.** | Training is field/lab close-ups; users shoot whole potted plants at home. | Close-up photo guide in the app (one leaf fills the frame); opt-in shared photos from users; whole-plant photos as a separate task. |

**Order of work:** fixes 1 and 2 (data for the app plants) give the biggest gain. Fixes 3, 4 and 7 are cheap code and label changes for the next run. Fix 6 is needed to measure any of it.

## 2. Results of run 4 (all scored on the same run 4 photos)

| Score | Run 2 B (in app) | A: frozen + head | Run 4 B |
| --- | --- | --- | --- |
| test top-1 (4,223) | **94.7%** | 84.9% | 93.9% |
| test top-2 | 98.1% | 93.9% | 97.3% |
| test healthy vs problem | 98.6% | 93.3% | 98.4% |
| outside top-1 (2,347) | **69.8%** | 60.2% | 69.6% |
| outside top-2 | 84.0% | 76.8% | 81.0% |
| outside healthy vs problem | 87.3% | 84.9% | 88.3% |
| Yellowing, 67 clearly yellow outside photos | 22% | – | 28% |

| Class (outside recall) | Run 2 B | A | Run 4 B |
| --- | --- | --- | --- |
| Healthy | 87% | 83% | 87% |
| Insect chewing damage | 91% | 75% | 93% |
| Leaf curl | 93% | 86% | 95% |
| Leaf spot | 68% | 55% | 65% |
| Rot and wilt | 43% | 0% | 47% |
| Scorch and dry leaf | 41% | 27% | 40% |
| Yellowing | 13% | 14% | 11% |

## 3. How the model is trained (latest notebook `03_Training/notebooks/Kyari_colab_b2_leaf_v4.ipynb`)

- **Base:** BioCLIP 2 (`hf-hub:imageomics/bioclip-2`), ViT-L/14, ~300 M parameters, 24 transformer blocks; image encoder only.
- **A:** frozen base + new `Linear(768→14)` head; 30 epochs over pre-computed features, AdamW lr 2e-3, wd 1e-4, class-weighted loss 1/√count, label smoothing 0.1.
- **B (the one we use):** last 8 blocks + `ln_post` + `proj` + head trained, first 16 frozen; head starts from A. AdamW base lr 1e-5, head lr 5e-4, wd 0.05; 5% warm-up then cosine; label smoothing 0.1; weighted sampler 1/√count; batch 48; fp16; grad clip 1.0; 5 rounds × 1,998 steps (~33 min each on a T4); best round picked on val (94.3% in round 5); saved as `bestB.pt` (fp16, trained parts only).
- **Forward pass:** embedding → L2-normalise → ×16 → head → softmax.
- **Train augmentation:** RandomResizedCrop 224 (scale 0.35–1.0), horizontal + vertical flip, ColorJitter (0.3, 0.3, 0.25, 0.03), Gaussian blur p = 0.15. Eval: resize 224, centre crop, normalise; B's final scores average the photo and its horizontal flip.
- **Data (run 4):** train 95,923 · val 4,236 · test 4,223 · outside 2,347; 1,265 non-yellow "Yellowing" photos removed; + 731 yellow and 1,024 healthy Neem/Moringa leaves (AI-MedLeafX, CC BY 4.0).
- **Saving:** every 300 steps into `last_a.pt` / `last_b.pt` (alternating), so Run all resumes after a Colab disconnect.

## 4. Run history

| Run | Date | Data change | Test top-1 | Outside top-1 | Result |
| --- | --- | --- | --- | --- | --- |
| Old model | before 24 Nov | BioCLIP ViT-B/16 fine-tuned | 94.2% | 63.6% | replaced |
| Run 1 B | 25 Nov | first BioCLIP 2 run | 94.0% | 69.7% | beat the old model |
| **Run 2 B** | 27 Nov | + 1,906 healthy photos of 57 newer plants | **94.5%** | **69.9%** | **in the app** |
| Run 3 B | 1 Dec | + 97 community photos | 93.6% | 69.4% | not better |
| Run 4 B | 1 Dec | Yellowing cleaned + Neem/Moringa | 93.9% | 69.6% | not better |

Sources: `Kyari_colab_b2_leaf_v4.ipynb` and `Kyari_colab_b2_leaf.ipynb` (code and outputs), `b2_leaf_training_audit.md`, `b2_leaf_run4/report.md` and `predictions_outside.csv`, `run4/` files, team messages of 27 Nov–5 Dec.
