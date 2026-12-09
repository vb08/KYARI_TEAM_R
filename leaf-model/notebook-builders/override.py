# Exploratory: on outside predictions, test "if A answers Yellowing, answer Yellowing, else B's answer".
import csv, sys, collections
R = list(csv.DictReader(open(sys.argv[1], encoding='utf-8'))); cols = list(R[0])[2:]; A, B = cols[0], cols[1]
lab = {r['file']: r['label'] for r in csv.DictReader(open(sys.argv[2], encoding='utf-8'))}
def ev(name, f):
    n = len(R); ok = sum(f(r) == r['true'] for r in R)
    Y = [r for r in R if r['true'] == 'Yellowing']; cy = [r for r in R if lab.get(r['file']) == 'yellow']
    fp = sum(f(r) == 'Yellowing' and r['true'] != 'Yellowing' for r in R)
    yy = sum(f(r) == 'Yellowing' for r in Y) / len(Y); cc = sum(f(r) == 'Yellowing' for r in cy)
    print(f"{name}: top1 {ok / n:.1%} | Yellowing {yy:.0%} | clearly yellow {cc}/{len(cy)} | wrong Yellowing answers {fp}")
ev('B', lambda r: r[B])
ev('A says Yellowing -> Yellowing, else B', lambda r: 'Yellowing' if r[A] == 'Yellowing' else r[B])
print('A Yellowing answers on other photos:', collections.Counter(r['true'] for r in R if r[A] == 'Yellowing' and r['true'] != 'Yellowing'))
