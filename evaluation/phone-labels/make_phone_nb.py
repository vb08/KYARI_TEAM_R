# Build phone_check_leaf.ipynb: leaf-problem answers on the team's real phone photos (06_Apps/Kyari_mac_kit/phone_tests, TEST ONLY)
# for: run 2 B (if its bestB.pt is back on Drive), vee (run 5) B, vee6 B, vee6 A, vee6 B + narrow Yellowing rule.
# Usage: python make_phone_nb.py <out.ipynb>
import json, sys
md = """# Leaf model phone check (vandana, 6 Dec)
Runs the leaf-problem models on the team's **real phone photos** (`06_Apps/Kyari_mac_kit/phone_tests/`, test only, never trained on):
**run 2 B** (team best; used only if `Kyari_colab_results/b2_leaf_v2/bestB.pt` is back), **vee (run 5) B**, **vee6 B**, **vee7 B**, and the candidates
**vee6 B + narrow Yellowing rule** and **vee7 B + narrow Yellowing rule** (if A says Yellowing and B says Healthy or Leaf spot -> Yellowing).
Scores against `vee/phone_check/phone_leaf_labels.csv` (leaf problem per photo, by eye). **Runtime -> T4 GPU -> Run all.** About 10 minutes.
Results: `Kyari_colab_results/phone_check_leaf/` (answers.csv, report.md)."""
code = r'''# Phone check
import os, glob, csv, subprocess, sys
subprocess.run([sys.executable, '-m', 'pip', 'install', '-q', 'open_clip_torch'], check=True)
from google.colab import drive
drive.mount('/content/drive')
cands = glob.glob('/content/drive/MyDrive/Team R') + glob.glob('/content/drive/.shortcut-targets-by-id/*/Team R')
TEAM = cands[0]; RES = os.path.join(TEAM, 'Kyari_colab_results'); OUT = os.path.join(RES, 'phone_check_leaf'); os.makedirs(OUT, exist_ok=True)
import numpy as np, torch, torch.nn as nn, torch.nn.functional as F, open_clip
from PIL import Image, ImageOps
import torchvision.transforms as T
DEV = 'cuda' if torch.cuda.is_available() else 'cpu'
CLASSES = sorted(['Downy mildew', 'Healthy', 'Insect chewing damage', 'Leaf blight', 'Leaf curl', 'Leaf spot', 'Mosaic virus', 'Not a leaf or unclear',
                  'Powdery mildew', 'Rot and wilt', 'Rust', 'Scorch and dry leaf', 'Visible pests', 'Yellowing'])
Yi, Hi, LSi = CLASSES.index('Yellowing'), CLASSES.index('Healthy'), CLASSES.index('Leaf spot')
clip, _, _ = open_clip.create_model_and_transforms('hf-hub:imageomics/bioclip-2'); visual = clip.visual.to(DEV).eval(); del clip
V0 = {k: v.clone() for k, v in visual.state_dict().items()}   # original BioCLIP 2 weights (for A)
MEAN = getattr(visual, 'image_mean', None) or open_clip.OPENAI_DATASET_MEAN; STD = getattr(visual, 'image_std', None) or open_clip.OPENAI_DATASET_STD
tf = T.Compose([T.Resize(224), T.CenterCrop(224), T.ToTensor(), T.Normalize(MEAN, STD)])   # same as the training notebooks' eval_tf
class LeafNet(nn.Module):
    def __init__(s, v): super().__init__(); s.visual = v; s.head = nn.Linear(v.output_dim, 14)
    def forward(s, x): return s.head(F.normalize(s.visual(x), dim=-1) * 16.0)
net = LeafNet(visual).to(DEV).eval()
PH = os.path.join(TEAM, '06_Apps', 'Kyari_mac_kit', 'phone_tests')
photos = sorted(p for p in glob.glob(os.path.join(PH, '**', '*'), recursive=True) if p.lower().endswith(('.jpg', '.jpeg', '.png', '.heic', '.webp')))
print('phone photos', len(photos))
def load(p):
    try: return tf(ImageOps.exif_transpose(Image.open(p)).convert('RGB'))
    except Exception as e: print('cannot read', p, e); return None
X = [load(p) for p in photos]; keep = [k for k, x in enumerate(X) if x is not None]; photos = [photos[k] for k in keep]; X = torch.stack([X[k] for k in keep])
@torch.no_grad()
def run():
    P = []
    for i in range(0, len(X), 32):
        x = X[i:i + 32].to(DEV)
        with torch.autocast(DEV, dtype=torch.float16, enabled=DEV == 'cuda'):
            z = (net(x).float() + net(torch.flip(x, dims=[3])).float()) / 2
        P.append(z.softmax(1).cpu())
    return torch.cat(P).numpy()
def use_B(path):
    net.visual.load_state_dict(V0); net.load_state_dict({k: v.float() for k, v in torch.load(path, map_location=DEV).items()}, strict=False)
def use_A(head_path):
    net.visual.load_state_dict(V0); net.head.load_state_dict(torch.load(head_path, map_location=DEV))
M = {}
for name, path in [('run 2 B', os.path.join(RES, 'b2_leaf_v2', 'bestB.pt')), ('vee (run 5) B', os.path.join(RES, 'vee', 'bestB.pt')), ('vee6 B', os.path.join(RES, 'vee6', 'bestB.pt')), ('vee7 B', os.path.join(RES, 'vee7', 'bestB.pt'))]:
    if os.path.exists(path): use_B(path); M[name] = run(); print('scored', name)
    else: print('MISSING, skipped:', name, path)
use_A(os.path.join(RES, 'vee6', 'headA.pt')); M['vee6 A'] = run()
def narrow(PA, PB):   # candidate rule: A says Yellowing and B says Healthy or Leaf spot -> Yellowing
    P = PB.copy(); m = (PA.argmax(1) == Yi) & np.isin(PB.argmax(1), [Hi, LSi]); P[m] = 0.0; P[m, Yi] = 1.0; return P
M['vee6 B + narrow Yellowing rule'] = narrow(M['vee6 A'], M['vee6 B'])
if 'vee7 B' in M:
    use_A(os.path.join(RES, 'vee7', 'headA.pt')); M['vee7 A'] = run()
    M['vee7 B + narrow Yellowing rule'] = narrow(M['vee7 A'], M['vee7 B'])
rel = [os.path.relpath(p, PH).replace(os.sep, '/') for p in photos]
with open(os.path.join(OUT, 'answers.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['photo'] + [f'{n}' for n in M] + [f'{n} conf' for n in M])
    for k, r in enumerate(rel): w.writerow([r] + [CLASSES[M[n][k].argmax()] for n in M] + [f'{M[n][k].max():.2f}' for n in M])
LAB = os.path.join(TEAM, 'vee', 'phone_check', 'phone_leaf_labels.csv')
out = ['# Leaf models on real phone photos', '', f'{len(photos)} photos in 06_Apps/Kyari_mac_kit/phone_tests (test only).', '']
if os.path.exists(LAB):
    lab = {r['photo']: r['label'] for r in csv.DictReader(open(LAB, encoding='utf-8')) if r['label'] in CLASSES}
    idx = [k for k, r in enumerate(rel) if r in lab]; Y = np.array([CLASSES.index(lab[rel[k]]) for k in idx])
    out += [f'Labels: {LAB} ({len(idx)} photos with a leaf-problem label; others skipped).', '',
            '| Model | top-1 | healthy vs problem | Yellowing found | Healthy kept |', '|---|---|---|---|---|']
    for n, P in M.items():
        pr = P[idx].argmax(1); top1 = (pr == Y).mean(); hv = ((pr == Hi) == (Y == Hi)).mean()
        yr = (pr[Y == Yi] == Yi).mean() if (Y == Yi).any() else float('nan'); hr = (pr[Y == Hi] == Hi).mean() if (Y == Hi).any() else float('nan')
        out.append(f'| {n} | {top1:.1%} | {hv:.1%} | {yr:.0%} ({int((Y == Yi).sum())}) | {hr:.0%} ({int((Y == Hi).sum())}) |')
    from collections import Counter
    out += ['', 'Label counts: ' + ', '.join(f'{c} {n}' for c, n in Counter(lab[rel[k]] for k in idx).most_common())]
else:
    out.append('No labels file yet (vee/phone_check/phone_leaf_labels.csv): answers.csv only.')
open(os.path.join(OUT, 'report.md'), 'w').write('\n'.join(out) + '\n'); print('\n'.join(out)); print('DONE')
'''
nb = {'nbformat': 4, 'nbformat_minor': 0, 'metadata': {'colab': {'provenance': []}, 'accelerator': 'GPU', 'kernelspec': {'name': 'python3', 'display_name': 'Python 3'}},
      'cells': [{'cell_type': 'markdown', 'metadata': {}, 'source': md.splitlines(keepends=True)},
                {'cell_type': 'code', 'metadata': {}, 'execution_count': None, 'outputs': [], 'source': code.splitlines(keepends=True)}]}
compile(code, 'cell', 'exec'); json.dump(nb, open(sys.argv[1], 'w', encoding='utf-8'), indent=1); print('ok', sys.argv[1])
