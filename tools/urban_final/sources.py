"""Refresh the street manifest from shipped files and pinned, in-tree CC0 records."""
from pathlib import Path
import hashlib
import json

ROOT = Path(__file__).resolve().parents[2]
REV = 'b46df386c1c507f6547655c07b87aec906f5362b'
KIT = ROOT / 'assets/architecture_identity'
FORGE = ROOT / 'tools/urban_final/forge'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def record(path):
    return {'path': path.relative_to(ROOT).as_posix(), 'sha256': digest(path)}


inputs = []
scans = []
for directory, group, ids in [
    ('morozov/facades', 'sources', 'concrete_slab_wall_02 brick_wall_006 rusty_metal_sheet grey_roof_tiles brick_wall_12 box_profile_metal_sheet'),
    ('detail', 'files', 'white_sandstone_bricks'),
    ('streets', 'surfaces', 'snow_01 dark_wood'),
    ('xinhai_world', 'assets', 'blue_metal_plate'),
    ('architecture', 'files', 'blue_metal_plate'),
    ('noctis', 'assets', 'roof_slates_03 metal_plate_02 rough_linen mossy_stone_wall'),
]:
    path = ROOT / 'assets' / directory / 'SOURCES.json'
    data = json.loads(path.read_text())
    assert data['license'] == 'CC0-1.0'
    inputs.append(record(path))
    for name in ids.split():
        entries = data[group]
        if group == 'files':
            chosen = [r for r in entries if r['file'].startswith(name + '_')]
            assert chosen
            authors = [chosen[0].get('author', data.get('author'))]
        else:
            authors = list(entries[name]['authors'])
        assert all(authors)
        scans.append({'asset': name, 'page': 'https://polyhaven.com/a/' + name,
                      'authors': authors, 'source_files_and_sha256': f'{inputs[-1]["path"]}#{group}/{name}'})

inputs.append(record(ROOT / 'tools/facades/glazing.json'))
assets = ROOT / 'assets'
files = [assets / 'xinhai_facades/windows.png']
for channel in ('diff', 'nor_gl', 'arm'):
    files.extend([KIT / f'orders_{channel}.jpg', assets / f'streets/snow_01_{channel}_1k.jpg',
                  assets / ('architecture' if channel == 'arm' else '') / f'blue_metal_plate_{channel}_1k.jpg',
                  assets / f'pbr_refinement/river_{channel}.jpg', assets / f'noctis/guild_{channel}.jpg'])
sources = [ROOT / 'tools/architecture_identity/build.py', FORGE.parent / 'build.sh', *sorted(FORGE.glob('*.py'))]
manifest = {
    'version': 3, 'spdx': 'CC0-1.0', 'license': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'original_geometry': {
        'author': 'negrWinter project (Codex, original geometry)', 'revision': REV,
        'url': 'https://github.com/cocococecece0-stack/negrWinter/tree/' + REV + '/tools/urban_final/forge',
        'build': 'Blender 5.3.1 / 6dba84d904e6, PR46 cloud.sh run, Godot 4.7.2',
        'processing': 'Metre sections, bevelled edges, corner normals, tangents, UV0, finish and cavity in UV2. Paired shells share anchors. No embedded textures.',
        'scripts': [record(p) for p in sources],
        'glb': [record(p) for p in sorted(KIT.glob('street_*.glb'))]},
    'reused': {
        'provider': 'Poly Haven', 'terms': 'https://polyhaven.com/license',
        'processing': 'Existing sheets unchanged. Source URL and SHA-256 by manifest group and ID (file prefix for files arrays). Room HDRIs in tools/facades/glazing.json.',
        'source_manifests': inputs, 'scans': scans, 'resident_maps': [record(p) for p in files]}
}
assert len(manifest['original_geometry']['glb']) == 4
(KIT / 'street_sources.json').write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
