from pathlib import Path
import sys
p=Path(sys.argv[1])/'update-m1n1'
s=p.read_text()
anchor='if [ -z "$DTBS" ]; then'
assert s.count(anchor)==1, 'Review changed upstream DTBS handling'
# Override stale Aurora package selection only when the LTS kernel is installed.
insert='''if command -v pacman >/dev/null 2>&1 && pacman -Q linux-asahi-lts >/dev/null 2>&1; then
    DTBS=$(pacman -Qlq linux-asahi-lts | grep -E '/dtbs/([^/]+/)?[^/]+\\.dtb$' || true)
    if [ -z "$DTBS" ]; then
        echo "No Asahi LTS device trees found" >&2
        exit 1
    fi
fi

'''
p.write_text(s.replace(anchor,insert+anchor))
