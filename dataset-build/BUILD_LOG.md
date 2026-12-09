# Build log — FINAL_PLANT_DISEASE_DATASET (vandana's Mac, 1 Dec 2026)

Every step, in order, with what was run and what came out. Times are IST.

## Step 0 — Plant list (12:30)
- Source: `Team R/02_Data/Kyari_plant_care_dataset.csv` (215 rows). The app's 164 plants = plant_id < 964 (164 rows); ids 964-1014 are the 51 plants added on 25 Nov.
- Copied to `metadata/plant_list_164.csv` (plant_id, common_name, scientific_name, top_category, sub_category).

## Step 1 — Initial audit of the existing dataset (12:00-12:20, read-only)
- Script `scripts/analyse_leaf_dataset.py` on `Kyari_training_set_512` (25 Nov zip, 104,253 kept photos, 14 problem classes, 61 sources).
- Script `scripts/plant_problem_gaps.py`: plant x problem needs from `02_Data/Kyari_disease_classes.xlsx` sheet "Plant x problem pairs" (701 rows, 151 plants) vs exact-species photos.
- Result for the 164 plants: 427 needs; 121 enough own photos (30+), 145 pests (any-host photos), 57 few (1-29), 39 relatives only, 65 missing. 91 disease gaps (not counting Healthy and pests).

## Step 2 — External dataset search (12:25-12:40)
- 12 web searches (Mendeley Data, Zenodo, Figshare, IEEE DataPort, Roboflow) for every gap plant; Mendeley public API used to read descriptions, licences and file sizes.
- Finding: almost all open datasets for these plants are already among the team's 61 sources (7hmt25zc56, ncg7kk3gwx, 5bzy89brkv, wwpxmwdd7v, 2vzp6ss7vg, p3g46cwz7r, dmdwhx4cdd, sfxcjwf6cb, 8jtfk9szbg, 8chrjdxn79, yt96x47dc7, 7wbstnfpjy, k8pp8cbp8k, n655rv7xv5).
- No open dataset found for: periwinkle, impatiens, zinnia, gerbera, petunia, kalanchoe (houseplant), adenium, oleander, ixora, canna, poinsettia, tuberose, chrysanthemum mosaic/rust/wilt.
- Checked and NOT used: d297rvr3r6 (leaf identification, no disease labels, 2.1 GB), 9g668bfhy5 / hmjtdzkfh3 (rose, already 7,439 rose disease photos), 6t2kx2cz6g (marigold flowers, not leaves), nmjd35fcb5 (cut-flower species not named), gpps8gp6m2 (zip listed as 0 MB), n38x2mjx9w (unknown species), nndb2tbn5p (Mirabilis jalapa = Four O'Clock, plant 973, not among the 164), hgshn2zg3t / c34t55y9gj (crops).

## Step 3 — Download (12:37)
- rryf548b6p "Herbal Leaf Repository" (CC BY 4.0, 37,020,880 bytes) -> `~/Kyari_local/external/rryf548b6p/`. Holy Basil folder: 40 images, NO healthy/diseased label per image, file names with (1)..(8) suffixes (likely copies).
- Decision: quarantined (label unknown); not added to training classes.

## Step 4 — Python environment (12:38-13:20)
- Homebrew python@3.12 not installable (/opt/homebrew not writable by this user) -> venv ~/kyari_env on system Python 3.14.
- pip: torch 2.15.0 (MPS available), torchvision, open_clip_torch, pillow, numpy. Download resumed 3x (unstable connection). Log: ~/Kyari_local/logs/run4_env.log.

## Step 5 — Inputs (13:29)
- 30 Nov zip downloaded from Drive: 4,238,018,236 bytes (matches). run4/ folder and b2_leaf_v2/bestB.pt (203,165,663 B) also local.

## Step 6 — Run 4 smoke test + full run (13:30-13:35)
- Smoke: unzipped 30 Nov data to ~/kyari_run4/data, removed 1,265 excluded Yellowing photos (run4_exclude.txt), tiny train/score, ended 'Done.' (12-photo scores, not meaningful).
- Full run started 13:34 with caffeinate; log ~/kyari_run4/log.txt; resumes from out/last_a.pt|last_b.pt.

## Step 7 — Build dataset for the 164 plants (13:36-14:05), script build_final_dataset.py
- Base: 30 Nov team zip unzipped by run 4 (~/kyari_run4/data), with the run 4 Yellowing exclude list applied.
- Selection: kept team photos of the 164 app plants, exact species only -> 28,926 candidates. Not selected: 74,659 (crops, relative species, any-host pests, not-a-leaf), 1,246 (related species labelled with an app plant), 1,408 (removed by team clean-up).
- Try 1 (rejected): 64-bit dHash <= 4 + luminance 25/235 quarantined 9,596. Contact sheet showed 4 DIFFERENT hibiscus leaves on white flagged as near-duplicates, and black/white-background photos flagged dark/overexposed.
- Try 2 (rejected): 256-bit dHash <= 5 (sample of 6 pairs: all real duplicates, some at different zoom); std < 10 flagged real dried aloe leaves on black; images smaller than 512 were not scaled up (tiny leaf in grey frame).
- Final: 256-bit dHash <= 5; empty if luminance std < 4; dark/bright only if the team did not tag a black/white/plain background; scale up or down to 512 (aspect kept) + pad.
- Result: 27,964 approved, 1,002 quarantined (near-duplicate 911, overexposed 36, almost blank 11, too dark 4, external unlabelled 40). 156 of 164 plants have images; 8 have none (Amaryllis, Dahlia, Dendrobium Orchid, Geranium, Gladiolus, Mussaenda, Pansy, Rain Lily).
- Splits: team outside set kept apart as outside_test (1,778); rest grouped by team near-dup cluster, stratified per plant x class, 70/15/15 -> train 19,081, validation 3,499, test 3,606. Leakage asserted 0 (SHA-256 and clusters).
- Visual check: 8 random train images, all 512x512 with the right plant/class.

## Step 8 — Package + verify (13:41)
- ~/Kyari_local/FINAL_PLANT_DISEASE_DATASET.zip, 1,640,066,440 bytes; copy on ~/Desktop.
- unzip -t: no errors. 27,964 .jpg in zip = 27,964 split rows; 156 plant folders, 187 plant/class folders.
- Extracted to a temp folder and opened every image listed in the 4 split CSVs: 0 failures, all 512x512.
- Run 4 restarted 13:42 with HF_HUB_OFFLINE=1 after I read 0% CPU + no log lines as a hang; a stack sample then showed it busy on the GPU (Metal), so the restart was probably unnecessary (~10 min lost). Lesson: check GPU work (sample/stack) before calling an MPS job hung.
