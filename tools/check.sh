#!/bin/sh
set -e
cd "$(dirname "$0")/.."

. tools/family_python.sh

(cd WarmGunKit && swift test)
python3 -m unittest -q tools.test_gates
python3 -m unittest -q tools.test_phone
python3 tools/gates.py
python3 -m unittest -q tools.test_voice_parity
python3 tools/voice_parity.py
"$python" -m unittest -q tools.test_sanitize_tree
"$python" tools/sanitize_tree.py
echo "all checks green"
