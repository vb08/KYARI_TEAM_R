#!/bin/bash
# Purpose: V3 step 1 - Python 3.12 env ~/kyari_coreml with torch 2.7.0 + coremltools 9.0 (versions sandeep used, 25 Nov).
# Why: coremltools has no wheel for Python 3.14 (system) and Homebrew is not writable on this Mac -> uv (installed from PyPI, no admin).
# Output: ~/kyari_coreml; log ~/Kyari_local/logs/v3_env.log. Checked: prints coremltools + torch versions.
set -e
echo "$(date +%T) install uv from PyPI into ~/kyari_env"
~/kyari_env/bin/pip install -q uv
UV=~/kyari_env/bin/uv
$UV python install 3.12
[ -d ~/kyari_coreml ] || $UV venv -p 3.12 ~/kyari_coreml
VIRTUAL_ENV=~/kyari_coreml $UV pip install torch==2.7.0 coremltools==9.0 open_clip_torch pillow numpy
~/kyari_coreml/bin/python -c "import coremltools, torch, sys; print('python', sys.version.split()[0], 'coremltools', coremltools.__version__, 'torch', torch.__version__)"
echo "DONE v3 env $(date +%T)"
