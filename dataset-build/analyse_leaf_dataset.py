"""
Purpose: Read-only overview of the Kyari leaf-problem training set (Kyari_training_set_512): which plants,
         classes, sources, splits, and how it covers the Kyari plant list. Changes no input file.
Inputs:  <data>/manifest.csv (one row per original image incl. dropped ones), <data>/label_rules.csv,
         Team R/02_Data/Kyari_plant_care_dataset.csv (Kyari plant list, names exact).
Outputs: <out>/stats.json (all numbers used in the report), <out>/plant_x_class.csv (kept photos per plant x class),
         <out>/kyari_coverage.csv (one row per Kyari plant: healthy/problem photos, exact species only),
         <out>/sources.csv (per source dataset).
Run:     python3 -I analyse_leaf_dataset.py ~/kyari_data "<Team R>/02_Data/Kyari_plant_care_dataset.csv" ~/Kyari_local/dataset_analysis
Checked: kept rows (split not empty) must equal the image files on disk per split (asserted below);
         CSVs read with utf-8-sig (LESSONS: Excel BOM).
"""
import csv, json, os, sys, statistics
from collections import Counter, defaultdict

SPLITS = ["train", "val", "test", "test_unseen_source"]
HEALTHY = "Healthy"
NON_PLANT_LABELS = {"Any host", "None"}   # manifest 'plant' values that are not a species


def read_csv(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def count_files(root, split):
    return sum(len(files) for _, _, files in os.walk(os.path.join(root, split)))


def main(data, kyari_csv, out):
    os.makedirs(out, exist_ok=True)
    rows = read_csv(os.path.join(data, "manifest.csv"))
    kyari = read_csv(kyari_csv)
    kyari_names = [k["common_name"] for k in kyari]
    kept = [r for r in rows if r["split"]]

    # check: manifest agrees with the files on disk
    on_disk = {s: count_files(data, s) for s in SPLITS}
    in_manifest = Counter(r["split"] for r in kept)
    assert all(on_disk[s] == in_manifest[s] for s in SPLITS), (on_disk, in_manifest)

    classes = sorted({r["our_class"] for r in kept})
    plants = sorted({r["plant"] for r in kept})
    st = {"rows_manifest": len(rows), "kept": len(kept), "on_disk": on_disk,
          "dropped": Counter(r["decision"] for r in rows if not r["split"]),
          "classes": classes, "n_plants_raw": len(plants), "n_sources": len({r["source"] for r in kept})}

    def ctr(key, subset=kept):
        return dict(Counter(r[key] for r in subset).most_common())

    for k in ["relation", "background", "country"]:
        st[k] = ctr(k)
        st[k + "_outside"] = ctr(k, [r for r in kept if r["split"] == "test_unseen_source"])
    st["class_split"] = {c: {s: sum(1 for r in kept if r["our_class"] == c and r["split"] == s) for s in SPLITS} for c in classes}
    st["class_relation"] = {c: ctr("relation", [r for r in kept if r["our_class"] == c]) for c in classes}
    w = [int(r["width"]) for r in kept if r["width"].isdigit()]
    h = [int(r["height"]) for r in kept if r["height"].isdigit()]
    sh = [float(r["sharpness"]) for r in kept if r["sharpness"]]
    st["size"] = {"width_median": statistics.median(w), "height_median": statistics.median(h),
                  "min_side_min": min(min(a, b) for a, b in zip(w, h)), "sharpness_median": round(statistics.median(sh), 1)}

    # plant x class (all relations)
    pxc = defaultdict(Counter)
    for r in kept:
        pxc[r["plant"]][r["our_class"]] += 1
    with open(os.path.join(out, "plant_x_class.csv"), "w", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["plant", "in_kyari_list", "total"] + classes)
        for p in sorted(pxc, key=lambda p: -sum(pxc[p].values())):
            wr.writerow([p, p in kyari_names, sum(pxc[p].values())] + [pxc[p][c] for c in classes])

    # Kyari coverage: exact-species photos only (relation == exact)
    exact = defaultdict(Counter)
    anyrel = defaultdict(Counter)
    for r in kept:
        anyrel[r["plant"]][r["our_class"]] += 1
        if r["relation"] == "exact":
            exact[r["plant"]][r["our_class"]] += 1
    cov = []
    for k in kyari:
        n = k["common_name"]
        e = exact.get(n, Counter())
        probs = {c: e[c] for c in classes if c not in (HEALTHY,) and e[c]}
        cov.append({"plant_id": k["plant_id"], "common_name": n, "scientific_name": k["scientific_name"],
                    "healthy_exact": e[HEALTHY], "problem_exact": sum(probs.values()),
                    "problem_classes": "; ".join(f"{c} {v}" for c, v in sorted(probs.items(), key=lambda x: -x[1])),
                    "all_relations_total": sum(anyrel.get(n, Counter()).values())})
    with open(os.path.join(out, "kyari_coverage.csv"), "w", newline="") as f:
        wr = csv.DictWriter(f, fieldnames=list(cov[0]))
        wr.writeheader(); wr.writerows(cov)
    st["kyari_total"] = len(kyari)
    st["kyari_with_healthy"] = sum(1 for c in cov if c["healthy_exact"])
    st["kyari_with_problem"] = sum(1 for c in cov if c["problem_exact"])
    st["kyari_with_both"] = sum(1 for c in cov if c["healthy_exact"] and c["problem_exact"])
    st["kyari_none"] = [c["common_name"] for c in cov if not c["all_relations_total"]]
    st["kyari_problem_plants"] = {c["common_name"]: c["problem_classes"] for c in cov if c["problem_exact"]}
    st["non_kyari_plants"] = {p: sum(pxc[p].values()) for p in plants if p not in kyari_names and p not in NON_PLANT_LABELS}
    st["non_plant_labels"] = {p: sum(pxc[p].values()) for p in plants if p in NON_PLANT_LABELS}
    st["healthy_photos_per_kyari_plant"] = sorted((c["healthy_exact"] for c in cov if c["healthy_exact"]))

    # sources
    src = defaultdict(lambda: {"photos": 0, "splits": Counter(), "classes": Counter(), "plants": Counter(), "country": Counter(), "background": Counter()})
    for r in kept:
        s = src[r["source"]]; s["photos"] += 1
        for k2, key in [("splits", "split"), ("classes", "our_class"), ("plants", "plant"), ("country", "country"), ("background", "background")]:
            s[k2][r[key]] += 1
    with open(os.path.join(out, "sources.csv"), "w", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["source", "photos", "splits", "classes", "top_plants", "country", "background"])
        for k2, s in sorted(src.items(), key=lambda x: -x[1]["photos"]):
            fmt = lambda c, n=4: "; ".join(f"{a} {b}" for a, b in c.most_common(n))
            wr.writerow([k2, s["photos"], fmt(s["splits"]), fmt(s["classes"], 14), fmt(s["plants"]), fmt(s["country"], 2), fmt(s["background"], 2)])
    st["outside_sources"] = sorted({r["source"] for r in kept if r["split"] == "test_unseen_source"})
    with open(os.path.join(out, "stats.json"), "w") as f:
        json.dump(st, f, indent=1, default=dict)
    print(f"kept {len(kept)} (disk {sum(on_disk.values())}), classes {len(classes)}, raw plants {len(plants)}, "
          f"Kyari plants {len(kyari)}: healthy {st['kyari_with_healthy']}, problem {st['kyari_with_problem']}, none {len(st['kyari_none'])}")


if __name__ == "__main__":
    main(*[os.path.expanduser(a) for a in sys.argv[1:4]])
