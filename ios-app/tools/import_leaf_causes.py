"""
import_leaf_causes.py — copy the leaf-problem causes and first steps into the iOS app bundle.

Purpose : The Diagnosis report shows, for the model's answer, the possible causes, what to look for and
          what to do. That text must come from the team's sourced table, not be written in the app.
Inputs  : <Team R>/02_Data/Kyari_causes_solutions.csv
          columns: class, cause, signs_to_check, first_steps, if_it_continues, when_to_give_up_or_get_help, sources, note
Outputs : Kyari/Resources/leaf_causes.json  (one object per CSV row, values copied word for word, empty stays empty).
          Rows whose class is not one of the model's 14 classes (e.g. "Sooty mould (not a model class yet)")
          are kept out, because the model can never answer them.
How run : python3 tools/import_leaf_causes.py   (from the repo root)
          KYARI_TEAM_R=<path to Team R> overrides the Drive folder (it differs per Mac / account).
How checked: prints rows kept per class; every one of the 14 classes must have at least one row, else it stops.
"""
import csv, glob, json, os, sys

CLASSES = ['Downy mildew', 'Healthy', 'Insect chewing damage', 'Leaf blight', 'Leaf curl', 'Leaf spot',
           'Mosaic virus', 'Not a leaf or unclear', 'Powdery mildew', 'Rot and wilt', 'Rust',
           'Scorch and dry leaf', 'Visible pests', 'Yellowing']   # = leaf_labels.txt order of the model

def team_r():
    if os.environ.get('KYARI_TEAM_R'):
        return os.environ['KYARI_TEAM_R']
    hits = glob.glob(os.path.expanduser('~/Library/CloudStorage/GoogleDrive-*/My Drive/Team R'))
    if not hits:
        sys.exit('Team R folder not found; set KYARI_TEAM_R')
    return hits[0]

SRC = os.path.join(team_r(), '02_Data', 'Kyari_causes_solutions.csv')
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'Kyari', 'Resources', 'leaf_causes.json')
FIELDS = ['class', 'cause', 'signs_to_check', 'first_steps', 'if_it_continues', 'when_to_give_up_or_get_help', 'sources', 'note']

with open(SRC, encoding='utf-8-sig', newline='') as f:
    rows = list(csv.DictReader(f))

kept = [{k: (r.get(k) or '').strip() for k in FIELDS} for r in rows if (r.get('class') or '').strip() in CLASSES]
counts = {c: sum(1 for r in kept if r['class'] == c) for c in CLASSES}
for c, n in counts.items():
    print(f'{n:2d}  {c}')
missing = [c for c, n in counts.items() if n == 0]
if missing:
    sys.exit(f'No rows for: {missing}')

with open(OUT, 'w', encoding='utf-8') as f:
    json.dump(kept, f, ensure_ascii=False, indent=1)
print(f'{len(kept)} of {len(rows)} rows -> {OUT}')
