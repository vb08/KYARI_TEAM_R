"""Converts the leaf problem model (BioCLIP 2 ViT-L/14 fine-tuned on Colab: bestB.pt) to Core ML for the iPhone, 8-bit weights.
Input 'image' 224x224 RGB (scale 1/255, normalising inside the model); output: 14 class probabilities (labels = leaf_labels.txt order).
Same preprocessing as the Android app and Colab: resize short side to 224, centre crop.
Usage (Mac, Python 3.12):  python3 leaf_coreml.py <bestB.pt> <leaf_labels.txt> <out folder> [check folder]
  check folder (optional): <class>/<photo>.jpg sub-folders (e.g. a few test photos per class from the training zip's test_unseen_source)
  -> prints top-1 of Core ML vs PyTorch and how often they agree.
Done check: Core ML top-1 within 1 point of PyTorch on the check photos."""
import os, sys
import numpy as np, torch, torch.nn as nn, torch.nn.functional as F, open_clip, coremltools as ct
from coremltools.optimize.coreml import OpLinearQuantizerConfig, OptimizationConfig, linear_quantize_weights
from PIL import Image, ImageOps

best, labels_txt, out = sys.argv[1], sys.argv[2], sys.argv[3]; os.makedirs(out, exist_ok=True)
LABELS = [l for l in open(labels_txt, encoding="utf-8").read().splitlines() if l]; assert len(LABELS) == 14
clip, _, _ = open_clip.create_model_and_transforms("hf-hub:imageomics/bioclip-2"); v = clip.visual; del clip
mean = getattr(v, "image_mean", None) or open_clip.OPENAI_DATASET_MEAN; std = getattr(v, "image_std", None) or open_clip.OPENAI_DATASET_STD

class Leaf(nn.Module):   # same as LeafNet in the Colab notebook, with normalising + softmax inside
    def __init__(s):
        super().__init__(); s.visual = v; s.head = nn.Linear(v.output_dim, 14)
        s.register_buffer("m", torch.tensor(mean).view(1, 3, 1, 1)); s.register_buffer("s", torch.tensor(std).view(1, 3, 1, 1))
    def forward(s, x): return s.head(F.normalize(s.visual((x - s.m) / s.s), dim=-1) * 16.0).softmax(1)

net = Leaf().eval()
res = net.load_state_dict({k: t.float() for k, t in torch.load(best, map_location="cpu").items()}, strict=False)
assert not res.unexpected_keys, res.unexpected_keys
traced = torch.jit.trace(net, torch.rand(1, 3, 224, 224))
ml = ct.convert(traced, inputs=[ct.ImageType(name="image", shape=(1, 3, 224, 224), scale=1 / 255.0, color_layout=ct.colorlayout.RGB)],
                classifier_config=ct.ClassifierConfig(LABELS), convert_to="mlprogram", compute_precision=ct.precision.FLOAT16,
                minimum_deployment_target=ct.target.iOS16)
ml = linear_quantize_weights(ml, OptimizationConfig(global_config=OpLinearQuantizerConfig(mode="linear_symmetric")))
ml.short_description = "Kyari leaf problem model (BioCLIP 2 fine-tuned, 14 classes, 8-bit weights)"
path = os.path.join(out, "KyariLeafProblem_B.mlpackage"); ml.save(path)
print("saved", path, round(sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(path) for f in fs) / 1e6), "MB", flush=True)

if len(sys.argv) > 4:
    d = sys.argv[4]; n = agree = r_pt = r_ml = 0
    for c in sorted(os.listdir(d)):
        if c not in LABELS: continue
        for f in sorted(os.listdir(os.path.join(d, c))):
            im = ImageOps.exif_transpose(Image.open(os.path.join(d, c, f))).convert("RGB")
            w, h = im.size; k = 224 / min(w, h); im = im.resize((max(224, round(w * k)), max(224, round(h * k))), Image.BILINEAR)
            l, u = (im.width - 224) // 2, (im.height - 224) // 2; im = im.crop((l, u, l + 224, u + 224))
            x = torch.from_numpy((np.asarray(im, np.float32) / 255).transpose(2, 0, 1)[None])
            with torch.no_grad(): p = LABELS[int(net(x).argmax())]
            pr = ml.predict({"image": im}); m = pr.get("classLabel") or max(next(v for v in pr.values() if isinstance(v, dict)).items(), key=lambda kv: kv[1])[0]
            n += 1; agree += p == m; r_pt += p == c; r_ml += m == c
    msg = f"Leaf Core ML check on {n} photos: top-1 PyTorch {r_pt / n:.1%}, Core ML {r_ml / n:.1%}; same answer {agree / n:.1%}"
    print(msg); open(os.path.join(out, "leaf_coreml_check.md"), "w").write(msg + "\n")
