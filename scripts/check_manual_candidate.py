"""Validate current manual-candidate without packaging or publishing legacy source."""
import hashlib
import pathlib
import re
import shutil
import subprocess
import tempfile
import zipfile

repo = pathlib.Path(__file__).resolve().parents[1]
root = repo / 'manual-candidate' / 'KoolSupport'
toc = (root / 'KoolSupport.toc').read_text(encoding='utf-8')
version = re.search(r'^## Version: (.+)$', toc, re.M).group(1).strip()
assert f'KS.VERSION = "{version}"' in (root / 'Core.lua').read_text(encoding='utf-8')
archives = list((repo / 'baselines').glob(f'KoolSupport-v{version}-*.zip'))
assert len(archives) == 1, f'Expected exactly one archive for {version}'
archive = archives[0]
sha = hashlib.sha256(archive.read_bytes()).hexdigest()
assert sha in (repo / 'docs' / 'CHAT-TRANSITION.md').read_text(encoding='utf-8'), 'Handoff checksum missing'
paths = {p.relative_to(root.parent).as_posix(): p for p in root.rglob('*') if p.is_file()}
with zipfile.ZipFile(archive) as z:
    assert z.testzip() is None, 'ZIP integrity failure'
    assert len(z.namelist()) == len(paths) and set(z.namelist()) == set(paths), 'Archive/source file mismatch'
    for name, path in paths.items():
        assert z.read(name) == path.read_bytes(), f'Archive/source bytes differ: {name}'
for line in toc.splitlines():
    if line.strip() and not line.startswith('#'):
        assert (root / line.replace('\\', '/')).is_file(), f'Missing TOC entry: {line}'
lua = next((p for name in ('lua5.4', 'lua', 'texlua') if (p := shutil.which(name))), None)
assert lua, 'Lua 5.4 or texlua required'
files = sorted(root.rglob('*.lua'))
with tempfile.TemporaryDirectory() as temp:
    check = pathlib.Path(temp) / 'syntax.lua'
    check.write_text('\n'.join(f'assert(loadfile([[{p}]]))' for p in files), encoding='utf-8')
    subprocess.run([lua, str(check)], check=True)
subprocess.run([lua, str(repo / 'tests' / 'manual-candidate' / 'test_perf.lua'), str(root)], check=True)
subprocess.run([lua, str(repo / 'tests' / 'manual-candidate' / 'test_runtime21.lua'), str(root)], check=True)
print(f'{version}: {len(files)} Lua files; {len(paths)} source files match exact ZIP; SHA-256 {sha}')
