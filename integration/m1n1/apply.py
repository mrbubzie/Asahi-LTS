from pathlib import Path
import re,sys
root=Path(sys.argv[1]); here=Path(__file__).parent; p=root/'src/kboot.c'; s=p.read_text()
if 'Preserving iBoot warm registration' not in s:
    if '"apfs-preboot-uuid"' in s: raise SystemExit('Upstream UUID implementation exists; review manually')
    pattern=r'    if \(dt_set_rng_seed_sep\(node\)\) \{\s*if \(dt_set_rng_seed_adt\(node\)\)\s*bail\("FDT: couldn\x27t set random seed"\);\s*\}'
    s,n=re.subn(pattern,lambda m:(here/'sep-handoff.c.inc').read_text().rstrip(),s)
    if n!=1: raise SystemExit('Unexpected upstream RNG implementation; review manually')
if 'static int dt_set_sep(void)' not in s: raise SystemExit('Upstream SEP reservation missing; review reference implementation manually')
if 'local-policy-manifest' not in s or 'iboot-manifest' not in s:
    raise SystemExit('Upstream SEP manifest handoff missing; review reference implementation manually')
p.write_text(s)
