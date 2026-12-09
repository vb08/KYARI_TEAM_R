# vee8 results — leaf model (vandana, 8 Dec 2026)

**Verdict:** vee8 B is as good as run 2 B (the app model) overall and better on Scorch, Rot, Healthy, Insect and Curl, but worse on Leaf spot. The Yellowing rule fixed before training finds 2–3× more yellow leaves (35% vs 14%) and is the best overall on outside photos (71.4%), but costs 2 false "Yellowing" answers on 82 healthy phone photos. Gains of 1–2 points are within run-to-run noise (runs moved ±1). **Not adopted; needs team review.**

All training photos have an open licence (the 66 unknown-licence web photos were removed before this run).

## Same photos, all models

| Model | Outside top-1 (2,347) | Outside Yellowing (214) | Clearly yellow (83, Claude check) | Phone top-1 (88) | False Yellowing on healthy phone photos (82) |
|---|---|---|---|---|---|
| run 2 B (app; Core ML) | 69.7% | 14% | – | 90.9% | 0 |
| vee8 B | 70.4% | 13% | 34% | 90.9% | 0 |
| vee8 A (fixed BioCLIP 2 + head) | 57.6% | 35% | 61% | 86.4% | 2 |
| **vee8 B + narrow Yellowing rule** (fixed 8 Dec, before training) | **71.4%** | **35%** | **64%** | 88.6% | 2 |

Narrow rule: if A says Yellowing and B says Healthy or Leaf spot → Yellowing; otherwise B's answer.
run 2 B is scored with its Core ML export (PyTorch weights lost); Colab scored it 69.8% with a flip average.

## Outside recall per class

| Class | run 2 B | vee8 B | vee8 B + narrow rule |
|---|---|---|---|
| Healthy (641) | 85% | 87% | 85% |
| Insect chewing damage (354) | 91% | 93% | 93% |
| Leaf curl (222) | 93% | 98% | 98% |
| Leaf spot (569) | **68%** | 60% | 59% |
| Rot and wilt (58) | 41% | 50% | 50% |
| Scorch and dry leaf (289) | 42% | 52% | 52% |
| Yellowing (214) | 14% | 13% | **35%** |

## What vee8 was trained on
Team 30 Nov photo set (Yellowing cleaned) + vee fixes: class balance (cap 1,000 per plant × class, weights 1/count^0.75), 8 label rules (1,406 unclear photos excluded or relabelled), Kaggle flower-leaf set (668, MIT), Mendeley money plant (255, CC BY 4.0), Mendeley rose nutrient deficiency (Yellowing 105 + Healthy 108, CC BY 4.0). All extras train only, checked against val/test/outside look-alikes. Test top-1 93.1%, best val 94.1%.

## Phone mistakes (vee8 B + narrow rule, 10 of 88)
4 geranium-like healthy leaves → Rust (same in run 2 B); 2 healthy → Yellowing (the rule); 3 insect photos → pests/healthy/powdery; 1 healthy → insect.

## Still open
- No yellow-leaf phone photos exist yet, so the Yellowing gain is shown only on outside photos (H1 yellow photos needed).
- One run only: a repeat would show whether +1–2 points is real.
- On the phone the rule needs both A and B (≈2× compute unless the first 16 blocks are shared).

Files: `Kyari_colab_results/vee8/` (report.md, bestB.pt, headA.pt, predictions), `vee/v8/vee8_phone_answers.csv`, `vee/run2b_check/`, notebook `vee/vee8.ipynb`, log `vee/VEE_CHANGES.md`.
