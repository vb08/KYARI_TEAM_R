"""Pack vee6 train-only extra photos -> v6_extra.zip (train/<Class>/<Plant>__<source>__<n>.jpg, longest side 512, JPEG q90)
and v6_extra_labels.csv (one row per photo: zip name, class, plant, source, original file, licence).
Sources:
 kaggleflower = Kaggle 'Flower Leaf Diseases Dataset New and Update' (shuvokumarbasak4004, MIT), augmented copies removed
               (256-bit dHash <= 10 over rotations/flips), classes checked by eye on contact sheets (6 Dec).
 webrose      = 19 rose photos saved from a web image search by vandana (licence unknown), checked by eye.
Usage: python pack_v6.py <flower uniques dir> <rose dir> <out dir>"""
import sys, os, csv, zipfile, io
from PIL import Image

uni, rose_dir, pothos_dir, out = sys.argv[1:5]
PLANT = {'banana_bush': 'Banana_Bush', 'crape_jasmine': 'Crape_Jasmine_Chandni', 'dwarf_white_bauhinia': 'Dwarf_White_Bauhinia',
         'hibiscus': 'Chinese_Hibiscus', 'night_flowering_jasmine': 'Night_flowering_Jasmine_Parijat', 'rose': 'Rose'}
# (plant, folder) -> team class; None = excluded (mixed labels). Index filters from the contact sheets.
MAP = {('banana_bush', 'yld'): 'Yellowing', ('crape_jasmine', 'yld'): 'Yellowing', ('dwarf_white_bauhinia', 'yld'): 'Yellowing',
       ('hibiscus', 'blight'): 'Yellowing',                       # sheet: mostly plain yellow leaves; dark/torn/brown ones dropped below
       ('rose', 'blight'): 'Yellowing',                           # mixed set: keep only the plain yellow leaves
       ('hibiscus', 'death_leaf'): 'Scorch and dry leaf', ('dwarf_white_bauhinia', 'death_leaf'): 'Scorch and dry leaf',
       ('hibiscus', 'scorch'): 'Scorch and dry leaf', ('banana_bush', 'scorch'): 'Scorch and dry leaf',
       ('night_flowering_jasmine', 'early_blight'): 'Leaf blight', ('crape_jasmine', 'insect_bite'): 'Insect chewing damage',
       ('night_flowering_jasmine', 'red_spot'): None,             # grey mottled, no clear spots
       **{(p, 'healthy'): 'Healthy' for p in PLANT}}
KEEP = {('hibiscus', 'blight'): set(range(39)) - {9, 12, 15, 16, 17, 20, 22, 23, 25, 27, 31, 36, 38},
        ('rose', 'blight'): {30, 44, 48, 52, 60}}
ROSE = {'Yellowing': ['images (1).jpg', 'images (10).jpg', 'images (11).jpg', 'images (12).jpg', 'images (13).jpg', 'images (14).jpg',
                      'images (17).jpg', 'images (18).jpg', 'images (20).jpg', 'images (3).jpg', 'images (4).jpg', 'images (9).jpg'],
        'Leaf spot': ['images (16).jpg', 'images (8).jpg']}

def _n(i): return 'images.jpg' if i == 0 else f'images ({i}).jpg'
# webpothos = 62 pothos photos saved from a web image search by vandana (licence unknown), checked by eye on a contact sheet:
# Yellowing = clearly yellow leaves (not marbling); Healthy = normal golden marbling; dropped: Shutterstock watermarks
# (21, 31, 57, 60, images.jpg), croton (58), neon pothos (6), brown spots (47), unclear (4, 28).
POTHOS = {'Yellowing': ['Golden_Pothos_Leaves_Turning_Yellow_480x480.webp'] + [_n(i) for i in (1, 12, 13, 14, 2, 22, 3, 36, 40, 9)],
          'Healthy': [_n(i) for i in (10, 11, 15, 16, 17, 18, 19, 20, 23, 24, 25, 26, 27, 29, 30, 32, 33, 34, 35, 37, 38, 39,
                                      41, 42, 43, 44, 45, 46, 48, 49, 5, 50, 51, 52, 53, 54, 55, 56, 59, 7, 8)]}

def jpg(im):
    r = min(1.0, 512 / max(im.size)); im = im.resize((round(im.width * r), round(im.height * r)), Image.BICUBIC) if r < 1 else im
    b = io.BytesIO(); im.save(b, 'JPEG', quality=90); return b.getvalue()

os.makedirs(out, exist_ok=True); rows = []; n = {}
with zipfile.ZipFile(os.path.join(out, 'v6_extra.zip'), 'w', zipfile.ZIP_STORED) as z:
    for plant in sorted(os.listdir(uni)):
        for folder in sorted(os.listdir(os.path.join(uni, plant))):
            cls = MAP[(plant, folder)]
            if cls is None: continue
            d = os.path.join(uni, plant, folder)
            for f in sorted(os.listdir(d)):
                k = int(f.split('.')[0])
                if (plant, folder) in KEEP and k not in KEEP[(plant, folder)]: continue
                key = (PLANT[plant], 'kaggleflower'); n[key] = n.get(key, 0) + 1
                name = f'train/{cls}/{PLANT[plant]}__kaggleflower__{n[key]:05d}.jpg'
                z.writestr(name, jpg(Image.open(os.path.join(d, f)).convert('RGB')))
                rows.append([name, cls, PLANT[plant], 'kaggleflower', f'{plant}/{folder}/{f}', 'MIT'])
    for cls, files in ROSE.items():
        for f in files:
            key = ('Rose', 'webrose'); n[key] = n.get(key, 0) + 1
            name = f'train/{cls}/Rose__webrose__{n[key]:05d}.jpg'
            z.writestr(name, jpg(Image.open(os.path.join(rose_dir, f)).convert('RGB')))
            rows.append([name, cls, 'Rose', 'webrose', f, 'unknown (web image search)'])
    for cls, files in POTHOS.items():
        for f in files:
            key = ('Golden_Pothos', 'webpothos'); n[key] = n.get(key, 0) + 1
            name = f'train/{cls}/Golden_Pothos__webpothos__{n[key]:05d}.jpg'
            z.writestr(name, jpg(Image.open(os.path.join(pothos_dir, f)).convert('RGB')))
            rows.append([name, cls, 'Golden_Pothos', 'webpothos', f, 'unknown (web image search)'])
with open(os.path.join(out, 'v6_extra_labels.csv'), 'w', newline='', encoding='utf-8') as fh:
    w = csv.writer(fh); w.writerow(['file', 'class', 'plant', 'source', 'original', 'licence']); w.writerows(rows)
from collections import Counter
print('photos', len(rows)); print(Counter(r[1] for r in rows)); print(Counter((r[1], r[2]) for r in rows if r[1] == 'Yellowing'))
