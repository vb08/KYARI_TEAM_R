"""Kaggle 'Flower Leaf Diseases Dataset New and Update' (shuvokumarbasak4004, MIT licence):
keep one image per real leaf. The set pads each class to 1,400 with rotated / flipped / brightness / noise copies.
Near-duplicate rule as the team's (256-bit dHash, Hamming <= 10), taken as the minimum over 8 rotation/flip variants
of a centre crop (rotation copies have black corners). Writes uniques/<plant>/<cls>/<n>.jpg + uniques.csv (source file per kept image)
and a contact sheet per class. Nothing is written to Team R."""
import zipfile, sys, io, os, csv, collections
from PIL import Image, ImageDraw

def dh(im, s=16):
    g = im.convert('L').resize((s + 1, s), Image.BILINEAR); p = g.load()
    return sum(1 << (y * s + x) for y in range(s) for x in range(s) if p[x, y] > p[x + 1, y])

def variants(im):
    w, h = im.size; c = im.crop((w // 5, h // 5, w - w // 5, h - h // 5))
    out = []
    for r in (0, 90, 180, 270):
        x = c.rotate(r, expand=True); out += [dh(x), dh(x.transpose(Image.FLIP_LEFT_RIGHT))]
    return out

zp, out = sys.argv[1], sys.argv[2]
z = zipfile.ZipFile(zp); groups = collections.defaultdict(list)
for n in sorted(z.namelist()):
    if n.lower().endswith(('.jpg', '.jpeg', '.png')):
        p = n.split('/'); groups[(p[-3], p[-2])].append(n)   # (plant, class); train/val/test pooled
rows = []
for (plant, cls), names in sorted(groups.items()):
    reps = []; kept = []
    for n in names:
        im = Image.open(io.BytesIO(z.read(n))).convert('RGB'); v = variants(im)
        if any(min(bin(a ^ b).count('1') for a in v for b in r) <= 10 for r in reps): continue
        reps.append(v); kept.append((n, im))
    d = os.path.join(out, 'uniques', plant, cls); os.makedirs(d, exist_ok=True)
    T, cols = 110, 10; sheet = Image.new('RGB', (cols * T, ((len(kept) + cols - 1) // cols) * (T + 12)), 'white'); dr = ImageDraw.Draw(sheet)
    for k, (n, im) in enumerate(kept):
        im.save(os.path.join(d, f'{k:04d}.jpg'), quality=95); rows.append([plant, cls, k, n])
        t = im.copy(); t.thumbnail((T, T)); x, y = (k % cols) * T, (k // cols) * (T + 12); sheet.paste(t, (x, y)); dr.text((x + 2, y + T), str(k), fill='black')
    sheet.save(os.path.join(out, f'sheet_{plant}_{cls}.jpg'), quality=80)
    print(f'{plant}/{cls}: {len(names)} files -> {len(kept)} kept', flush=True)
with open(os.path.join(out, 'uniques.csv'), 'w', newline='') as f:
    w = csv.writer(f); w.writerow(['plant', 'class', 'idx', 'source_file']); w.writerows(rows)
