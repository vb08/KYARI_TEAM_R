# 5. Final scores (vee7): A, B, A+B average, WiSE weight mix, each with and without the Yellowing bias -> report.md
# Nothing below is tuned on outside photos: fixed 0.5 mixes, and the Yellowing bias is chosen on val only.
import json, csv as _csv
Yi = CLASSES.index('Yellowing'); S = ['val', 'test', 'test_unseen_source']
def macro(P, Y): pr = P.argmax(1); return float(np.mean([(pr[Y == i] == i).mean() for i in range(14) if (Y == i).any()]))
def shift(P, b):
    L = np.log(np.clip(P, 1e-9, 1)); L[:, Yi] += b; E = np.exp(L - L.max(1, keepdims=True)); return E / E.sum(1, keepdims=True)
def pick_bias(Pv, Yv):   # largest val mean class recall; val top-1 may drop at most 0.5 point
    base = float((Pv.argmax(1) == Yv).mean()); bb, bm = 0.0, macro(Pv, Yv)
    for b in np.arange(0.25, 4.01, 0.25):
        Q = shift(Pv, b)
        if float((Q.argmax(1) == Yv).mean()) >= base - 0.005 and macro(Q, Yv) > bm + 1e-9: bb, bm = float(b), macro(Q, Yv)
    return bb
Ys = {s: FE[s][1].numpy() for s in S}
with torch.no_grad(): PA = {s: headA(FE[s][0].to(DEV) * 16).softmax(1).cpu().numpy() for s in S}   # A = BioCLIP 2 kept fixed + head
bestB = {k: v.float() for k, v in torch.load(os.path.join(OUT, 'bestB.pt'), map_location=DEV).items()}
def run_all():
    out = {}
    for s in S:
        P, Y = predict(s); assert (Y == Ys[s]).all(), 'photo order differs from cell 3'; out[s] = P
    return out
net.load_state_dict(bestB, strict=False); PB = run_all(); print('B scored', flush=True)
# WiSE-FT (Wortsman et al. 2022): average the fine-tuned weights with the original BioCLIP 2 weights (head: with head A), 0.5 / 0.5
_c0, _, _ = open_clip.create_model_and_transforms('hf-hub:imageomics/bioclip-2'); V0 = {'visual.' + k: v for k, v in _c0.visual.state_dict().items()}; del _c0
_hA = headA.state_dict()
wise = {k: 0.5 * v + 0.5 * (_hA[k[5:]].float() if k.startswith('head.') else V0[k].to(DEV).float()) for k, v in bestB.items()}
net.load_state_dict(wise, strict=False); PW = run_all(); net.load_state_dict(bestB, strict=False); print('WiSE scored', flush=True)
def override(PA_, PB_):   # rule fixed on 6 Dec from vee6 (before vee7 was trained): if A answers Yellowing, answer Yellowing; else B's answer
    P = PB_.copy(); m = PA_.argmax(1) == Yi; P[m] = 0.0; P[m, Yi] = 1.0; return P
MODELS = {'A (fixed + head)': PA, 'B (fine-tuned)': PB, 'A+B average': {s: 0.5 * PA[s] + 0.5 * PB[s] for s in S}, 'WiSE 0.5': PW,
          'B + A Yellowing override': {s: override(PA[s], PB[s]) for s in S}}
for name in list(MODELS):
    b = pick_bias(MODELS[name]['val'], Ys['val'])
    if b > 0: MODELS[name + f' + Yellowing bias {b}'] = {s: shift(MODELS[name][s], b) for s in S}
files = [os.path.basename(f) for f, _ in SPLITS['test_unseen_source']]
def clear_set(path, val):
    if not os.path.exists(path): return []
    lab = {r['file']: r['label'] for r in _csv.DictReader(open(path))}
    return [k for k, f in enumerate(files) if lab.get(f) == val]
SEL = {'clearly yellow, run 4 hand check': clear_set(os.path.join(V4, 'yellowing_outside_labels.csv'), 'Yellowing'),
       'clearly yellow, Claude check 6 Dec': clear_set(os.path.join(VEE, 'yellowing_review', 'yellowing_outside_labels_claude.csv'), 'yellow')}
def row(name, M):
    Yo = Ys['test_unseen_source']; Po = M['test_unseen_source']; pr = Po.argmax(1)
    r = report(name, Po, Yo); cells = [f"{r['top1']:.1%}", f"{r['top2']:.1%}", f"{r['healthy_vs_problem']:.1%}", f"{r['recall'].get('Yellowing', float('nan')):.0%}"]
    cells += [f"{(pr[k] == Yi).mean():.0%} ({len(k)})" if len(k) else '-' for k in (np.array(v, dtype=int) for v in SEL.values())]
    cells += [f"{float((M['test'].argmax(1) == Ys['test']).mean()):.1%}", f"{float((M['val'].argmax(1) == Ys['val']).mean()):.1%}", f"{macro(M['val'], Ys['val']):.1%}"]
    return f"| {name} | " + ' | '.join(cells) + ' |', r
out = ['# Leaf problem model on BioCLIP 2 (' + os.path.basename(OUT) + ')', '',
       'Run 2 B (team best so far): outside top-1 69.8% (run 4 report, same photos). Mixes are fixed at 0.5; Yellowing bias chosen on val only.', '',
       '| Model | outside top-1 | outside top-2 | outside healthy vs problem | outside Yellowing | ' + ' | '.join(SEL) + ' | test top-1 | val top-1 | val mean class recall |',
       '|---' * (8 + len(SEL)) + '|']
REC = {}
for name, M in MODELS.items():
    line, r = row(name, M); out.append(line); REC[name] = r['recall']
out += ['', '## Outside photos: recall per class', '', '| Class | ' + ' | '.join(REC) + ' |', '|---' * (1 + len(REC)) + '|']
for c in REC['B (fine-tuned)']: out.append(f'| {c} | ' + ' | '.join(f"{REC[n].get(c, float('nan')):.0%}" for n in REC) + ' |')
open(os.path.join(OUT, 'report.md'), 'w').write('\n'.join(out) + '\n'); print('\n'.join(out))
with open(os.path.join(OUT, 'predictions_outside_all.csv'), 'w') as fh:
    fh.write('file,true,' + ','.join(f'"{n}"' for n in MODELS) + '\n')
    for k, f in enumerate(files): fh.write(f"{f},{CLASSES[Ys['test_unseen_source'][k]]}," + ','.join(CLASSES[M['test_unseen_source'][k].argmax()] for M in MODELS.values()) + '\n')
with open(os.path.join(OUT, 'predictions_outside.csv'), 'w') as fh:   # B only, same format as before
    fh.write('file,true,pred,conf\n')
    for k, f in enumerate(files): p = PB['test_unseen_source'][k]; fh.write(f"{f},{CLASSES[Ys['test_unseen_source'][k]]},{CLASSES[p.argmax()]},{p.max():.3f}\n")
json.dump({n: {'outside_top1': float((M['test_unseen_source'].argmax(1) == Ys['test_unseen_source']).mean())} for n, M in MODELS.items()}, open(os.path.join(OUT, 'scores.json'), 'w'), indent=1)
print('DONE - report.md written')
