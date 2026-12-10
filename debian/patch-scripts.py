from pathlib import Path
import sys
p=Path(sys.argv[1]); s=p.read_text(); anchor='if [ -z "$DTBS" ]; then'
assert s.count(anchor)==1, 'Upstream DTB handling changed; review required'
s=s.replace(anchor,'''if [ -z "$DTBS" ]; then
    release=${ASAHI_KERNEL_RELEASE:-$(uname -r)}
    DTBS=$(find "/usr/lib/linux-image-$release/apple" -maxdepth 1 -name '*.dtb' -type f 2>/dev/null || true)
fi
'''+anchor)
p.write_text(s)
