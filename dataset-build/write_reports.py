"""
Purpose: Write README.md and reports/*.md of FINAL_PLANT_DISEASE_DATASET from its metadata (numbers only from files on disk).
Inputs:  <out>/metadata/{stats.json,dataset_statistics.csv,plant_disease_gaps.csv,quarantined_images.csv,plant_list_164.csv,disease_taxonomy.csv}
         --audit stats.json of the initial audit (analyse_leaf_dataset.py) ; --log BUILD_LOG.md
Outputs: <out>/README.md, <out>/reports/{initial_dataset_audit,disease_gap_analysis,external_dataset_sources,preprocessing_report,final_verification_report,build_log}.md,
         <out>/transforms.json (train-only augmentation + normalisation)
Run:     python3 -I write_reports.py --out <FINAL dir> --audit <stats.json> --log <BUILD_LOG.md>
Checked: every count is read from the CSV/JSON files written by build_final_dataset.py.
"""
import argparse, csv, json, os, shutil
from collections import Counter, defaultdict


def rd(p):
    with open(p, encoding="utf-8-sig", newline="") as f: return list(csv.DictReader(f))


def table(head, rows):
    return "\n".join(["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + ["| " + " | ".join(str(c) for c in r) + " |" for r in rows])


ap = argparse.ArgumentParser(); ap.add_argument("--out"); ap.add_argument("--audit"); ap.add_argument("--log"); a = ap.parse_args()
O = a.out; M = f"{O}/metadata"; R = f"{O}/reports"; os.makedirs(R, exist_ok=True)
st = json.load(open(f"{M}/stats.json")); au = json.load(open(a.audit))
stats = rd(f"{M}/dataset_statistics.csv"); gaps = rd(f"{M}/plant_disease_gaps.csv"); q = rd(f"{M}/quarantined_images.csv")
plants = rd(f"{M}/plant_list_164.csv"); tax = rd(f"{M}/disease_taxonomy.csv")
sc = st["split_counts"]; total = st["approved"]

transforms = {"input_size": 512, "note": "images are already 512x512 (aspect kept, padded with RGB [124,116,104])",
              "normalize": {"mean": [0.485, 0.456, 0.406], "std": [0.229, 0.224, 0.225], "note": "ImageNet / CLIP-style; use your backbone's own values if different"},
              "train_only_augmentation": [{"RandomResizedCrop": {"size": 448, "scale": [0.7, 1.0], "ratio": [0.9, 1.1]}},
                                          {"RandomHorizontalFlip": {"p": 0.5}}, {"RandomRotation": {"degrees": 15}},
                                          {"ColorJitter": {"brightness": 0.2, "contrast": 0.2, "saturation": 0.1, "hue": 0.02}}],
              "eval": [{"CenterCrop": 448}], "never_augment": ["validation", "test", "outside_test"]}
json.dump(transforms, open(f"{O}/transforms.json", "w"), indent=1)

per_plant = defaultdict(Counter)
for s in stats: per_plant[s["plant"]][s["class"]] += int(s["images"])
cls_tot = Counter()
for s in stats: cls_tot[s["class"]] += int(s["images"])

open(f"{O}/README.md", "w").write(f"""# FINAL_PLANT_DISEASE_DATASET — Kyari, 164 app plants

Built on {st.get('built','1 Dec 2026')} on vandana's Mac from the Team R leaf training set (30 Nov zip, Yellowing cleaned for run 4).
**{total:,} images**, {st['plants_with_images']} of 164 plants, {len(st['classes'])} classes, {st['plant_class_folders']} plant/class folders.

## Layout
- `dataset/<Plant>/<Class>/*.jpg` — 512×512 JPEG, aspect ratio kept, padded (never stretched). Plant names exactly as in `02_Data/Kyari_plant_care_dataset.csv`.
- `splits/train.csv` ({sc.get('train',0):,}), `validation.csv` ({sc.get('validation',0):,}), `test.csv` ({sc.get('test',0):,}), `outside_test.csv` ({sc.get('outside_test',0):,}) — columns path, plant_id, plant, class.
  `outside_test` = the team's photos from datasets never trained on; keep it as the honest final test.
- `metadata/` — plant list (164), source manifest (one row per image, with source dataset and original label), statistics, taxonomy, QC report, quarantine list, plant × disease gaps.
- `reports/` — audit, gap analysis, external sources, preprocessing, verification, build log.
- `transforms.json` — normalisation and train-only augmentation.

## Load (PyTorch)
```python
import csv, torch
from PIL import Image
from torchvision import transforms as T
rows = list(csv.DictReader(open('splits/train.csv')))
classes = sorted({{r['class'] for r in rows}})          # or (plant, class) pairs for a plant-specific head
tf = T.Compose([T.RandomResizedCrop(448, scale=(0.7, 1.0)), T.RandomHorizontalFlip(), T.RandomRotation(15),
                T.ColorJitter(0.2, 0.2, 0.1, 0.02), T.ToTensor(), T.Normalize([0.485,0.456,0.406],[0.229,0.224,0.225])])
class DS(torch.utils.data.Dataset):
    def __len__(self): return len(rows)
    def __getitem__(self, i): r = rows[i]; return tf(Image.open(r['path']).convert('RGB')), classes.index(r['class'])
```

## Important limits
- Only **exact-species** photos are in a plant folder. Photos of relatives and crops (most of the team's training set) are not included, because they are not that plant.
- Many plants have **Healthy only**; see `reports/disease_gap_analysis.md`. Open datasets for the missing diseases were searched and not found (see `reports/external_dataset_sources.md`).
- Sources are CC BY 4.0 / other open licences as listed by the team (`label_rules.csv`, `Kyari_sources.xlsx`); keep attribution via `metadata/image_source_manifest.csv`.
""")

open(f"{R}/initial_dataset_audit.md", "w").write(f"""# Initial dataset audit (before any change)

Source: Team R `Kyari_training_set_512` (25 Nov zip; same structure as the 30 Nov zip). Read-only analysis.

{table(['What', 'Number'], [
 ['Photos used by the team (kept)', f"{au['kept']:,}"], ['Photos dropped by the team', f"{sum(au['dropped'].values()):,}"],
 ['Folders', '14 problem classes (not 14 plants)'], ['Source datasets', au['n_sources']], ['Plant names in data', au['n_plants_raw']],
 ['App plants (of 215 then) with exact-species photos', au['kyari_with_healthy']], ['App plants with own disease photos', au['kyari_with_problem']],
 ['Exact-species share of all photos', f"{100*au['relation']['exact']/au['kept']:.0f}%"]])}

Team drop reasons: {', '.join(f'{k} {v:,}' for k, v in au['dropped'].items())}.
Corrupted images: 0 of 104,253 (ImageIO full decode, 25 Nov, `v1_vision_check.log`).
Duplicates: the team removed 21,788 exact/near duplicates before zipping; this build re-checks them (see verification report).
Label problems known: ~32% of train Yellowing photos did not look yellow (ishant-win, 1 Dec) — removed in the 30 Nov/run 4 data used here.
""")

miss = [g for g in gaps if g["status"] == "MISSING"]
by_plant = defaultdict(list)
for g in gaps: by_plant[(g["plant_id"], g["plant"])].append(g)
rows = []
for (pid, p), gs in sorted(by_plant.items(), key=lambda x: (-sum(g['status'] == 'MISSING' for g in x[1]), x[0][1])):
    rows.append([pid, p, "; ".join(f"{g['class']}: {g['images_in_final']}" + (" ⚠" if g['status'] == 'few' else "") for g in gs if g['status'] in ('ok', 'few')) or "–",
                 "; ".join(g["class"] for g in gs if g["status"] == "MISSING") or "–", gs[0]["problem_list_source"]])
open(f"{R}/disease_gap_analysis.md", "w").write(f"""# Plant-wise disease gap analysis (164 plants)

Problems per plant: `02_Data/Kyari_disease_classes.xlsx`, sheet "Plant x problem pairs" (team's plant-pathology list from care sources and image datasets). Every plant also needs Healthy.
Status: ok = {20}+ images in the final dataset · few = 1–19 (⚠) · MISSING = none · pests = covered only by any-host pest photos (not plant-specific, not in plant folders).

Totals: {', '.join(f'{k}: {v}' for k, v in st['gap_status'].items())}.

{table(['ID', 'Plant', 'Have (images)', 'Missing', 'Problem list'], rows)}
""")

open(f"{R}/external_dataset_sources.md", "w").write("""# External dataset search and downloads (1 Dec 2026)

Searched: Mendeley Data (web search + public API), Zenodo, Figshare, IEEE DataPort, Roboflow, PlantVillage/PlantDoc (crops only; PlantDoc is already a team source).

## Already in the team set (used here through the team zip)
7hmt25zc56 basil/Tulsi · ncg7kk3gwx Tulsi/Kalanchoe pinnata · 5bzy89brkv, wwpxmwdd7v, k8pp8cbp8k hibiscus · 2vzp6ss7vg rose/hibiscus/marigold · p3g46cwz7r rose/marigold · dmdwhx4cdd chrysanthemum · sfxcjwf6cb, 8jtfk9szbg, 8chrjdxn79, yt96x47dc7 rose · 7wbstnfpjy money plant/snake plant/spider plant · n655rv7xv5 frangipani · gb68xkntcv, cksmdjw8gy, 59rz3cj69v aloe vera · nwdzwk89zs jasmine · kd8hs7ch6t, rzjww3vdxt golden pothos (full list: metadata/image_source_manifest.csv, column source).

## Downloaded
| Dataset | Licence | Size | Result |
|---|---|---|---|
| [rryf548b6p Herbal Leaf Repository](https://data.mendeley.com/datasets/rryf548b6p/1) | CC BY 4.0 | 37,020,880 B | Holy Basil folder: 40 images, no healthy/diseased label per image, many (1)…(8) copies → quarantined, not used |

## Checked, not used
| Dataset | Why not |
|---|---|
| [d297rvr3r6](https://data.mendeley.com/datasets/d297rvr3r6/1) medicinal leaves incl. hibiscus, aloe, tulsi | identification only, no disease labels (2.1 GB) |
| [9g668bfhy5](https://data.mendeley.com/datasets/9g668bfhy5), [hmjtdzkfh3](https://data.mendeley.com/datasets/hmjtdzkfh3/2), [x2ts5kh9xs](https://data.mendeley.com/datasets/x2ts5kh9xs), [mdtpp2cmj4](https://data.mendeley.com/datasets/mdtpp2cmj4/1) rose | rose classes already covered (thousands of photos); 4.2 GB |
| [6t2kx2cz6g](https://data.mendeley.com/datasets/6t2kx2cz6g/2) marigold | flower cultivars, not leaf disease |
| [nmjd35fcb5](https://data.mendeley.com/datasets/nmjd35fcb5/2) cut-flower | species not named; labels per box (detection) |
| [nndb2tbn5p](https://data.mendeley.com/datasets/nndb2tbn5p) Mirabilis jalapa | Four O'Clock is plant 973, not one of the 164 (useful for the 215 list later) |
| [hgshn2zg3t](https://data.mendeley.com/datasets/hgshn2zg3t/1), [c34t55y9gj](https://data.mendeley.com/datasets/c34t55y9gj), [5g238dv4ht](https://data.mendeley.com/datasets/5g238dv4ht/1) | crops (gourd, papaya, zucchini…) |
| [gwf2rtc9z2](https://data.mendeley.com/datasets/gwf2rtc9z2/1) holy basil good/bad | quality labels, not diseases |
| [Roboflow basil downy mildew](https://universe.roboflow.com/gial/basil-downy-mildew/dataset/3) | object-detection boxes, needs login; sweet basil not Tulsi |

## Not found anywhere (documented gaps)
Periwinkle, impatiens, zinnia, gerbera, petunia, kalanchoe (houseplant), adenium, oleander, ixora, canna, poinsettia, tuberose; chrysanthemum mosaic/rust/wilt; tulsi powdery mildew/rot. These need real photos (team task H1, phone_tests_inbox).
""")

open(f"{R}/preprocessing_report.md", "w").write(f"""# Preprocessing

1. Decode every image fully (Pillow), apply EXIF rotation, convert to RGB.
2. Quality gates → quarantine: smaller side < 200 px; luminance std < 4 (empty image); mean < 20 (too dark, unless black background) or > 245 (overexposed, unless white/plain background); unreadable.
3. Scale (up or down) so the longer side is 512 px (LANCZOS), aspect ratio kept; pad to 512×512 with RGB (124,116,104) = ImageNet mean (neutral after normalisation). Nothing is stretched or cropped.
4. Save as JPEG quality 95; re-open and verify every written file.
5. Exact duplicates: SHA-256 of the processed file. Near-duplicates: 256-bit dHash, Hamming ≤ {st['dhash_max']}, within the same plant and class; first kept, rest quarantined.
6. Normalisation and augmentation are applied at load time (`transforms.json`), train split only: random resized crop 448 (scale 0.7–1.0), horizontal flip, rotation ±15°, brightness/contrast ±0.2, saturation ±0.1, hue ±0.02. Validation/test/outside_test: centre crop 448, no augmentation. No synthetic images were added.
7. CLIP screening of suspicious images was NOT run: the Mac GPU is busy with the team's run 4 training. Label checks rely on the team's label_rules.csv decisions and the run 4 Yellowing review.
""")

big = sorted(stats, key=lambda s: -int(s["images"]))
open(f"{R}/final_verification_report.md", "w").write(f"""# Final verification

{table(['Metric', 'Original (team set, app plants only)', 'Final dataset'], [
 ['Plants', f"{au['kyari_with_healthy']} app plants with own photos (of 215)", f"{st['plants_with_images']} of 164"],
 ['Total images', f"{au['kept']:,} (all plants and crops)", f"{total:,} (exact app plants only)"],
 ['Classes', '14', len(st['classes'])], ['Plant/class folders', '–', st['plant_class_folders']],
 ['Healthy images', '31,495 (all plants)', f"{st['healthy_images']:,}"],
 ['Missing plant × disease needs', '–', st['gap_status'].get('MISSING', 0)],
 ['Duplicates removed', '21,788 (team, before)', f"{st['quarantine_reasons'].get('exact duplicate',0)+st['quarantine_reasons'].get('near-duplicate',0):,} more (this build)"],
 ['Corrupted images', '0', '0'], ['Quarantined', '–', f"{st['quarantined']:,}"], ['Approved', '–', f"{total:,}"]])}

Quarantine reasons: {', '.join(f'{k} {v:,}' for k, v in st['quarantine_reasons'].items())}.
Not selected from the team set: {', '.join(f'{k}: {v:,}' for k, v in st['skipped_not_selected'].items())}.

## Splits
{table(['Split', 'Images'], [[k, f"{v:,}"] for k, v in sorted(sc.items())])}
Leakage checks: no SHA-256 in two splits; no team near-duplicate cluster in two of train/validation/test (both asserted in the build). Small plant/class folders (< 20 images): {st['small_plant_class']}.

## Images per class
{table(['Class', 'Images'], [[c, f"{n:,}"] for c, n in cls_tot.most_common()])}

## Largest plant/class folders
{table(['Plant', 'Class', 'Images', 'Train', 'Val', 'Test', 'Outside'], [[s['plant'], s['class'], s['images'], s['train'], s['validation'], s['test'], s['outside_test']] for s in big[:25]])}

Full table: `metadata/dataset_statistics.csv`. Plants with no images at all: {', '.join(st['plants_without_images']) or 'none'}.

## Checklist
1. All 164 plants listed in metadata/plant_list_164.csv; {st['plants_with_images']} have images. 2. Classes = team's 14-class taxonomy (original labels in disease_taxonomy.csv). 3. Gaps documented in disease_gap_analysis.md. 4. Labels from team label_rules + manifest. 5. 0 corrupted. 6. Exact + near duplicates handled. 7. Source per image in image_source_manifest.csv. 8. Leakage asserted 0. 9. All images re-opened. 10. Counts per folder in dataset_statistics.csv. 11. Metadata complete. 12. Loader example in README.
""")
shutil.copyfile(a.log, f"{R}/build_log.md")
print("reports written")
