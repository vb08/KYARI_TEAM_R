# Build vee7_prep.ipynb: in Colab, download Mendeley mf6dmrkhh6 v1 (Rose Leaf Nutrient Deficiency, CC BY 4.0),
# keep only the original photos (Train + Test, not Augmented), drop near-copies, save 512 px JPEGs + numbered contact sheets
# to Team R/vee/v7/rose_mf6/ for a by-eye check. Usage: python make_prep_nb.py <out.ipynb>
import json, sys
md = """# vee7 prep: rose photos for Yellowing (vandana)
Downloads the **Rose Leaf Nutrient Deficiency Dataset** (Mendeley `mf6dmrkhh6` v1, CC BY 4.0, Raihan et al. 2025) **inside Colab** (1.84 GB, nothing on the PC),
keeps only the original photos (Train + Test folders; the Augmented folder is skipped), removes near-copies, and saves 512 px copies plus numbered contact sheets to
`Team R/vee/v7/rose_mf6/`. No GPU needed. **Runtime → Run all**, allow Drive. Takes about 5 minutes. Nothing is trained here."""
code = r'''# vee7 prep (no GPU needed)
import os, subprocess, zipfile, csv, io, collections
from google.colab import drive
drive.mount('/content/drive')
TEAM = '/content/drive/MyDrive/Team R'
OUT = os.path.join(TEAM, 'vee', 'v7', 'rose_mf6'); os.makedirs(os.path.join(OUT, 'sheets'), exist_ok=True)
URL = 'https://data.mendeley.com/public-api/zip/mf6dmrkhh6/download/1'
Z = '/content/mf6dmrkhh6-1.zip'
if not os.path.exists(Z) or os.path.getsize(Z) < 1_000_000_000:
    subprocess.run(['curl', '-L', '--retry', '5', '-o', Z, URL], check=True)
print('zip bytes', os.path.getsize(Z))
z = zipfile.ZipFile(Z)
names = z.namelist()
inner = [n for n in names if n.lower().endswith('.zip')]
print('top folders', collections.Counter(n.split('/')[0] for n in names).most_common(10), 'inner zips', inner[:5])
if inner and not any(n.lower().endswith(('.jpg', '.jpeg', '.png')) for n in names):
    z = zipfile.ZipFile(io.BytesIO(z.read(inner[0]))); names = z.namelist()
imgs = [n for n in names if n.lower().endswith(('.jpg', '.jpeg', '.png'))]
print('all images', len(imgs))
print('folders', collections.Counter('/'.join(n.split('/')[:-1]) for n in imgs))
from PIL import Image, ImageDraw, ImageOps
def dh(im, s=16):
    g = im.convert('L').resize((s + 1, s)); p = g.load()
    return sum(1 << (y * s + x) for y in range(s) for x in range(s) if p[x, y] > p[x + 1, y])
keep = [n for n in imgs if 'augment' not in n.lower()]
def cls(n):  # class = the folder that holds the photo
    return n.split('/')[-2]
rows, hashes, dup = [], [], 0
for n in sorted(keep):
    im = ImageOps.exif_transpose(Image.open(io.BytesIO(z.read(n)))).convert('RGB')
    h = dh(im)
    if any(bin(h ^ t).count('1') <= 10 for t in hashes): dup += 1; continue
    hashes.append(h)
    r = min(1.0, 512 / max(im.size)); im = im.resize((round(im.width * r), round(im.height * r)), Image.BICUBIC) if r < 1 else im
    k = len(rows); f = f'{k:04d}.jpg'
    os.makedirs('/content/rose512', exist_ok=True); im.save(os.path.join('/content/rose512', f), quality=90)
    rows.append([k, f, cls(n), n])
print('kept originals', len(rows), 'near-copies dropped', dup)
print('per class', collections.Counter(r[2] for r in rows))
with open(os.path.join(OUT, 'index.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['n', 'file', 'dataset_class', 'original']); w.writerows(rows)
# contact sheets per class, 5 x 4 tiles, numbered
T, C, R = 260, 5, 4
by = collections.defaultdict(list)
for r in rows: by[r[2]].append(r)
for c, rs in by.items():
    for s in range(0, len(rs), C * R):
        sh = Image.new('RGB', (C * T, R * T), 'white'); d = ImageDraw.Draw(sh)
        for j, r in enumerate(rs[s:s + C * R]):
            im = Image.open(os.path.join('/content/rose512', r[1])); im.thumbnail((T - 6, T - 6))
            x, y = (j % C) * T, (j // C) * T; sh.paste(im, (x + 3, y + 3))
            d.rectangle([x + 3, y + 3, x + 60, y + 24], fill='black'); d.text((x + 7, y + 7), str(r[0]), fill='white')
        sh.save(os.path.join(OUT, 'sheets', f"{c.replace(' ', '_')}_{s // (C * R):02d}.jpg"), quality=85)
with zipfile.ZipFile(os.path.join(OUT, 'rose_mf6_512.zip'), 'w', zipfile.ZIP_STORED) as zo:
    for r in rows: zo.write(os.path.join('/content/rose512', r[1]), r[1])
print('saved to', OUT, os.listdir(OUT), len(os.listdir(os.path.join(OUT, 'sheets'))), 'sheets')
print('DONE - tell Claude "rose prep done"')
'''
nb = {'nbformat': 4, 'nbformat_minor': 0, 'metadata': {'colab': {'provenance': []}, 'kernelspec': {'name': 'python3', 'display_name': 'Python 3'}},
      'cells': [{'cell_type': 'markdown', 'metadata': {}, 'source': md.splitlines(keepends=True)},
                {'cell_type': 'code', 'metadata': {}, 'execution_count': None, 'outputs': [], 'source': code.splitlines(keepends=True)}]}
json.dump(nb, open(sys.argv[1], 'w', encoding='utf-8'), indent=1)
compile(code, 'cell', 'exec'); print('ok', sys.argv[1])
