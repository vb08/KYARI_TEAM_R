# Purpose: vee fix for doc problems #4/#5 — apply vee_label_rules.csv to the unzipped photos (DATA, default /content/data).
# Inputs: VEE folder (vee_label_rules.csv), DATA/manifest.csv (plant + original label per file). Output: files removed / moved; printed counts.
# Idempotent: a file already removed or moved is skipped, so "Run all" again is safe. Checked: smoke test on vandana's Mac (VEE_CHANGES.md).
import csv as _csv, os as _os, shutil as _sh
_DATA = _os.environ.get('KYARI_DATA', '/content/data')
_rules = {(r['plant'], r['problem']): r for r in _csv.DictReader(open(_os.path.join(VEE, 'vee_label_rules.csv'), encoding='utf-8-sig'))}
_done = {}
for _r in _csv.DictReader(open(_os.path.join(_DATA, 'manifest.csv'), encoding='utf-8-sig')):
    _rule = _rules.get((_r['plant'], _r['problem']))
    if not _rule or not _r['split']: continue
    _src = _os.path.join(_DATA, _r['split'], _r['file'].replace('\\', '/'))
    if not _os.path.exists(_src): continue
    if _rule['action'] == 'exclude':
        _os.remove(_src)
    elif _rule['action'] == 'relabel':
        _dst = _os.path.join(_DATA, _r['split'], _rule['new_class'], _os.path.basename(_src)); _os.makedirs(_os.path.dirname(_dst), exist_ok=True); _sh.move(_src, _dst)
    _k = (_rule['plant'], _rule['problem'], _rule['action']); _done[_k] = _done.get(_k, 0) + 1
print('vee label rules applied:', {f'{p} / {q} ({a})': n for (p, q, a), n in _done.items()} or 'nothing left to change')
