"""Static Godot inputs. Never follow a project reference outside this checkout."""
from pathlib import Path
import re

VEHICLE = ('mobile.glb', 'mobile_far.glb', 'pc.glb')
STEMS = {
    **{'assets/'+s: VEHICLE for s in ('living/stop_', 'living/signals_',
        'morozov_v3/fastback_', 'aurelia_art/roof_')},
    'assets/aurelia_art/fixtures_': ('arm.png','diff.png','nor_gl.png'),
    'assets/north/snow_02_': ('arm.jpg','diff.jpg','nor_gl.jpg'),
    'assets/pbr_refinement/river_': ('arm.jpg','diff.jpg','nor_gl.jpg'),
    'assets/pbr_refinement/ashlar_': ('diff_1k.jpg','nor_gl_1k.jpg'),
}
LFS = b'version https://git-lfs.github.com/spec/v1'


def local(root, path):
    if path.is_absolute() or '\\' in str(path) or ':' in str(path):
        raise ValueError('invalid path')
    clean = Path()
    for part in path.parts:
        if part == '..':
            if not clean.parts:
                raise ValueError('escape')
            clean = clean.parent
        else:
            clean /= part
            # Check before folding a later .. (symlink/../file).
            if (root/clean).is_symlink():
                resolved = (root/clean).resolve(strict=True)
                if not resolved.is_relative_to(root.resolve()):
                    raise ValueError('external link')
    return clean


def check_ref(root, source, ref, tracked, uids):
    if ref.startswith('user://'):
        return
    if ref.startswith('uid://'):
        if ref not in uids:
            raise ValueError('unknown UID')
        return
    path = local(root, Path(ref[6:]) if ref.startswith('res://') else source.parent/ref)
    if ref.endswith('_'):
        if str(path) not in STEMS:
            raise ValueError('undeclared stem')
        targets = [Path(str(path)+s) for s in STEMS[str(path)]]
    elif ref.endswith('/'):
        if not any(path in name.parents for name in tracked):
            raise ValueError('empty dynamic directory')
        return
    elif str(path)=="assets/%s.glb" and source==Path("native/aurelia_street.gd"):
        targets=[Path("assets/"+f+".glb") for f in ("aurelia_art/bistro", "scans/painted_wooden_bench",
                 "scans/metal_trash_can","scans/fire_hydrant")]
    elif '%' in ref:
        # Require a matching tracked family. Enumerated stems above must have every variant.
        pattern = re.escape(str(path)).replace('%s', '[^/]+').replace('%d', '[0-9]+')
        if not any(re.fullmatch(pattern, str(name)) for name in tracked):
            raise ValueError('unknown dynamic pattern')
        return
    else:
        targets = [path]
    for target in targets:
        if target not in tracked or not (root/local(root,target)).is_file():
            raise ValueError('missing '+str(target))


def inspect_input(root, path, tracked, uids):
    try:
        checked = root/local(root,path)
        if not checked.is_file():
            return 'missing '+str(path)
        with checked.open('rb') as f:
            if f.read(128).startswith(LFS):
                return 'unfetched LFS '+str(path)
        if path.suffix in {'.uid','.import'}:
            if path.with_suffix('') not in tracked:
                return 'orphan '+str(path)
            for value in re.findall(r'(?m)^(?:uid=")?(uid://[a-z0-9]+)',checked.read_text()):
                if value in uids:
                    return 'duplicate UID '+str(path)+' '+uids[value]
                uids[value] = str(path)
    except (RuntimeError, OSError, ValueError) as e:
        return str(path)+' '+str(e)

# Only a complete directive at the beginning of a line is an include. Shader
# rewriters use '#include "' as string data; do not join fragments across it.
def literals(text):
    pattern = r'''(?m)(?:\b(?:preload|load)\(\s*|\bpath\s*=\s*|^[ \t]*#include[ \t]+)(["'])([^"'\r\n]+)\1'''
    return [m.group(2) for m in re.finditer(pattern, text)]
