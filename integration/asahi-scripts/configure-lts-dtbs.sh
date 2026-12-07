#!/bin/bash
set -euo pipefail
[[ $EUID == 0 ]] || { echo 'Run as root'; exit 1; }
f=/etc/default/update-m1n1
[[ -f $f ]] || { echo 'Missing upstream config'; exit 1; }
cp -an "$f" "$f.before-asahi-lts"
python3 - "$f" <<'PY'
import sys,re
from pathlib import Path
p=Path(sys.argv[1]); s=p.read_text(); line="DTBS=$(pacman -Qlq linux-asahi-lts 2>/dev/null | grep '/dtbs/[^/]*\\.dtb$' || true)"
s=re.sub(r'^\s*DTBS=.*$', '', s, flags=re.M); p.write_text(s.rstrip()+'\n'+line+'\n')
PY
