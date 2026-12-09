# Numbered contact sheets of all phone test photos (recursive), 5 x 4 tiles; index.csv = n, photo (path relative to phone_tests, '/')
import os, sys, csv
from PIL import Image, ImageDraw, ImageOps
root, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
L = sorted(os.path.relpath(os.path.join(d, f), root).replace(os.sep, '/') for d, _, fs in os.walk(root) for f in fs
           if f.lower().endswith(('.jpg', '.jpeg', '.png', '.webp')))
with open(os.path.join(out, 'index.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['n', 'photo']); [w.writerow([i, p]) for i, p in enumerate(L)]
T, C, R = 260, 5, 4
for s in range(0, len(L), C * R):
    sh = Image.new('RGB', (C * T, R * T), 'white'); d = ImageDraw.Draw(sh)
    for k, p in enumerate(L[s:s + C * R]):
        im = ImageOps.exif_transpose(Image.open(os.path.join(root, p))).convert('RGB'); im.thumbnail((T - 6, T - 6))
        x, y = (k % C) * T, (k // C) * T; sh.paste(im, (x + 3, y + 3))
        d.rectangle([x + 3, y + 3, x + 60, y + 24], fill='black'); d.text((x + 7, y + 7), str(s + k), fill='white')
    sh.save(os.path.join(out, f'sheet_{s // (C * R):02d}.jpg'), quality=85)
print(len(L), 'photos')
