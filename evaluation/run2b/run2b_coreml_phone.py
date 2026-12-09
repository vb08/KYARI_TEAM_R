"""
Purpose: score run 2 B (the app's leaf model) on the team phone photos, using its Core ML export
         KyariLeafProblem_B.mlpackage (same answer as PyTorch on 100% of 140 check photos, 4 Dec) because b2_leaf_v2/bestB.pt is gone.
Inputs:  <Team R> ; vee/phone_check/phone_leaf_labels.csv ; 06_Apps/Kyari_mac_kit/phone_tests/<photo>
Output:  stdout table + <out>/run2b_phone_answers.csv (photo, label, run2b)
Note:    Colab scored with a flip average (test-time augmentation); Core ML here scores the photo once (difference usually < 1 point).
Run:     ~/kyari_coreml/bin/python run2b_coreml_phone.py "<Team R>" <out dir>
"""
import csv, os, sys, coremltools as ct
from PIL import Image, ImageOps
T, OUT = sys.argv[1], sys.argv[2]
M = ct.models.MLModel(os.path.expanduser('~/kyari_out/KyariLeafProblem_B.mlpackage'))
def prep(im):
    w, h = im.size; k = 224 / min(w, h); im = im.resize((max(224, round(w * k)), max(224, round(h * k))), Image.BILINEAR)
    l, u = (im.width - 224) // 2, (im.height - 224) // 2; return im.crop((l, u, l + 224, u + 224))
rows = [r for r in csv.DictReader(open(os.path.join(T, 'vee/phone_check/phone_leaf_labels.csv'))) if r['label'] != 'skip']
out = []
for r in rows:
    im = ImageOps.exif_transpose(Image.open(os.path.join(T, '06_Apps/Kyari_mac_kit/phone_tests', r['photo']))).convert('RGB')
    pr = M.predict({'image': prep(im)}); p = pr.get('classLabel') or max(next(v for v in pr.values() if isinstance(v, dict)).items(), key=lambda kv: kv[1])[0]
    out.append({'photo': r['photo'], 'label': r['label'], 'run2b': p})
n = len(out); top1 = sum(o['label'] == o['run2b'] for o in out) / n
hvp = sum((o['label'] == 'Healthy') == (o['run2b'] == 'Healthy') for o in out) / n
H = [o for o in out if o['label'] == 'Healthy']; kept = sum(o['run2b'] == 'Healthy' for o in H) / len(H)
print(f'run 2 B (Core ML) on {n} phone photos: top-1 {top1:.1%} | healthy vs problem {hvp:.1%} | Healthy kept {kept:.0%} ({len(H)})')
print('wrong:', [(o['photo'], o['label'], o['run2b']) for o in out if o['label'] != o['run2b']])
w = csv.DictWriter(open(os.path.join(OUT, 'run2b_phone_answers.csv'), 'w', newline=''), fieldnames=['photo', 'label', 'run2b']); w.writeheader(); w.writerows(out)
