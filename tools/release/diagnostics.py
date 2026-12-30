"""Only bounded plain text from our gates, never user directories or raw build trees."""
from pathlib import Path
from gate import ROOT, scrub

out = ROOT/'build/diagnostics'
out.mkdir(parents=True,exist_ok=False)
total = 0
source=ROOT/'build/qa'
for path in sorted(source.rglob('*')):
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(source):
        continue
    if path.suffix not in {'.log','.txt','.json','.tsv','.csv','.sha256'} and path.name!='REVISION':
        continue
    cap = 16*1024**2
    with path.open('rb') as stream:
        if path.stat().st_size>cap:
            stream.seek(-cap,2)
        data=scrub(stream.read(cap).decode('utf-8','replace')).encode('utf-8')
    total+=len(data)
    if total>128*1024**2:
        raise SystemExit('diagnostic size limit exceeded')
    dest=out/path.relative_to(source)
    dest.parent.mkdir(parents=True,exist_ok=True)
    dest.write_bytes(data)
print('diagnostics bytes',total)
