"""
Purpose: Build FINAL_PLANT_DISEASE_DATASET for the 164 Kyari app plants from the team's training set:
         plant/disease folders, quality control, leak-safe 70/15/15 splits, metadata, reports.
Inputs:  --data   unzipped training set (train/val/test/test_unseen_source/<class>/<file> + manifest.csv)
         --plants  Team R/02_Data/Kyari_plant_care_dataset.csv (app plants = plant_id < 964)
         --pairs   plant_problem_pairs.csv (export of Kyari_disease_classes.xlsx "Plant x problem pairs")
         --external-quarantine  folder of downloaded images that could not be labelled (copied to quarantine list only)
         --out    output folder (FINAL_PLANT_DISEASE_DATASET)
Outputs: <out>/dataset/<Plant>/<Class>/*.jpg (512x512, aspect kept, padded), <out>/splits/{train,validation,test,outside_test}.csv,
         <out>/metadata/*.csv, <out>/reports/*.md (written by write_reports.py from <out>/metadata/stats.json)
Run:     ~/kyari_env/bin/python build_final_dataset.py --data ~/kyari_run4/data --plants ... --pairs ... --out ...
Rules:   only exact-species photos of the 164 plants are placed in a plant folder (relatives and crop photos are not that plant);
         nothing in --data is changed (read-only); every excluded image is listed with its reason.
Checked: each written image is re-opened; SHA-256 exact duplicates and 256-bit dHash (Hamming <= DHASH_MAX) near-duplicates
         are found on the processed pixels; split groups (dHash clusters) never cross splits (asserted).
"""
import argparse, csv, hashlib, json, os, random, re, sys
from collections import Counter, defaultdict
from PIL import Image, ImageOps, ImageStat

APP_MAX_ID = 964          # plant_id < 964 = the 164 original app plants
SIZE = 512                # output side (px)
PAD_RGB = (124, 116, 104) # ImageNet mean colour, so padding is neutral after normalisation
MIN_SIDE = 200            # smaller originals -> quarantine (too little detail)
DARK, BRIGHT = 20, 245    # mean luminance limits -> quarantine (not applied to photos the team tagged black/white background)
MIN_STD = 4               # luminance std below this = empty image -> quarantine (10 was tested 1 Dec: flagged real dried aloe leaves on black)
DHASH_MAX = 5             # Hamming distance for near-duplicates (256-bit dHash). 64-bit/<=4 was tested 1 Dec and flagged different leaves on white backgrounds
SPLIT = (0.70, 0.15, 0.15)
SMALL_CLASS = 20          # plant x class with fewer images is flagged
SEED = 2026
JPEG_Q = 95


def rd(p):
    with open(p, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def wr(p, rows, fields=None):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    fields = fields or (list(rows[0]) if rows else ["empty"])
    with open(p, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields); w.writeheader(); w.writerows(rows)


def safe(name):
    return re.sub(r"[^A-Za-z0-9()'&.,+ -]", "_", name).strip()


def dhash(img):
    g = img.convert("L").resize((17, 16), Image.BILINEAR)
    px = g.tobytes()
    return sum(1 << i for i in range(256) if px[(i // 16) * 17 + i % 16] > px[(i // 16) * 17 + i % 16 + 1])


def letterbox(img):
    img = ImageOps.exif_transpose(img).convert("RGB")
    img = ImageOps.contain(img, (SIZE, SIZE), Image.LANCZOS)   # scales up or down to fit 512, keeps aspect ratio, never stretches
    canvas = Image.new("RGB", (SIZE, SIZE), PAD_RGB)
    canvas.paste(img, ((SIZE - img.width) // 2, (SIZE - img.height) // 2))
    return canvas, img.size


def main():
    ap = argparse.ArgumentParser()
    for k in ["data", "plants", "pairs", "out"]: ap.add_argument("--" + k, required=True)
    ap.add_argument("--external-quarantine", default="")
    a = ap.parse_args()
    out = os.path.expanduser(a.out); data = os.path.expanduser(a.data)
    plants = [p for p in rd(a.plants) if int(p["plant_id"]) < APP_MAX_ID]
    assert len(plants) == 164, len(plants)
    names = {p["common_name"]: p for p in plants}
    wr(f"{out}/metadata/plant_list_164.csv",
       [{k: p[k] for k in ["plant_id", "common_name", "scientific_name", "top_category", "sub_category"]} for p in plants])

    man = rd(os.path.join(data, "manifest.csv"))
    st = {"manifest_rows": len(man)}
    kept = [r for r in man if r["split"]]
    st["kept_in_team_set"] = len(kept)
    # files the team removed after the manifest (run 4 Yellowing clean-up) no longer exist on disk
    def src_path(r): return os.path.join(data, r["split"], r["file"].replace("\\", "/"))
    cand, skipped = [], Counter()
    for r in kept:
        if r["plant"] not in names: skipped["not one of the 164 plants (crop, relative species, any-host, not-a-leaf)"] += 1; continue
        if r["relation"] != "exact": skipped["photo of a related species, not this plant"] += 1; continue
        if not os.path.exists(src_path(r)): skipped["removed by team clean-up (run 4 exclude list)"] += 1; continue
        cand.append(r)
    st["skipped_not_selected"] = dict(skipped); st["candidates"] = len(cand)
    print("candidates", len(cand), dict(skipped), flush=True)

    quarantine, approved, sha_seen, qc = [], [], {}, []
    for i, r in enumerate(cand):
        p = src_path(r); reason = ""
        try:
            with Image.open(p) as im:
                im.load(); w0, h0 = im.size
                if min(w0, h0) < MIN_SIDE: reason = f"too small ({w0}x{h0})"
                else:
                    stl = ImageStat.Stat(im.convert("L")); lum, sd = stl.mean[0], stl.stddev[0]
                    if sd < MIN_STD: reason = f"almost blank (contrast std {sd:.0f})"
                    elif lum < DARK and r["background"] != "black": reason = f"too dark (mean {lum:.0f})"
                    elif lum > BRIGHT and r["background"] not in ("white", "plain"): reason = f"overexposed (mean {lum:.0f})"
                    else:
                        img, inner = letterbox(im)
        except Exception as e:
            reason = f"unreadable ({type(e).__name__})"
        if reason:
            quarantine.append({"source_file": p, "plant": r["plant"], "class": r["our_class"], "reason": reason}); continue
        plant_dir, cls_dir = safe(r["plant"]), safe(r["our_class"])
        fn = os.path.basename(r["file"].replace("\\", "/"))
        rel = f"dataset/{plant_dir}/{cls_dir}/{fn}"
        dst = os.path.join(out, rel); os.makedirs(os.path.dirname(dst), exist_ok=True)
        img.save(dst, "JPEG", quality=JPEG_Q)
        h = hashlib.sha256(open(dst, "rb").read()).hexdigest()
        if h in sha_seen:
            os.remove(dst)
            quarantine.append({"source_file": p, "plant": r["plant"], "class": r["our_class"], "reason": f"exact duplicate of {sha_seen[h]}"}); continue
        sha_seen[h] = rel
        approved.append({"path": rel, "plant_id": names[r["plant"]]["plant_id"], "plant": r["plant"], "class": r["our_class"],
                         "original_problem": r["problem"], "source": r["source"], "original_file": r["original"],
                         "team_split": r["split"], "team_cluster": r["cluster"], "country": r["country"], "background": r["background"],
                         "orig_w": w0, "orig_h": h0, "sha256": h, "dhash": f"{dhash(img):064x}"})
        if (i + 1) % 2000 == 0: print(f"processed {i+1}/{len(cand)}", flush=True)

    # near-duplicates: same plant+class, dHash Hamming <= DHASH_MAX -> keep first, quarantine rest
    by_pc = defaultdict(list)
    for r in approved: by_pc[(r["plant"], r["class"])].append(r)
    drop = set()
    for rows in by_pc.values():
        hs = [int(r["dhash"], 16) for r in rows]
        for i in range(len(rows)):
            if rows[i]["path"] in drop: continue
            for j in range(i + 1, len(rows)):
                if rows[j]["path"] not in drop and bin(hs[i] ^ hs[j]).count("1") <= DHASH_MAX:
                    drop.add(rows[j]["path"])
                    quarantine.append({"source_file": rows[j]["original_file"], "plant": rows[j]["plant"], "class": rows[j]["class"],
                                       "reason": f"near-duplicate of {rows[i]['path']}"})
    for r in approved:
        if r["path"] in drop: os.remove(os.path.join(out, r["path"]))
    approved = [r for r in approved if r["path"] not in drop]

    # external images we could not label -> quarantine list only
    if a.external_quarantine:
        for root, _, files in os.walk(os.path.expanduser(a.external_quarantine)):
            for f in files:
                if f.lower().endswith((".jpg", ".jpeg", ".png")):
                    quarantine.append({"source_file": os.path.join(root, f), "plant": "Indian Holy Basil (Tulsi)", "class": "?",
                                       "reason": "external rryf548b6p: no healthy/diseased label per image"})

    # splits: team outside set stays a separate honest test; the rest 70/15/15 by group (team near-dup cluster), stratified
    rng = random.Random(SEED)
    for r in approved: r["split"] = "outside_test" if r["team_split"] == "test_unseen_source" else ""
    groups = defaultdict(list)
    for r in approved:
        if not r["split"]: groups[(r["plant"], r["class"], r["team_cluster"] or r["path"])].append(r)
    by_pc = defaultdict(list)
    for k, rows in groups.items(): by_pc[k[:2]].append(rows)
    for (pl, cl), glist in by_pc.items():
        rng.shuffle(glist); n = sum(len(g) for g in glist); acc = 0
        for g in glist:
            f = acc / n
            s = "train" if f < SPLIT[0] or n < 3 else ("validation" if f < SPLIT[0] + SPLIT[1] else "test")
            for r in g: r["split"] = s
            acc += len(g)
    cl_split = defaultdict(set)
    for r in approved: cl_split[(r["plant"], r["team_cluster"] or r["path"])].add(r["split"])
    leaks = [k for k, v in cl_split.items() if len(v - {"outside_test"}) > 1]
    assert not leaks, leaks[:5]
    sha_split = defaultdict(set)
    for r in approved: sha_split[r["sha256"]].add(r["split"])
    assert all(len(v) == 1 for v in sha_split.values())

    # verify every approved file opens
    bad = 0
    for r in approved:
        try:
            with Image.open(os.path.join(out, r["path"])) as im: im.verify()
        except Exception: bad += 1
    assert bad == 0, bad

    fields = ["path", "plant_id", "plant", "class", "split", "original_problem", "source", "country", "background",
              "orig_w", "orig_h", "sha256", "dhash", "team_split", "original_file"]
    for s in ["train", "validation", "test", "outside_test"]:
        wr(f"{out}/splits/{s}.csv", [{k: r[k] for k in ["path", "plant_id", "plant", "class"]} for r in approved if r["split"] == s],
           ["path", "plant_id", "plant", "class"])
    wr(f"{out}/metadata/image_source_manifest.csv", [{k: r[k] for k in fields} for r in approved], fields)
    wr(f"{out}/metadata/quarantined_images.csv", quarantine, ["source_file", "plant", "class", "reason"])

    # statistics per plant x class
    pc = Counter((r["plant"], r["class"]) for r in approved)
    pcs = Counter((r["plant"], r["class"], r["split"]) for r in approved)
    stats = [{"plant_id": names[p]["plant_id"], "plant": p, "class": c, "images": n,
              **{s: pcs[(p, c, s)] for s in ["train", "validation", "test", "outside_test"]},
              "small_class_flag": "yes" if n < SMALL_CLASS else ""} for (p, c), n in sorted(pc.items())]
    wr(f"{out}/metadata/dataset_statistics.csv", stats)

    # taxonomy: our 14 classes with the original problem names folded into each
    tx = defaultdict(Counter)
    for r in approved: tx[r["class"]][r["original_problem"]] += 1
    wr(f"{out}/metadata/disease_taxonomy.csv",
       [{"class": c, "images": sum(v.values()), "original_labels_included": "; ".join(f"{k} ({n})" for k, n in v.most_common())} for c, v in sorted(tx.items())])

    # gap table for all 164 plants
    pairs = rd(a.pairs); need = defaultdict(set)
    for p in pairs:
        if p["our_class"] not in ("Not a leaf symptom",): need[p["plant"]].add(p["our_class"])
    gaps = []
    for p in plants:
        n = p["common_name"]
        for c in ["Healthy"] + sorted(need[n]):
            k = pc[(n, c)]
            status = "ok" if k >= SMALL_CLASS else ("few" if k else ("pests: any-host photos, not plant-specific" if c == "Visible pests" else "MISSING"))
            gaps.append({"plant_id": p["plant_id"], "plant": n, "class": c, "images_in_final": k, "status": status,
                         "problem_list_source": "Kyari_disease_classes.xlsx" if need[n] else "none listed yet (Healthy only)"})
    wr(f"{out}/metadata/plant_disease_gaps.csv", gaps)

    qc = Counter(q["reason"].split(" (")[0].split(" of ")[0] for q in quarantine)
    st.update({"approved": len(approved), "quarantined": len(quarantine), "quarantine_reasons": dict(qc),
               "plants_with_images": len({r["plant"] for r in approved}), "plants_without_images": sorted(set(names) - {r["plant"] for r in approved}),
               "classes": sorted({r["class"] for r in approved}), "split_counts": dict(Counter(r["split"] for r in approved)),
               "healthy_images": sum(1 for r in approved if r["class"] == "Healthy"),
               "plant_class_folders": len(pc), "small_plant_class": sum(1 for s in stats if s["small_class_flag"]),
               "gap_status": dict(Counter(g["status"] for g in gaps)), "sources": len({r["source"] for r in approved}),
               "size": SIZE, "pad_rgb": PAD_RGB, "dhash_max": DHASH_MAX, "split_ratio": SPLIT, "seed": SEED})
    wr(f"{out}/metadata/quality_control_report.csv", [{"check": k, "result": v} for k, v in [
        ("images opened and re-verified after writing", f"{len(approved)} ok, 0 failed"),
        ("exact duplicates (SHA-256 of processed image)", qc.get("exact duplicate", 0)),
        (f"near-duplicates (dHash Hamming <= {DHASH_MAX}, same plant+class)", qc.get("near-duplicate", 0)),
        (f"too small (< {MIN_SIDE} px side)", qc.get("too small", 0)), (f"almost blank (std < {MIN_STD})", qc.get("almost blank", 0)), (f"too dark (mean < {DARK}, not black-background)", qc.get("too dark", 0)),
        (f"overexposed (mean > {BRIGHT}, not white/plain background)", qc.get("overexposed", 0)), ("unreadable", qc.get("unreadable", 0)),
        ("split leakage: same near-dup cluster in 2 splits", "0 (asserted)"), ("split leakage: same SHA-256 in 2 splits", "0 (asserted)")]])
    json.dump(st, open(f"{out}/metadata/stats.json", "w"), indent=1, default=str)
    print(json.dumps({k: st[k] for k in ["candidates", "approved", "quarantined", "split_counts", "plants_with_images"]}, default=str))


if __name__ == "__main__":
    main()
