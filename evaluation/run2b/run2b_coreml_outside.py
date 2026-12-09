"""
Purpose: coordinator item 3 (msg 2026-12-07_1000) — same-photo comparison of run 2 B (Core ML export; .pt is gone) with vee7 on the 2,347 outside photos.
Inputs:  ~/kyari_run4/data/test_unseen_source/<class>/<file> ; <Team R>/Kyari_colab_results/vee7/predictions_outside.csv (file,true,pred,conf)
Output:  stdout comparison + <out>/run2b_outside_answers.csv. Note: Core ML scores once (Colab used a flip average).
Run:     ~/kyari_coreml/bin/python run2b_coreml_outside.py "<Team R>" <out>
"""
import csv, os, sys, coremltools as ct
from collections import Counter
from PIL import Image, ImageOps
T, OUT = sys.argv[1], sys.argv[2]
D = os.path.expanduser('~/kyari_run4/data/test_unseen_source')
M = ct.models.MLModel(os.path.expanduser('~/kyari_out/KyariLeafProblem_B.mlpackage'))
def prep(im):
    w, h = im.size; k = 224 / min(w, h); im = im.resize((max(224, round(w * k)), max(224, round(h * k))), Image.BILINEAR)
    l, u = (im.width - 224) // 2, (im.height - 224) // 2; return im.crop((l, u, l + 224, u + 224))
v7 = {r['file']: r for r in csv.DictReader(open(os.path.join(T, 'Kyari_colab_results/vee7/predictions_outside.csv')))}
out = []
for c in sorted(os.listdir(D)):
    for f in sorted(os.listdir(os.path.join(D, c))):
        im = ImageOps.exif_transpose(Image.open(os.path.join(D, c, f))).convert('RGB')
        pr = M.predict({'image': prep(im)}); p = pr.get('classLabel') or max(next(v for v in pr.values() if isinstance(v, dict)).items(), key=lambda kv: kv[1])[0]
        out.append({'file': f, 'true': c, 'run2b': p, 'vee7': v7.get(f, {}).get('pred', '')})
n = len(out); both = [o for o in out if o['vee7']]
acc = lambda k, rs: sum(o['true'] == o[k] for o in rs) / len(rs)
print(f'outside photos {n}, matched with vee7 {len(both)}')
print(f'top-1 run 2 B {acc("run2b", both):.1%} | vee7 B {acc("vee7", both):.1%}')
for c in sorted({o["true"] for o in both}):
    rs = [o for o in both if o['true'] == c]; print(f'  {c} ({len(rs)}): run 2 B {acc("run2b", rs):.0%} | vee7 B {acc("vee7", rs):.0%}')
w = csv.DictWriter(open(os.path.join(OUT, 'run2b_outside_answers.csv'), 'w', newline=''), fieldnames=list(out[0])); w.writeheader(); w.writerows(out)
