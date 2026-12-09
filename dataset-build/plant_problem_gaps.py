"""
Purpose: For every Kyari plant (215): which leaf problems it needs (from Kyari_disease_classes.xlsx
         "Plant x problem pairs" + Healthy for all) and whether the training set has photos for each:
         own species / only relatives / missing. Read-only; proposes, changes nothing shared.
Inputs:  <data>/manifest.csv; <02_Data>/Kyari_plant_care_dataset.csv, Kyari_plant_image_coverage.csv;
         plant_problem_pairs.csv (exported with read_xlsx_sheet.py)
Outputs: <out>/plant_problem_gaps.csv (one row per plant x needed class), <out>/plant_gap_summary.csv (one row per plant)
Run:     python3 -I plant_problem_gaps.py ~/kyari_data "<Team R>/02_Data" ~/Kyari_local/dataset_analysis
Checked: 215 plants out; every needed class gets exactly one status; counts printed.
"""
import csv, sys, os
from collections import Counter, defaultdict

SKIP = {"Not a leaf symptom"}
MULTI_HOST = {"Visible pests"}         # learned from "Any host" pest photos (7,071), valid for every plant           # pairs rows that are not one of the 14 photo classes
MIN_OWN = 30                             # own-species photos per class we call "enough" (assumption, team to confirm)

def rd(p): return list(csv.DictReader(open(p, encoding="utf-8-sig")))

data, d02, out = [os.path.expanduser(a) for a in sys.argv[1:4]]
plants = rd(f"{d02}/Kyari_plant_care_dataset.csv")
pairs = rd(f"{out}/plant_problem_pairs.csv")
cov = {r["plant"]: r for r in rd(f"{d02}/Kyari_plant_image_coverage.csv")}
kept = [r for r in rd(f"{data}/manifest.csv") if r["split"]]
own = defaultdict(Counter)
for r in kept:
    if r["relation"] == "exact": own[r["plant"]][r["our_class"]] += 1
need = defaultdict(set)
for p in pairs:
    if p["our_class"] not in SKIP: need[p["plant"]].add(p["our_class"])

rows, summ = [], []
for p in plants:
    n = p["common_name"]
    classes = ["Healthy"] + sorted(need[n])
    rel = {c.strip() for c in cov.get(n, {}).get("problem_classes", "").split(",") if c.strip()}
    st = Counter()
    for c in classes:
        k = own[n][c]
        if k >= MIN_OWN: s = "ok (own)"
        elif k > 0: s = "few own"
        elif c in MULTI_HOST: s = "multi-host photos"
        elif c != "Healthy" and c in rel: s = "relatives only"
        else: s = "missing"
        st[s] += 1
        rows.append({"plant_id": p["plant_id"], "plant": n, "class": c, "own_photos": k, "status": s})
    summ.append({"plant_id": p["plant_id"], "plant": n, "known_problems": len(classes) - 1,
                 "problems_listed": "yes" if need[n] else "no (not in pairs sheet)",
                 "healthy_own": own[n]["Healthy"],
                 **{k: st[k] for k in ["ok (own)", "few own", "multi-host photos", "relatives only", "missing"]},
                 "needs": "; ".join(f"{r['class']}={r['status']}" for r in rows if r["plant"] == n)})
for name, data_rows in [("plant_problem_gaps.csv", rows), ("plant_gap_summary.csv", summ)]:
    with open(f"{out}/{name}", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(data_rows[0])); w.writeheader(); w.writerows(data_rows)
print("plants", len(summ), "| plant x class rows", len(rows), "|", dict(Counter(r["status"] for r in rows)))
print("by class:", {c: dict(Counter(r["status"] for r in rows if r["class"] == c)) for c in sorted({r["class"] for r in rows})})
