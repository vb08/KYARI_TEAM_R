# vee notebook (run 5, vandana) — change log

Notebook: `Team R/vee/vee.ipynb` — Colab: https://colab.research.google.com/drive/1jfy0NLOh4ePsSZlWxITY8HfxIyFZ9vcN
Built from the team notebook `03_Training/notebooks/Kyari_colab_b2_leaf_v4.ipynb` (run 4) by `build_vee_nb.py`; the team notebook is not changed.
Results of a Colab run: `Kyari_colab_results/vee/` (report.md, bestB.pt, headA.pt, predictions_outside.csv).
Why: `03_Training/Things need to be improved in the model.docx` (8 problems, evidence, fixes).

Rule: one fix at a time, each logged here with what changed and how it was checked. A vee model replaces run 2 B only if
its outside top-1 beats run 2 B on the same photos (69.8%) and it passes a check on real phone photos, after team review.

## Fix 1 — doc problem #3, class balance (5 Dec 2026)
- Problem (doc #3): 13.7x imbalance; a few crops dominate (Lemon leaf spot 3,940, Chilli leaf spot 2,868, Banana leaf spot 2,231);
  unsure photos fall to Healthy (Yellowing→Healthy 134 of 214 outside photos).
- Change: train photos capped at 1,000 per plant × class (`CAP_PER_GROUP`; plant = file-name prefix before `__`);
  `Any_host` (pests) and `None` (not a leaf) exempt. Class weights 1/count^0.75 (`BALANCE_POWER`; run 4: 1/√count) for the A head and the B sampler.
- Effect on train (run 4 data): 95,923 → 81,994 photos. Healthy stays large (27,982) because it is ~30 photos each of ~150 plants
  (variety we want); the weights handle it. Leaf spot 19,734 → 12,056.
- Checked: build asserts each patch matched once and code compiles; smoke test on vandana's Mac (KYARI_SMOKE=1, 12 photos per split,
  CPU) ran all cells, wrote report.md, bestB.pt, headA.pt, predictions_outside.csv (scores on 12 photos are not meaningful).

## Fix 2 — doc problems #4 (overlapping / mixed labels) and #5 (rose black spot vs insect damage) (5 Dec 2026)
- Checked by eye: contact sheets of 8–16 train photos for 24 label groups (Scorch, Leaf spot, Leaf blight, Rot, Rose insect vs black spot, outside rose black spot predicted Insect).
- Correction: the "153 rose Downy mildew filed as Leaf spot" in the improvement doc came from stale rows in manifest.csv; the 30 Nov zip already has those files (and 844 Aloe "Rust") in the right class. Nothing to do there.
- Rules (`vee_label_rules.csv`, applied by `apply_vee_rules.py` after unzip, approved by vandana): exclude Web blight (Tulsi 205, Neem 205, Kalanchoe pinnata 212: healthy-looking leaves with holes → clashed with Insect chewing), Grape black rot 58 (posters with text), Betel leaf rot 250 (symptoms barely visible), Kalanchoe pinnata yellow blight 172 (Yellowing/Rot/Blight mixed), Lemon bacterial blight 122 (mixed symptoms); relabel Jackfruit "Blight" 182 → Scorch and dry leaf (brown dry edges). Total 1,406 photos (1,224 excluded, 182 moved); Tulsi web blight includes 31 val + 31 test photos.
- Train after fixes #3 + #4: 94,761 → 80,832 photos.
- #5: rose training labels look right (insect photos show clear holes). About half of the outside "black spot" rose photos that the model called Insect chewing also have holes → test labels need hand-checking. Review page `rose_review/review_rose_blackspot.html` (322 photos; keys 1 spots, 2 holes, 3 spots+holes, 4 healthy, 0 unclear; Download CSV → save as `vee/rose_blackspot_labels.csv`). The report then adds rows for 'spots only' (correct = Leaf spot) and 'spots + holes' (correct = Leaf spot or Insect chewing).
- To check later: Chrysanthemum bacterial blight / septoria and Marigold alternaria (symptoms hard to see at thumbnail size).
- Checked: rules applied to an APFS clone of the data (1,406 changed, second run changes nothing, original untouched); notebook smoke test on the clone ran all cells; report rows for #5 tested with a made-up labels file.

## Next fixes (planned, not done)
- #2 Yellowing: more yellow houseplant leaves — vandana is searching for data (next).
- #1 App plants without own disease photos — needs real phone photos (H1) and a new test split (team decision).
- #7 Confidence threshold / calibration in the report (code only).
- #6 Outside photos for the 7 untested classes; #8 close-up photo guide in the app.

## Fix 3 — doc problems #1 (no app-plant disease photos) and #2 (houseplant yellowing) (5 Dec 2026)
- Source: Mendeley Data `kd8hs7ch6t` v4 "Epipremnum aureum (Money Plant Leaf) datasets", Dr. D. Y. Patil Institute of Technology, CC BY 4.0. The team set uses only its "Yellow Leaf" folder; the "Un-Healthy" folder (1,515 photos) was skipped because it mixes yellowing, holes and rot.
- Downloaded 1,160 of 1,515 "Un-Healthy" photos so far (sha256 checked, resized to longest side 512). Pre-sorted with run 2 B (Core ML) as a hint only.
- Labelled by Claude by eye in 13 numbered grids of 48 photos; anything unclear, mixed, naturally marbled or rotting-brown was left out. Kept 255: **Yellowing 192, Insect chewing damage 26, Scorch and dry leaf 24, Rot and wilt 13** (`moneyplant_labels.csv`, grid decisions in `claude_grid_decisions.csv`).
- Near-duplicate check (256-bit dHash ≤ 10) against all 1,815 Golden Pothos photos already in the team set (incl. outside test): 0 matches, so no test leakage.
- Added to train only via `vee_extra_moneyplant.zip` (file names `Golden_Pothos__kd8hs7ch6tv4__<n>.jpg`). Train Yellowing 2,986 → 3,178.
- **Needs a human check before results are trusted:** `moneyplant_spotcheck/spotcheck_30.jpg` + `spotcheck_30.csv` (30 random photos; mark yes/no).
- Checked: notebook smoke test with all fixes (#3, #4, #5, #1+#2) on a data clone ran all cells and wrote the report.
- 5 Dec: vandana checked the 30-photo spot-check: all 30 labels ok.

## Run 5 result (5 Dec 2026)
- Training done (Colab "Copy of vee"): bestB.pt = round 3 (val 94.2%); round 4 val 93.8%, round 5 val 94.0%.
- Cell 5 failed: `Kyari_colab_results/b2_leaf_v2/bestB.pt` (run 2 B) missing from Drive -> no report.md. Asked ishant-win to restore (msg 2208).
- Preliminary, scored from `Kyari_colab_results/vee/predictions_outside.csv` (not report.md): outside top-1 70.8% (2,347; run 2 B 69.8%), healthy vs problem 88.7%; Yellowing 12% overall, 30% on the 67 clearly yellow (pothos 20/45, rose 0/22).

## vee6 (run 6)

Colab (run copy, vandana): https://colab.research.google.com/drive/1dLCtQgmQcGtscQPkitlz7tcsZdJlZeiV
Team original: https://colab.research.google.com/drive/1MusWPG3h3JICJYh5obV68TRlBGpWAcHD — Yellowing push (5 Dec 2026, notebook `Team R/vee/vee6.ipynb`, results `Kyari_colab_results/vee6/`)
- Why: outside Yellowing photos that are clearly yellow are pothos and rose; train had 0 rose yellowing photos.
- (a) 734 train-only photos, `vee/v6/v6_extra.zip` (list with original file + licence per photo: `v6_extra_labels.csv`):
  - Kaggle "Flower Leaf Diseases Dataset New and Update" (shuvokumarbasak4004, licence MIT). Each class is padded to 1,400 with rotated/brightened/noise copies; kept one per real leaf (256-bit dHash <= 10 over rotations/flips; script `v6/dedup_flower.py`): 25,200 -> 806.
  - Mapped by eye from contact sheets: yld (crape jasmine 73, bauhinia 36, banana bush 34) + hibiscus "blight" (26 plain yellow leaves kept, 13 dark/torn dropped) + rose "blight" (5 plain yellow kept, rest mixed -> dropped) -> Yellowing; death_leaf + scorch -> Scorch and dry leaf (170); night jasmine early_blight -> Leaf blight (51); crape jasmine insect_bite -> Insect chewing damage (53); healthy -> Healthy (220); night jasmine red_spot dropped (no clear spots).
  - 14 rose photos from a web image search (vandana, licence unknown): Yellowing 12, Leaf spot 2 (yellow + black spots); 5 left out (text overlays, unclear). Marked `webrose` in file names and the labels csv.
  - Not used: Mendeley 7wbstnfpjy (it IS the outside test source for pothos/snake/spider plant), wwpxmwdd7v and the Hibiscus Leaf Diseases zip (already in the team set as wwpxmwdd7v / 5bzy89brkv).
  - 62 pothos photos from a web image search (vandana, licence unknown), marked `webpothos`: Yellowing 11 (clearly yellow leaves), Healthy 41 (normal golden marbling, the look the model confuses with yellowing); 10 left out (5 Shutterstock watermarks, croton, neon pothos, brown spots, 2 unclear).
  - Not used: MoneyPlant.zip / 'Advanced Dataset on Money Plant Diseases' = Mendeley rzjww3vdxt, already in the team set; 938 of its 1,872 files look like team val/test photos (0 like outside).
  - Yellowing train +197 (crape jasmine 73, bauhinia 36, banana bush 34, hibiscus 26, rose 17, pothos 11); Healthy +261.
- (b) Added photos drawn 3x by the B sampler (`EXTRA_BOOST`).
- (c) Cell 1 drops any added photo that looks like a val/test/outside photo (dHash <= 10) and prints the count.
- (d) Yellowing decision bias: b added to Yellowing log-prob, chosen on VAL only (best mean class recall, val top-1 may drop <= 0.5 pt), applied to test/outside; extra report column "vee B + Yellowing bias", per-plant clearly-yellow rows, `yellowing_bias.json`.
- (e) Cell 5 writes report.md even if run 2 B weights are missing (that column then shows nan).
- Checked: notebook built by `v6/build_v6_nb.py` (every patch matched once), all 5 code cells parse. Not yet run on Colab.


## vee6 first result + Yellowing label check (6 Dec)
- vee6 training done (5 rounds, best val 94.0%). From predictions_outside.csv (report.md not written yet): outside top-1 70.5% (run 5 70.8%), Yellowing 11% (run 5 12%; pothos 23/69, rose 1/145), Scorch 49% (40%), Leaf spot 64% (69%). The added photos did not move Yellowing; bias result pending in report.md.
- Most outside 'Yellowing' rose photos do not look yellow, so the label check comes first: `vee/yellowing_review/review_yellowing_outside.html` (214 outside Yellowing photos in img/, model answer hidden; keys 1 yellow, 2 healthy/normal incl. pothos marbling, 3 other problem, 0 unclear). Output: `vee/yellowing_outside_labels.csv`. Changing outside labels needs team review.

- Label check done by Claude by eye (contact sheets `vee/yellowing_review/sheets/`), file `vee/yellowing_review/yellowing_outside_labels_claude.csv`: of 214 outside 'Yellowing' photos, 83 are clearly yellow (pothos 51, rose 32), 30 look healthy, 9 show another problem, 92 unclear (mostly rose photos with an olive/khaki colour cast). Not reviewed by the team yet.
- On the 83 clearly yellow photos: run 5 25/83 (30%), vee6 24/83 (29%); pothos 49% -> 45%, rose 0% -> 3%. Misses: pothos with yellow patches on a green leaf or pale yellow-green leaves -> Healthy; rose yellow leaves with dark spots -> Leaf spot; rose leaves yellow between green veins -> Healthy. Fully yellow pothos leaves are mostly right.
- Next idea: training photos of exactly these kinds (partial yellowing on green leaves, yellow between green veins), plus the val-tuned bias.


## vee6 final (report.md) and vee7 plan (6 Dec)
- vee6: outside top-1 70.5%, Yellowing B 11% vs A (fixed BioCLIP 2 + head) 39%; val-chosen bias 0. Fine-tuning loses Yellowing that the fixed model has.
- vee7 = vee6 + rose photos (Mendeley mf6dmrkhh6 v1, CC BY 4.0; iron/magnesium deficiency -> Yellowing, healthy -> Healthy, by eye) + new cell 5: A+B average (0.5/0.5) and WiSE-FT 0.5 (fine-tuned weights averaged with original BioCLIP 2), both fixed in advance, Yellowing bias on val only. `vee/v7/vee6_rescore.ipynb` applies the new scoring to vee6 weights (no training).

- vee6 rescore (report.md 06:20): outside top-1 / Yellowing / clearly yellow (83): B 70.5% / 11% / 29%; A 55.0% / 39% / 61%; A+B average 68.9% / 15% / 37%; WiSE 0.5 65.9% / 19% / 42%. Mixes trade overall for Yellowing; val-chosen bias = 0 for all.
- Exploratory on vee6 outside (chosen after seeing outside, so not a fair score): rule 'if A answers Yellowing -> Yellowing, else B' gives 69.8% / 40% / 54 of 83 (139 wrong Yellowing answers, mostly Scorch, Healthy, Rot). Rule is now fixed in vee7 cell 5 as 'B + A Yellowing override', so vee7's outside score for it is a fair test.


## vee7 result (6 Dec, report.md 09:34; rose download failed: Mendeley zip link 502, so same photos as vee6)
- vee7 B 69.5% outside (vee6 B 70.5%: run-to-run spread ~1 pt), Yellowing 11%.
- Fair test of the rule fixed before training, 'B + A Yellowing override': 68.3% overall, Yellowing 40%, clearly yellow 67% (56/83); costs Scorch (49->34%) and Rot (50->34%).
- Exploratory (chosen after seeing these results; same outside photos): override only when B says Healthy or Leaf spot -> vee6 71.2% / Yellowing 36% / clearly yellow 51 of 83; vee7 70.5% / 37% / 55 of 83. Holds on both models, keeps Scorch and Rot. Needs a check on new photos (phone photos) before anyone calls it better than run 2 B (69.8%).
- On the phone this needs both A (original BioCLIP 2) and B: about 2x compute unless the first 16 blocks are shared.


## Phone check (6 Dec 11:40, Kyari_colab_results/phone_check_leaf/report.md)
- 156 team phone photos (06_Apps/Kyari_mac_kit/phone_tests); Claude by-eye leaf labels vee/phone_check/phone_leaf_labels.csv: Healthy 82, Insect chewing 6, 68 skipped (flowers, collages, unclear). No yellowing photos, so this checks false alarms only.
- top-1 on the 88: vee7 B 92.0% (7 wrong), vee (run 5) B 90.9%, vee6 B 89.8%, vee7 B + narrow rule 89.8%, vee6 B + narrow rule 87.5%. The rule adds 2 false Yellowing answers on healthy plants (#6 whole plant, #106 gold-dust croton with natural yellow spots). All B models call geranium leaves 'Rust' (#100-102). Run 2 B not checked (weights missing).
- Candidate: vee7 B + narrow Yellowing rule = outside 70.5% (run 2 B 69.8%), Yellowing 37% (run 2 B 13%), phone 89.8% (2 false Yellowing of 82 healthy). Rule chosen after seeing outside results: needs team review.

## Licence clean-up (8 Dec, coordinator msg 2026-12-07_1000 item 1)
- Removed the 66 web-search photos with unknown licence (webpothos 52: Healthy 41, Yellowing 11; webrose 14: Yellowing 12, Leaf spot 2) from vee/v6/v6_extra.zip; 668 photos left, all MIT (Kaggle flower leaf set). List: vee/v6/v6_removed_unknown_licence.csv. Old zip + labels kept in 99_Archive/_backup_2026-12-08/. vee6/vee7 read v6_extra.zip, so any rerun uses only open-licence photos. vee6/vee7 weights were trained WITH those 66 photos, so their results need a rerun before review.

## Run 2 B same-photo checks (8 Dec, coordinator msg 2026-12-07_1000 items 2-3)
- `b2_leaf_v2/bestB.pt` is gone from Drive and from this Mac (Drive trash and Mac searched). Used its Core ML export `coreml/KyariLeafProblem_B.mlpackage` (same answer as PyTorch on 140/140 check photos, 4 Dec); it scores each photo once, Colab used a flip average.
- Outside, same 2,347 photos: run 2 B 69.7% (Colab 69.8%) vs vee7 B 69.5%. Per class run 2 B / vee7 B: Healthy 85/88, Insect 91/94, Curl 93/98, Leaf spot 68/57, Rot 41/50, Scorch 42/49, Yellowing 14/11 (%).
- Phone, same 88 labelled photos: run 2 B 90.9% (8 wrong: 4 geranium-like leaves → Rust, insect photos → blight/healthy/powdery), Healthy kept 94% (77/82), 0 false Yellowing; vee7 B 92.0%; vee7 B + narrow rule 89.8%, 2 false Yellowing of 82 healthy.
- Item 2 not possible yet: there are no yellow-leaf phone photos to test the Yellowing rule on (needs H1 yellow photos).
- Files: `vee/run2b_check/` (answers per photo + scripts).

## vee8 notebook (8 Dec, built, NOT run)
- vee/vee8.ipynb (Colab https://colab.research.google.com/drive/1sbwE21fsDhZVvZ54ph8KiF5VN7xpSZOZ), built by vee/v8/build_v8_nb.py from vee_7_final.ipynb: results folder vee8; open-licence extras only (v6_extra MIT after clean-up, money plant, rose via vee/v7/v7_extra.zip); narrow Yellowing rule (A says Yellowing AND B says Healthy or Leaf spot) fixed before training. Waiting for coordinator OK (msg 2026-12-08_1021).
- Rose Mendeley mf6dmrkhh6: scripted download blocked by a Cloudflare bot check (403); vandana downloads the zip in her browser, then photos are checked by eye and packed as vee/v7/v7_extra.zip.

## Rose photos for vee8 (8 Dec)
- Mendeley mf6dmrkhh6 v1 (Rose Leaf Nutrient Deficiency, Khwaja Yunus Ali University, CC BY 4.0), downloaded by vandana in the browser (scripted download blocked by a bot check). 539 originals (Train+Test, augmented copies not used), all sha256-matched with Mendeley.
- Checked by eye (Claude, grids of 60): Magnesium deficiency = clearly yellow leaflets/patches on green rose plants -> Yellowing; Iron deficiency = only faint pale green between veins, looks healthy at normal size -> left out; Healthy -> Healthy; Heat stress, Phosphorus -> left out (unclear).
- 0 look-alikes of val/test/outside rose photos (256-bit dHash <= 10); 7 near-copies dropped. Packed: vee/v7/v7_extra.zip = Yellowing 105 + Healthy 108 (train only, file names Rose__mf6dmrkhh6__<n>.jpg, list v7_extra_labels.csv). vee8 cell 1 uses it automatically.

## vee8 result (8 Dec, run by vandana on Colab, her decision before the coordinator OK)
- Outside (2,347): vee8 B 70.4%, vee8 B + narrow rule (fixed before training) 71.4%, Yellowing 35%, clearly yellow 64% (83); run 2 B Core ML 69.7%, Yellowing 14%. Phone (88): vee8 B 90.9%, + rule 88.6% (2 false Yellowing of 82 healthy); run 2 B 90.9%. Full write-up: vee/v8/vee8_results.md (+ .docx).

## vee (run 5) doc (9 Dec)
- vee/Kyari_leaf_model_vee5.docx (+ .pdf, 9 pages; built by vee/make_doc_vee5.js + vee5_body.js): how run 5 was trained (data, run 4 changes, the 3 vee fixes, all settings), sources and licences, all results (outside by class and plant x problem, clearly yellow 25/83, confidence, phone 90.9%), files and limits. Not measured for run 5: test score, A score, narrow rule (cell 5 failed: run 2 B weights missing).
