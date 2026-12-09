# Claude's by-eye leaf-problem labels for the phone test photos (index = phone/sheets/index.csv).
# skip = flower close-ups, screenshots/collages, backlit or unclear photos, plants whose leaves are hard to judge.
# Healthy includes naturally coloured/spotted leaves (golden sedum, gold-dust croton, red begonia/coleus) on purpose: they test false alarms.
import csv, sys
idx, out = sys.argv[1:3]
R = lambda *a: [x for r in a for x in (range(r[0], r[1] + 1) if isinstance(r, tuple) else [r])]
INSECT = R(2, 3, 27, 28, 29, 37)
HEALTHY = R((4, 12), 21, (22, 26), 35, (41, 44), (47, 82), (90, 107), 110, (116, 118), 136, (142, 144))
lab = {}
for i in INSECT: lab[i] = 'Insect chewing damage'
for i in HEALTHY: assert i not in lab, i; lab[i] = 'Healthy'
rows = list(csv.DictReader(open(idx)))
with open(out, 'w', newline='', encoding='utf-8') as fh:
    w = csv.writer(fh); w.writerow(['photo', 'label', 'labelled_by'])
    for r in rows: w.writerow([r['photo'], lab.get(int(r['n']), 'skip'), 'Claude by eye (contact sheet), 6 Dec'])
from collections import Counter
print(Counter(lab.get(int(r['n']), 'skip') for r in rows))
