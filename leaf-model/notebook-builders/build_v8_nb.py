"""
Purpose: build vee8.ipynb = vee7 notebook (vee/vee_7_final.ipynb) with: results folder vee8; only open-licence extras
         (vee/v6/v6_extra.zip now MIT-only after the 8 Dec licence clean-up; money plant CC BY 4.0; rose mf6dmrkhh6 CC BY 4.0 via vee/v7/v7_extra.zip);
         and the narrow Yellowing rule fixed BEFORE training ("if A says Yellowing and B says Healthy or Leaf spot -> Yellowing, else B").
Inputs:  <vee_7_final.ipynb>   Output: <vee8.ipynb>.   Checked: each patch matches exactly once; all code cells compile.
"""
import json, sys
src, dst = sys.argv[1:3]
nb = json.load(open(src, encoding='utf-8'))
def text(c): return ''.join(c['source'])
def put(c, s): c['source'] = s.splitlines(keepends=True)
def patch(i, old, new):
    s = text(nb['cells'][i]); assert s.count(old) == 1, (i, old[:60], s.count(old)); put(nb['cells'][i], s.replace(old, new))
put(nb['cells'][0], "# Kyari leaf model - **vee8** (run 8, vandana, 8 Dec)\n"
    "**vee8** = vee7 rerun with **open-licence photos only**: the 66 web photos with unknown licence are removed from `vee/v6/v6_extra.zip` (668 MIT photos left), "
    "+ 255 Mendeley money plant photos (kd8hs7ch6t v4, CC BY 4.0) + Mendeley rose nutrient-deficiency photos (mf6dmrkhh6 v1, CC BY 4.0, `vee/v7/v7_extra.zip`, checked by eye). "
    "The narrow Yellowing rule is **fixed before training** (if A says Yellowing and B says Healthy or Leaf spot -> Yellowing), so its outside score is a fair test.\n"
    "**Needs a coordinator OK before running** (hub msg 2026-12-07_1000). Runtime -> T4 GPU -> Run all. Results: `Kyari_colab_results/vee8/`. Log: `vee/VEE_CHANGES.md`.\n\n"
    + text(nb['cells'][0]))
patch(1, "'Kyari_colab_results', 'vee7')", "'Kyari_colab_results', 'vee8')")
patch(2, "Kyari_colab_results/vee7')", "Kyari_colab_results/vee8')")
patch(5, "          'B + A Yellowing override': {s: override(PA[s], PB[s]) for s in S}}",
      "          'B + A Yellowing override': {s: override(PA[s], PB[s]) for s in S},\n"
      "          'B + narrow Yellowing rule': {s: narrow(PA[s], PB[s]) for s in S}}")
patch(5, "def override(PA_, PB_):", "def narrow(PA_, PB_):   # vee8: fixed 8 Dec before training: A says Yellowing AND B says Healthy or Leaf spot -> Yellowing, else B\n"
      "    P = PB_.copy(); m = (PA_.argmax(1) == Yi) & np.isin(PB_.argmax(1), [CLASSES.index('Healthy'), CLASSES.index('Leaf spot')]); P[m] = 0.0; P[m, Yi] = 1.0; return P\n"
      "def override(PA_, PB_):")
for c in nb['cells']:
    if c['cell_type'] == 'code':
        c['outputs'] = []; c['execution_count'] = None
        compile('\n'.join(l for l in text(c).splitlines() if not l.lstrip().startswith('!')), 'cell', 'exec')
json.dump(nb, open(dst, 'w', encoding='utf-8'), ensure_ascii=False, indent=1); print('written', dst)
