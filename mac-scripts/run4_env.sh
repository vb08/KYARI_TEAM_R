#!/bin/bash
# Purpose: run 4 step 3 - Python venv ~/kyari_env with torch, torchvision, open_clip_torch, pillow, numpy.
# Python: system python3 3.14 (torch supports it); brew install failed: /opt/homebrew not writable.
# Output: ~/kyari_env; log ~/Kyari_local/logs/run4_env.log.  Checked: imports torch and prints mps availability.
set -e
echo "$(date '+%T') brew install python@3.12"
# brew python@3.12 not possible: /opt/homebrew not writable by this user (25 Nov Mac); using system python3 (3.14)
PY=$(command -v python3)
[ -d ~/kyari_env ] || "$PY" -m venv ~/kyari_env
source ~/kyari_env/bin/activate
pip install -q --upgrade pip
pip install -q torch torchvision open_clip_torch pillow numpy
python -c "import torch, open_clip, PIL, numpy; print('torch', torch.__version__, 'mps', torch.backends.mps.is_available())"
echo "DONE env"
