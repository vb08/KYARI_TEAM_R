"""
Purpose: score vee8 (B, A and 'B + narrow Yellowing rule') on the 88 labelled team phone photos, same photos as the run 2 B check (vee/run2b_check).
Inputs:  <Team R>: Kyari_colab_results/vee8/{bestB.pt,headA.pt}, vee/phone_check/phone_leaf_labels.csv, 06_Apps/Kyari_mac_kit/phone_tests/
Method:  same as notebook cell 5: BioCLIP 2 visual; B = fine-tuned parts loaded over it (flip average), A = frozen visual + headA (x16 normalised);
         narrow rule = A says Yellowing AND B says Healthy or Leaf spot -> Yellowing. CPU only (MPS froze on this Mac before).
Output:  stdout + <out>/vee8_phone_answers.csv.   Run: HF_HUB_OFFLINE=1 ~/kyari_env/bin/python vee8_phone_check.py "<Team R>" <out>
"""
import csv, os, sys, copy, torch, torch.nn as nn, torch.nn.functional as F, open_clip
from PIL import Image, ImageOps
import torchvision.transforms as T
TR, OUT = sys.argv[1], sys.argv[2]
CLASSES = sorted(['Downy mildew','Healthy','Insect chewing damage','Leaf blight','Leaf curl','Leaf spot','Mosaic virus','Not a leaf or unclear','Powdery mildew','Rot and wilt','Rust','Scorch and dry leaf','Visible pests','Yellowing'])
clip, _, _ = open_clip.create_model_and_transforms('hf-hub:imageomics/bioclip-2'); visA = clip.visual.eval(); del clip
MEAN = getattr(visA, 'image_mean', None) or open_clip.OPENAI_DATASET_MEAN; STD = getattr(visA, 'image_std', None) or open_clip.OPENAI_DATASET_STD
tf = T.Compose([T.Resize(224), T.CenterCrop(224), T.ToTensor(), T.Normalize(MEAN, STD)])
R = os.path.join(TR, 'Kyari_colab_results', 'vee8')
headA = nn.Linear(visA.output_dim, 14); headA.load_state_dict(torch.load(os.path.join(R, 'headA.pt'), map_location='cpu'))
class LeafNet(nn.Module):
    def __init__(s, v): super().__init__(); s.visual = v; s.head = nn.Linear(v.output_dim, 14)
    def forward(s, x): return s.head(F.normalize(s.visual(x), dim=-1) * 16.0)
netB = LeafNet(copy.deepcopy(visA)); res = netB.load_state_dict({k: v.float() for k, v in torch.load(os.path.join(R, 'bestB.pt'), map_location='cpu').items()}, strict=False)
assert not res.unexpected_keys, res.unexpected_keys
netB.eval(); Y, H, LS = CLASSES.index('Yellowing'), CLASSES.index('Healthy'), CLASSES.index('Leaf spot')
rows = [r for r in csv.DictReader(open(os.path.join(TR, 'vee/phone_check/phone_leaf_labels.csv'))) if r['label'] != 'skip']
out = []
with torch.no_grad():
    for r in rows:
        x = tf(ImageOps.exif_transpose(Image.open(os.path.join(TR, '06_Apps/Kyari_mac_kit/phone_tests', r['photo']))).convert('RGB'))[None]
        pb = ((netB(x) + netB(torch.flip(x, dims=[3]))) / 2).softmax(1)[0]
        pa = headA(F.normalize(visA(x), dim=-1) * 16).softmax(1)[0]
        b, a = int(pb.argmax()), int(pa.argmax()); nr = Y if (a == Y and b in (H, LS)) else b
        out.append({'photo': r['photo'], 'label': r['label'], 'vee8B': CLASSES[b], 'vee8A': CLASSES[a], 'vee8B_narrow': CLASSES[nr]})
n = len(out); Hs = [o for o in out if o['label'] == 'Healthy']
for k in ['vee8B', 'vee8A', 'vee8B_narrow']:
    print(f"{k}: top-1 {sum(o['label'] == o[k] for o in out) / n:.1%} | Healthy kept {sum(o[k] == 'Healthy' for o in Hs)}/{len(Hs)} | false Yellowing on healthy {sum(o[k] == 'Yellowing' for o in Hs)}")
print('wrong (B+narrow):', [(o['photo'][-20:], o['label'], o['vee8B_narrow']) for o in out if o['label'] != o['vee8B_narrow']])
w = csv.DictWriter(open(os.path.join(OUT, 'vee8_phone_answers.csv'), 'w', newline=''), fieldnames=list(out[0])); w.writeheader(); w.writerows(out)
