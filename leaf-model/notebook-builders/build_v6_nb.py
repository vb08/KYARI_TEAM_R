"""Build vee/v6/vee_v6.ipynb from vee/vee.ipynb (run 5). Changes:
 - results go to Kyari_colab_results/vee_v6/
 - cell 1: also unzips vee/v6/v6_extra_flower.zip (train only)
 - cell 5: run 2 B column optional (skipped if its bestB.pt is missing, so report.md is always written);
   Yellowing logit bias tuned on VAL only and reported on test/outside (+ clearly-yellow outside photos);
   per-plant Yellowing rows; bias saved to yellowing_bias.json.
Each patch is asserted to match exactly once. Usage: python build_v6_nb.py <vee.ipynb> <out.ipynb>"""
import json, sys

src, dst = sys.argv[1], sys.argv[2]
nb = json.load(open(src, encoding='utf-8'))
code = [c for c in nb['cells'] if c['cell_type'] == 'code']
def text(c): return ''.join(c['source'])
def put(c, s): c['source'] = s.splitlines(keepends=True)
def patch(c, old, new):
    s = text(c); assert s.count(old) == 1, ('patch not found once', old[:60]); put(c, s.replace(old, new))

# markdown header
md = nb['cells'][0]
put(md, text(md).replace('# Kyari leaf model â€” **vee** (run 5, vandana)', '# Kyari leaf model â€” **vee6** (run 6, vandana)', 1).replace(
    '**Fixes in this notebook** (# = problem number in the doc)\n',
    '**vee6 (5 Dec)** = run 5 + Yellowing push: (a) 734 train-only photos `vee/v6/v6_extra.zip` (Kaggle \"Flower Leaf Diseases Dataset\", shuvokumarbasak4004, MIT, augmented copies removed, classes checked by eye; '
    '+ 14 rose and 52 pothos photos (11 yellow, 41 healthy marbled) from a web image search, licence unknown), sampled 3x; look-alikes of val/test/outside dropped in cell 1; '
    '(b) Yellowing decision bias tuned on val only; (c) report.md written even if run 2 B weights are missing. Log: `vee/VEE_CHANGES.md`.\n\n'
    '**Fixes in this notebook** (# = problem number in the doc)\n', 1).replace('Kyari_colab_results/vee/', 'Kyari_colab_results/vee6/'))

c1, c2, c3, c4, c5 = code
patch(c1, "'Kyari_colab_results', 'vee')", "'Kyari_colab_results', 'vee6')")
patch(c1, "print('vee extra money plant photos added')",
      "print('vee extra money plant photos added')\n"
      "# vee6: 734 train-only photos (vee/v6/v6_extra.zip, list in v6_extra_labels.csv): Kaggle flower-leaf set (MIT, copies removed,\n"
      "# checked by eye) + 14 web rose + 52 web pothos photos. Yellowing +197 (crape jasmine, bauhinia, banana bush, hibiscus, rose, pothos).\n"
      "subprocess.run(['unzip', '-q', '-n', os.path.join(VEE, 'v6', 'v6_extra.zip'), '-d', '/content/data'], check=True)\n"
      "# leak check: drop any added photo that looks like a val / test / outside photo (256-bit dHash <= 10, team rule)\n"
      "from PIL import Image as _I\n"
      "def _dh(p, s=16):\n"
      "    g = _I.open(p).convert('L').resize((s + 1, s)); q = g.load()\n"
      "    return sum(1 << (y * s + x) for y in range(s) for x in range(s) if q[x, y] > q[x + 1, y])\n"
      "_held = [_dh(os.path.join(r, f)) for sp in ['val', 'test', 'test_unseen_source'] for r, _, fs in os.walk(os.path.join('/content/data', sp)) for f in fs]\n"
      "_drop = 0\n"
      "for r, _, fs in os.walk('/content/data/train'):\n"
      "    for f in fs:\n"
      "        if '__kaggleflower__' in f or '__web' in f:\n"
      "            h = _dh(os.path.join(r, f))\n"
      "            if any(bin(h ^ t).count('1') <= 10 for t in _held): os.remove(os.path.join(r, f)); _drop += 1\n"
      "print('vee6 extra photos added; dropped as look-alikes of val/test/outside:', _drop)")
patch(c2, "Kyari_colab_results/vee')", "Kyari_colab_results/vee6')")
# vee6: new photos drawn 3x as often by the B sampler (few photos, but the plants/problems the model lacks)
patch(c4, "weights = [1.0 / cnt[y].item() ** BALANCE_POWER for _, y in SPLITS['train']]",
      "EXTRA_BOOST = 3.0  # vee6: sampler weight x3 for the added photos (kaggleflower, webrose, webpothos)\n"
      "weights = [1.0 / cnt[y].item() ** BALANCE_POWER * (EXTRA_BOOST if ('__kaggleflower__' in f or '__web' in f) else 1.0) for f, y in SPLITS['train']]")

s5 = text(c5)
old_v2 = s5[s5.index('# Run 2 B on the same photos'):s5.index('# Yellowing on hand-checked')]
patch(c5, old_v2,
      "# Run 2 B on the same photos (fair comparison); skipped if its weights are missing so report.md is still written\n"
      "V2 = os.path.join(os.path.dirname(OUT), 'b2_leaf_v2', 'bestB.pt'); HAVE2 = os.path.exists(V2)\n"
      "PBv, YBv = predict('val')  # vee B on val, for the Yellowing bias\n"
      "PBt, YBt = predict('test')\n"
      "if HAVE2:\n"
      "    net.load_state_dict({k: v.float() for k, v in torch.load(V2, map_location=DEV).items()}, strict=False)\n"
      "    res2 = {s: report('run 2 B', *predict(s)) for s in ['test', 'test_unseen_source']}\n"
      "    P2, _ = predict('test_unseen_source')\n"
      "else:\n"
      "    print('run 2 B weights not found:', V2, '-> run 2 B column left empty')\n"
      "    nan = float('nan'); res2 = {s: {'top1': nan, 'top2': nan, 'healthy_vs_problem': nan, 'recall': {}} for s in ['test', 'test_unseen_source']}\n"
      "    P2 = np.full_like(PB, nan)\n")
patch(c5, "clean = lambda P: float((P[sel].argmax(1) == Yi).mean()) if sel else float('nan')",
      "clean = lambda P: float((P[sel].argmax(1) == Yi).mean()) if sel and not np.isnan(P).any() else float('nan')\n"
      "# v6 (b): Yellowing bias. Add b to Yellowing's log-probability; pick b on VAL only (largest mean class recall,\n"
      "# val top-1 may drop at most 0.5 point), then apply the same b to test and outside. Nothing is tuned on outside photos.\n"
      "import json\n"
      "def shift(P, b): L = np.log(np.clip(P, 1e-9, 1)); L[:, Yi] += b; return L\n"
      "def macro(P, Y): pr = P.argmax(1); return float(np.mean([(pr[Y == i] == i).mean() for i in range(14) if (Y == i).any()]))\n"
      "base_top1 = float((PBv.argmax(1) == YBv).mean()); best_b, best_m = 0.0, macro(PBv, YBv)\n"
      "for b in np.arange(0.25, 4.01, 0.25):\n"
      "    L = shift(PBv, b)\n"
      "    if float((L.argmax(1) == YBv).mean()) >= base_top1 - 0.005 and macro(L, YBv) > best_m + 1e-9: best_b, best_m = float(b), macro(L, YBv)\n"
      "json.dump({'yellowing_logprob_bias': best_b, 'val_mean_recall': best_m, 'val_top1_before': base_top1}, open(os.path.join(OUT, 'yellowing_bias.json'), 'w'))\n"
      "print('Yellowing bias chosen on val:', best_b)\n"
      "PBb = np.exp(shift(PB, best_b)); PBtb = np.exp(shift(PBt, best_b))\n"
      "resBb = {'test': report('vee B + bias', PBtb, YBt), 'test_unseen_source': report('vee B + bias', PBb, YB)}")
patch(c5, "'| Set | Run 2 B | A: BioCLIP 2 fixed + head | vee B |', '|---|---|---|---|'",
      "'| Set | Run 2 B | A: BioCLIP 2 fixed + head | vee B | vee B + Yellowing bias |', '|---|---|---|---|---|'")
patch(c5, "out.append(f\"| {s} {n} | {res2[s][m]:.1%} | {resA[s][m]:.1%} | {resB[s][m]:.1%} |\")",
      "out.append(f\"| {s} {n} | {res2[s][m]:.1%} | {resA[s][m]:.1%} | {resB[s][m]:.1%} | {resBb[s][m]:.1%} |\")")
patch(c5, "out.append(f\"| Yellowing, outside photos that are clearly yellow ({len(sel)}) | {clean(P2):.0%} | - | {clean(PB):.0%} |\")",
      "out.append(f\"| Yellowing, outside photos that are clearly yellow ({len(sel)}) | {clean(P2):.0%} | - | {clean(PB):.0%} | {clean(PBb):.0%} |\")\n"
      "for _pl in ['Golden_Pothos', 'Rose']:\n"
      "    _s = [k for k in sel if os.path.basename(files[k]).startswith(_pl + '__')]\n"
      "    _c = lambda P: float((P[_s].argmax(1) == Yi).mean()) if _s and not np.isnan(P).any() else float('nan')\n"
      "    out.append(f\"| Yellowing, clearly yellow outside, {_pl} ({len(_s)}) | {_c(P2):.0%} | - | {_c(PB):.0%} | {_c(PBb):.0%} |\")\n"
      "out.append(f\"| Yellowing bias (log-prob, chosen on val) | - | - | 0 | {best_b} |\")")
patch(c5, "out += ['', '## Outside datasets: recall per class', '', '| Class | Run 2 B | A | vee B |', '|---|---|---|---|']",
      "out += ['', '## Outside datasets: recall per class', '', '| Class | Run 2 B | A | vee B | vee B + bias |', '|---|---|---|---|---|']")
patch(c5, "out.append(f\"| {c} | {res2['test_unseen_source']['recall'][c]:.0%} | {resA['test_unseen_source']['recall'][c]:.0%} | {resB['test_unseen_source']['recall'][c]:.0%} |\")",
      "out.append(f\"| {c} | {res2['test_unseen_source']['recall'].get(c, float('nan')):.0%} | {resA['test_unseen_source']['recall'][c]:.0%} | {resB['test_unseen_source']['recall'][c]:.0%} | {resBb['test_unseen_source']['recall'][c]:.0%} |\")")
# rose hand-label rows use P2 too: make them nan-safe
patch(c5, "_acc = lambda P: float(np.isin(P[_sel].argmax(1), _ok).mean()) if _sel else float('nan')",
      "_acc = lambda P: float(np.isin(P[_sel].argmax(1), _ok).mean()) if _sel and not np.isnan(P).any() else float('nan')")
for c in code:
    c['outputs'] = []; c['execution_count'] = None
json.dump(nb, open(dst, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('written', dst)
