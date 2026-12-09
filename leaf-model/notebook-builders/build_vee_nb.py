"""
Purpose: build notebook vee.ipynb (vandana's run 5) from the team's latest leaf notebook Kyari_colab_b2_leaf_v4.ipynb,
         applying the dataset/training fixes listed in VEE_CHANGES.md one by one. The team notebook is not changed.
Inputs:  <v4 notebook>   Outputs: <out vee.ipynb>  (results of a Colab run go to Kyari_colab_results/vee/)
Run:     python3 -I build_vee_nb.py "<Team R>/03_Training/notebooks/Kyari_colab_b2_leaf_v4.ipynb" vee.ipynb
Checked: every patch must match exactly once (asserted), outputs are cleared, the code compiles (asserted),
         smoke test with KYARI_SMOKE=1 on the Mac (log in VEE_CHANGES.md).
"""
import json, sys

SRC, DST = sys.argv[1], sys.argv[2]
nb = json.load(open(SRC))

def patch(cell, old, new):
    s = ''.join(nb['cells'][cell]['source'])
    assert s.count(old) == 1, (cell, old[:60], s.count(old))
    nb['cells'][cell]['source'] = s.replace(old, new).splitlines(keepends=True)

# 0. title + change list
nb['cells'][0]['source'] = """# Kyari leaf model — **vee** (run 5, vandana)
Copy of the team notebook `03_Training/notebooks/Kyari_colab_b2_leaf_v4.ipynb` (run 4: Yellowing cleaned + Neem/Moringa) with fixes from
`03_Training/Things need to be improved in the model.docx` applied one by one. Change log: `Team R/vee/VEE_CHANGES.md`.

**Fixes in this notebook** (# = problem number in the doc)
- **#3 Class balance** — train photos capped at 1,000 per plant × class (pests "Any_host" and "None" exempt); sampler and A-head weights 1/count^0.75 (run 4: 1/√count).
- **#4 Overlapping / mixed labels** — 8 groups in `vee/vee_label_rules.csv` (checked by eye, approved by vandana 5 Dec): 7 excluded, Jackfruit "Blight" relabelled to Scorch and dry leaf; 1,406 photos. Applied by `vee/apply_vee_rules.py`.
- **#5 Rose black spot vs insect damage** — Web blight groups (holes) excluded with #4; outside rose black spot photos are hand-checked with `vee/rose_review/review_rose_blackspot.html`; when `vee/rose_blackspot_labels.csv` exists, the report scores them separately.
- **#1 + #2 App-plant disease photos and houseplant yellowing** — 255 Golden Pothos photos (Yellowing 192, Insect chewing 26, Scorch 24, Rot 13) from Mendeley kd8hs7ch6t v4 folder 'Un-Healthy' (CC BY 4.0, Dr. D. Y. Patil Institute of Technology), labelled by eye, unclear photos left out; train only (`vee/vee_extra_moneyplant.zip`).

Runtime -> Change runtime type -> **T4 GPU**. Run all. Allow Google Drive. Results: Drive `Kyari_colab_results/vee/` (next to the zip).
Saves every 300 steps; if Colab disconnects, Run all again and it continues. Run 2 B is re-scored on the same photos for a fair comparison.
""".splitlines(keepends=True)

# 1. output folder
patch(1, "'Kyari_colab_results', 'b2_leaf_run4')", "'Kyari_colab_results', 'vee')")
patch(2, "Kyari_colab_results/b2_leaf_run4')", "Kyari_colab_results/vee')")

# 1b. fix 2: label rules (exclude / relabel by plant + original label, matched via manifest.csv in the zip)
patch(1, "print('photos ready; removed', gone, 'excluded photos')",
      "print('photos ready; removed', gone, 'excluded photos')\n"
      "VEE = os.path.join(TR, 'vee')   # vee/vee_label_rules.csv\n"
      "exec(open(os.path.join(VEE, 'apply_vee_rules.py')).read())\n"
      "# fix #1 + #2: 255 money plant (Golden Pothos) photos from Mendeley kd8hs7ch6t v4 'Un-Healthy' (CC BY 4.0), labelled by eye, train only\n"
      "subprocess.run(['unzip', '-q', '-n', os.path.join(VEE, 'vee_extra_moneyplant.zip'), '-d', '/content/data'], check=True); print('vee extra money plant photos added')")

# 2. fix 1a: settings + cap per plant x class in train
patch(2, "random.seed(0); torch.manual_seed(0)",
      "random.seed(0); torch.manual_seed(0)\n"
      "# vee fix 1 (5 Dec): class balance\n"
      "CAP_PER_GROUP = 1000            # max train photos per plant x class (a few crops dominated: Lemon leaf spot 3,940, Chilli leaf spot 2,868)\n"
      "CAP_EXEMPT = {'Any_host', 'None'}   # pests on any plant / not-a-leaf are one group by design\n"
      "BALANCE_POWER = 0.75            # class weight = 1/count^power (run 4: 0.5). 1.0 = fully equal classes")
patch(2, "SPLITS = {s: listing(s) for s in ['train', 'val', 'test', 'test_unseen_source']}\n",
      "SPLITS = {s: listing(s) for s in ['train', 'val', 'test', 'test_unseen_source']}\n"
      "def plant_of(f): return os.path.basename(f).split('__')[0]   # file names are <Plant>__<source>__<n>.jpg\n"
      "def cap_train(items):\n"
      "    groups = {}\n"
      "    for f, y in items: groups.setdefault((plant_of(f), y), []).append((f, y))\n"
      "    keep = []\n"
      "    for (p, y), g in sorted(groups.items()):\n"
      "        keep += g if p in CAP_EXEMPT or len(g) <= CAP_PER_GROUP else random.Random(f'{p}|{y}').sample(g, CAP_PER_GROUP)\n"
      "    return sorted(keep)\n"
      "n0 = len(SPLITS['train']); SPLITS['train'] = cap_train(SPLITS['train'])\n"
      "print('vee fix 1: train capped', n0, '->', len(SPLITS['train']), dict(Counter(CLASSES[y] for _, y in SPLITS['train'])))\n")

# 3. fix 1b: weights 1/count^BALANCE_POWER (A head and B sampler)
patch(3, "wts = (1 / cnt.clamp(min=1).sqrt()).to(DEV)", "wts = (1 / cnt.clamp(min=1) ** BALANCE_POWER).to(DEV)")
patch(4, "weights = [1.0 / math.sqrt(cnt[y].item()) for _, y in SPLITS['train']]", "weights = [1.0 / cnt[y].item() ** BALANCE_POWER for _, y in SPLITS['train']]")

# 5b. problem #5: score outside rose black spot by hand labels (vee/rose_blackspot_labels.csv from review_rose_blackspot.html), if present
patch(5, "out += ['', '## Outside datasets: recall per class'",
      "_rl = os.path.join(globals().get('VEE', ''), 'rose_blackspot_labels.csv')\n"
      "if os.path.exists(_rl):\n"
      "    _lab = dict(l.strip().split(',', 1) for l in list(open(_rl))[1:] if ',' in l)\n"
      "    _LS, _IC = CLASSES.index('Leaf spot'), CLASSES.index('Insect chewing damage')\n"
      "    for _name, _ok in [('spots only', [_LS]), ('spots + holes', [_LS, _IC])]:\n"
      "        _sel = [k for k, f in enumerate(files) if _lab.get(os.path.basename(f)) == _name.replace(' ', '').replace('only', '')]\n"
      "        _acc = lambda P: float(np.isin(P[_sel].argmax(1), _ok).mean()) if _sel else float('nan')\n"
      "        out.append(f\"| Rose black spot, outside, hand-checked '{_name}' ({len(_sel)}; correct = {' or '.join(CLASSES[c] for c in _ok)}) | {_acc(P2):.0%} | - | {_acc(PB):.0%} |\")\n"
      "out += ['', '## Outside datasets: recall per class'")

# 5. report names
patch(5, "'# Leaf problem model on BioCLIP 2 (run 4)'", "'# Leaf problem model on BioCLIP 2 (vee run 5)'")
patch(5, "'| Set | Run 2 B | A: BioCLIP 2 fixed + head | Run 4 B |'", "'| Set | Run 2 B | A: BioCLIP 2 fixed + head | vee B |'")
patch(5, "'| Class | Run 2 B | A | Run 4 B |'", "'| Class | Run 2 B | A | vee B |'")

for c in nb['cells']:
    if c['cell_type'] == 'code':
        c['outputs'] = []; c['execution_count'] = None
        src = ''.join(c['source']).replace('!pip', '#!pip').replace('!nvidia', '#!nvidia')
        compile(src, 'cell', 'exec')
json.dump(nb, open(DST, 'w'), indent=1)
print('wrote', DST, len(nb['cells']), 'cells')
