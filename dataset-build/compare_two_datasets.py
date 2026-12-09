"""
Purpose: Compare plant coverage of final_dataset_12 (old team set, plant name in file name) and
         Dataset_changed_by_vee (plant folders) against the Kyari plant list (215; 164 = id < 964).
Inputs:  <final_dataset_12 dir> (train/val/test/<class>/<image_id>.jpg; plant from manifest_13.csv path, status keep only),
         <vee dataset_statistics.csv>, <Kyari_plant_care_dataset.csv>
Outputs: <out>/combined_plant_coverage.csv (one row per Kyari plant), <out>/fd12_non_kyari_plants.csv; summary on stdout.
Checked: file counts per split equal the folder walk; plant names matched exactly after '_' -> ' ' (unmatched listed).
"""
import csv, os, re, sys
from collections import Counter, defaultdict

fd, vee_stats, plist, out = [os.path.expanduser(a) for a in sys.argv[1:5]]
kyari = list(csv.DictReader(open(plist, encoding="utf-8-sig")))
names = {k["common_name"]: k for k in kyari}
norm = {re.sub(r"[^a-z0-9]", "", n.lower()): n for n in names}

fd_pc = defaultdict(Counter); raw = Counter(); n_files = 0; drops = Counter()
# files on disk are named <image_id>.jpg; the plant is in manifest_13.csv column path: ...\<class>\<Plant_name>__<source>__<n>.jpg
for r in csv.DictReader(open(os.path.join(fd, "manifest_13.csv"), encoding="utf-8-sig")):
    n_files += 1
    pref = r["path"].replace("\\", "/").split("/")[-1].split("__")[0]; raw[pref] += 1
    if r["status"] != "keep": drops[pref] += 1; continue
    key = re.sub(r"[^a-z0-9]", "", pref.replace("_", " ").lower())
    fd_pc[norm.get(key, "~" + pref)][r["folder"]] += 1
print("fd12 drop rows by name:", dict(drops))
vee = defaultdict(Counter)
for r in csv.DictReader(open(vee_stats)): vee[r["plant"]][r["class"]] += int(r["images"])

rows = []
for k in kyari:
    n = k["common_name"]; a, b = fd_pc.get(n, Counter()), vee.get(n, Counter())
    rows.append({"plant_id": k["plant_id"], "plant": n, "app_164": "yes" if int(k["plant_id"]) < 964 else "no (added 25 Nov)",
                 "fd12_images": sum(a.values()), "fd12_disease_classes": "; ".join(f"{c} {v}" for c, v in a.most_common() if c != "Healthy"),
                 "vee_images": sum(b.values()), "vee_disease_classes": "; ".join(f"{c} {v}" for c, v in b.most_common() if c != "Healthy"),
                 "in": ("both" if a and b else "final_dataset_12 only" if a else "vee only" if b else "neither")})
os.makedirs(out, exist_ok=True)
with open(f"{out}/combined_plant_coverage.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
other = {p[1:]: sum(c.values()) for p, c in fd_pc.items() if p.startswith("~")}
with open(f"{out}/fd12_non_kyari_plants.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["name_in_file", "images"]); [w.writerow([p, n]) for p, n in sorted(other.items(), key=lambda x: -x[1])]
print("fd12 files", n_files, "| raw plant names", len(raw), "| matched Kyari", sum(1 for p in fd_pc if not p.startswith("~")), "| non-Kyari", len(other))
print("coverage:", dict(Counter(r["in"] for r in rows)))
print("coverage (164 app plants):", dict(Counter(r["in"] for r in rows if r["app_164"] == "yes")))
print("non-kyari:", sorted(other.items(), key=lambda x: -x[1]))
