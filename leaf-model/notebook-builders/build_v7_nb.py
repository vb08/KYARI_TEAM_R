"""Build two notebooks from vee/vee6.ipynb (each patch must match exactly once):
 eval6 = vee6 unchanged except cell 5 -> new scoring (A, B, A+B average, WiSE 0.5, + val-chosen Yellowing bias). Training is skipped
         automatically because vee6's saves say round 5 is done; results overwrite report files in Kyari_colab_results/vee6/.
 vee7  = vee6 + rose photos (vee/v7/v7_extra.zip, Mendeley mf6dmrkhh6, CC BY 4.0, checked by eye) + the same new cell 5; results in vee7/.
Usage: python build_v7_nb.py <vee6.ipynb> <cell5_v7.py> <out eval6.ipynb> <out vee7.ipynb>"""
import json, sys, copy
src, c5, out6, out7 = sys.argv[1:5]
base = json.load(open(src, encoding='utf-8')); new5 = open(c5, encoding='utf-8').read()
def text(c): return ''.join(c['source'])
def put(c, s): c['source'] = s.splitlines(keepends=True)
def patch(c, old, new):
    s = text(c); assert s.count(old) == 1, ('patch not found once', old[:70]); put(c, s.replace(old, new))
def code(nb): return [c for c in nb['cells'] if c['cell_type'] == 'code']
def finish(nb, dst):
    for c in code(nb): c['outputs'] = []; c['execution_count'] = None
    for c in code(nb): compile('\n'.join(l for l in text(c).splitlines() if not l.lstrip().startswith('!')), 'cell', 'exec')
    json.dump(nb, open(dst, 'w', encoding='utf-8'), ensure_ascii=False, indent=1); print('written', dst)

# --- eval6: rescore vee6 with the new cell 5
nb = copy.deepcopy(base); md = nb['cells'][0]
put(md, '# vee6 rescoring (vandana, 6 Dec)\nSame as vee6, but cell 5 now also scores **A+B average** and **WiSE 0.5** (fine-tuned weights averaged with the original BioCLIP 2), '
        'each with a Yellowing bias chosen on val. Training is already done, so cell 4 skips it. **Runtime -> T4 GPU -> Run all.** About 25 minutes. '
        'Writes report.md, predictions_outside_all.csv, scores.json to Kyari_colab_results/vee6/.\n\n' + text(md))
put(code(nb)[4], new5); finish(nb, out6)

# --- vee7
nb = copy.deepcopy(base); md = nb['cells'][0]; c1, c2, c3, c4, _ = code(nb)
put(md, '# Kyari leaf model - **vee7** (run 7, vandana)\n**vee7 (6 Dec)** = vee6 + rose photos with yellowing between green veins (Mendeley `mf6dmrkhh6` v1, CC BY 4.0, '
        'iron / magnesium deficiency -> Yellowing, healthy -> Healthy, downloaded in cell 1 inside Colab, originals only, list saved to `vee/v7/rose_mf6/v7_used_labels.csv`, sampled 3x) '
        '+ new scoring: A+B average, WiSE 0.5 and the rule "if A says Yellowing -> Yellowing, else B" (fixed 6 Dec before training) '
        '(fixed mixes, nothing tuned on outside photos), Yellowing bias chosen on val. **Runtime -> T4 GPU -> Run all.** Results in Kyari_colab_results/vee7/. Log: `vee/VEE_CHANGES.md`.\n\n' + text(md))
patch(c1, "'Kyari_colab_results', 'vee6')", "'Kyari_colab_results', 'vee7')")
patch(c1, "print('vee6 extra photos added; dropped as look-alikes of val/test/outside:', _drop)",
      "print('vee6 extra photos added; dropped as look-alikes of val/test/outside:', _drop)\n"
      "# vee7: rose photos (Mendeley mf6dmrkhh6 v1, CC BY 4.0), checked by eye, list in vee/v7/v7_extra_labels.csv\n"
      "# If vee/v7/v7_extra.zip (checked by eye) exists it is used; otherwise the dataset is downloaded here (1.84 GB, in Colab only) and the\n"
      "# authors' folders are used: iron / magnesium deficiency -> Yellowing, healthy -> Healthy; heat stress, phosphorus and the Augmented copies are skipped.\n"
      "import zipfile as _zf, io as _io, csv as _csv\n"
      "from collections import Counter\n"
      "_v7 = os.path.join(VEE, 'v7', 'v7_extra.zip')\n"
      "if os.path.exists(_v7):\n"
      "    subprocess.run(['unzip', '-q', '-n', _v7, '-d', '/content/data'], check=True)\n"
      "else:\n"
      "    _Z = '/content/mf6dmrkhh6-1.zip'\n"
      "    try:\n"
      "        if not os.path.exists(_Z) or os.path.getsize(_Z) < 1_000_000_000:\n"
      "            subprocess.run(['curl', '-sS', '-L', '--retry', '5', '-o', _Z, 'https://data.mendeley.com/public-api/zip/mf6dmrkhh6/download/1'], check=True)\n"
      "        _z = _zf.ZipFile(_Z); _n = _z.namelist()\n"
      "        if not any(x.lower().endswith(('.jpg', '.jpeg', '.png')) for x in _n):\n"
      "            _z = _zf.ZipFile(_io.BytesIO(_z.read([x for x in _n if x.lower().endswith('.zip')][0]))); _n = _z.namelist()\n"
      "        def _cls7(x):\n"
      "            p = x.lower().split('/')\n"
      "            if any('augment' in q for q in p): return None\n"
      "            d = p[-2]\n"
      "            return 'Yellowing' if ('iron' in d or 'magnes' in d) else 'Healthy' if 'healthy' in d else None\n"
      "        _rows7, _h7, _k7 = [], [], 0\n"
      "        os.makedirs(os.path.join(VEE, 'v7', 'rose_mf6'), exist_ok=True)\n"
      "        for x in sorted(_n):\n"
      "            if not x.lower().endswith(('.jpg', '.jpeg', '.png')): continue\n"
      "            c = _cls7(x)\n"
      "            if c is None: continue\n"
      "            im = _I.open(_io.BytesIO(_z.read(x))); im = __import__('PIL.ImageOps', fromlist=['x']).exif_transpose(im).convert('RGB')\n"
      "            g = im.convert('L').resize((17, 16)); q = g.load(); h = sum(1 << (y * 16 + xx) for y in range(16) for xx in range(16) if q[xx, y] > q[xx + 1, y])\n"
      "            if any(bin(h ^ t).count('1') <= 10 for t in _h7): continue   # near-copy inside the set\n"
      "            _h7.append(h); _k7 += 1\n"
      "            r = min(1.0, 512 / max(im.size)); im = im.resize((round(im.width * r), round(im.height * r))) if r < 1 else im\n"
      "            os.makedirs(os.path.join('/content/data/train', c), exist_ok=True)\n"
      "            fn = f'Rose__mf6dmrkhh6__{_k7:05d}.jpg'; im.save(os.path.join('/content/data/train', c, fn), quality=90); _rows7.append([fn, c, x])\n"
      "        with open(os.path.join(VEE, 'v7', 'rose_mf6', 'v7_used_labels.csv'), 'w', newline='') as fh:\n"
      "            w = _csv.writer(fh); w.writerow(['file', 'class', 'original (Mendeley mf6dmrkhh6 v1, CC BY 4.0)']); w.writerows(_rows7)\n"
      "        print('vee7 rose photos from Mendeley:', dict(Counter(r[1] for r in _rows7)))\n"
      "        print('folders seen:', sorted({'/'.join(x.split('/')[:-1]) for x in _n if x.lower().endswith(('.jpg', '.jpeg', '.png'))})[:20])\n"
      "    except Exception as e:\n"
      "        print('WARNING: rose download failed, vee7 continues WITHOUT the rose photos:', e)\n"
      "_drop7 = 0\n"
      "for r, _, fs in os.walk('/content/data/train'):\n"
      "    for f in fs:\n"
      "        if '__mf6dmrkhh6__' in f:\n"
      "            h = _dh(os.path.join(r, f))\n"
      "            if any(bin(h ^ t).count('1') <= 10 for t in _held): os.remove(os.path.join(r, f)); _drop7 += 1\n"
      "print('vee7 rose photos added; dropped as look-alikes of val/test/outside:', _drop7)")
patch(c2, "Kyari_colab_results/vee6')", "Kyari_colab_results/vee7')")
patch(c4, "(EXTRA_BOOST if ('__kaggleflower__' in f or '__web' in f) else 1.0)",
      "(EXTRA_BOOST if ('__kaggleflower__' in f or '__web' in f or '__mf6dmrkhh6__' in f) else 1.0)")
put(code(nb)[4], new5); finish(nb, out7)
