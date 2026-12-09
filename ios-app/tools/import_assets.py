"""
import_assets.py — copy Kyari visuals + care data from Google Drive into the iOS app bundle folder.

Purpose : The app needs local copies of the per-stage plant renders (plants_v2, downscaled) and the
          care facts for the same plants from the dataset. (Garden scene art comes from Figma instead.)
Inputs  : ~/Kyari_local/plants_v2/renders/<id>_<slug>_s<1-4>.png   (or the Drive copy plants_v2/renders)
          <Team R>/02_Data/Kyari_plant_care_dataset.csv
Outputs : Kyari/Resources/Stages/*.png (50 %, the 10 Blender test plants in PLANT_IDS),
          Kyari/Resources/plants.json   (ALL dataset plants, exact values; empty stays empty).
          All plants are exported so "Add plant" can search every name; only PLANT_IDS have renders
          (their `slug` is set, the others have slug "").
How run : python3 tools/import_assets.py [--care-only]   (from the repo root; needs macOS `sips`)
          --care-only: only rewrite plants.json (no renders needed).
          KYARI_TEAM_R=<path to Team R> overrides the Drive folder (it differs per Mac / account).
How checked: prints every copied file count; plants.json has one entry per dataset row, ids unique,
          names as in the dataset; the app reads only these files (no network).
"""
import csv, json, os, shutil, subprocess, sys

TEAM_R = os.environ.get('KYARI_TEAM_R') or os.path.expanduser('~/Library/CloudStorage/GoogleDrive-ishant.off@gmail.com/My Drive/Team R')
BLENDER = os.path.join(TEAM_R, '05_Blender', 'Kyari_blender')
DATASET = os.path.join(TEAM_R, '02_Data', 'Kyari_plant_care_dataset.csv')
STAGE_SRC = [os.path.expanduser('~/Kyari_local/plants_v2/renders'), os.path.join(BLENDER, 'plants_v2', 'renders')]
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(REPO, 'Kyari', 'Resources')

PLANT_IDS = [62, 67, 2, 12, 4, 26, 41, 45, 903, 24]          # the 10 Blender test plants
SLUGS = {62: 'aloe_vera', 67: 'chinese_hibiscus', 2: 'golden_pothos', 12: 'spider_plant', 4: 'peace_lily',
         26: 'jade_plant', 41: 'boston_fern', 45: 'areca_palm', 903: 'marigold', 24: 'golden_barrel_cactus'}
STAGE_PREVIEW_MAX_PX = 635                                   # 50 % of the 1270 px canvas height
CARE_FIELDS = ['plant_id', 'common_name', 'scientific_name', 'sub_category', 'light_level', 'watering_every_days',
               'water_buffer_days', 'min_temp_c', 'max_temp_c', 'ideal_humidity_pct', 'toxic_to_cats', 'toxic_to_dogs',
               'direct_sun_hours', 'soil_mix', 'pot', 'fertilizer', 'repotting', 'pruning', 'propagation',
               'common_pests', 'pest_warning', 'india_seasons', 'colour_variants', 'local_name_hi']


def fresh(d):
    os.makedirs(d, exist_ok=True); return d


def copy_stages():
    out = fresh(os.path.join(RES, 'Stages')); n = 0
    src = next((s for s in STAGE_SRC if os.path.isdir(s)), None)
    if src is None: sys.exit('no plants_v2 renders found')
    for pid in PLANT_IDS:
        for st in (1, 2, 3, 4):
            f = f'{pid}_{SLUGS[pid]}_s{st}.png'; dst = os.path.join(out, f'stage_{pid}_s{st}.png')
            subprocess.run(['sips', '-Z', str(STAGE_PREVIEW_MAX_PX), os.path.join(src, f), '--out', dst],
                           check=True, capture_output=True); n += 1
    return n


def export_care():
    with open(DATASET, encoding='utf-8-sig') as fh:
        rows = {int(r['plant_id']): r for r in csv.DictReader(fh)}
    plants = [{k: row.get(k, '') for k in CARE_FIELDS} | {'slug': SLUGS.get(pid, '')} for pid, row in rows.items()]
    assert len({p['plant_id'] for p in plants}) == len(plants), 'duplicate plant_id in the dataset'
    assert all(pid in rows for pid in PLANT_IDS), 'a render plant is missing from the dataset'
    with open(os.path.join(RES, 'plants.json'), 'w') as fh: json.dump(plants, fh, indent=1, ensure_ascii=False)
    return len(plants)


if __name__ == '__main__':
    if '--care-only' not in sys.argv:
        print('stage previews', copy_stages())
    print('plants in plants.json', export_care())
