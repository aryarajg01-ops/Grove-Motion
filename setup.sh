set -eu
cd "$(dirname "$0")"
python3 -m venv .venv
.venv/bin/python -m pip install --no-cache-dir -r requirements.txt
.venv/bin/python download.py
