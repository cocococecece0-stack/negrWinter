"""Audit Xinhai texture imports and the baked lotus mesh without a DCC session."""
from collections import Counter
from pathlib import Path
import json
import re
import struct
import sys

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'assets'
PLATES = ['xinhai/v4/*', 'xinhai/*', 'xinhai_facades/*', 'xinhai_world/*',
          'shipyard/*', 'streets/concrete_slab_wall_02_*', 'streets/dark_wood_*',
          'streets/stone_pavers_*', 'pbr_library/asphalt_02_arm_*',
          'environment/forest_ground*', 'morozov_winter/overcast.png']


def verify_imports(cache):
    counts = Counter()
    for pattern in PLATES:
        files = sorted(ASSETS.glob(pattern + '.import'))
        assert files, pattern
        for path in files:
            record = path.read_text()
            if not re.search(r'^importer="texture', record, re.M):
                continue
            assert 'mipmaps/generate=true' in record, path
            routes = dict(re.findall(r'^path\.(\w+)="res://([^"]+)"', record, re.M))
            mobile = routes.keys() & {'astc', 'etc2'}
            assert len(mobile) == 1, path
            key = mobile.pop()
            assert routes.keys() & {'bptc', 's3tc'}, path
            if cache:
                for compiled in routes.values():
                    assert (ROOT / compiled).stat().st_size > 0, compiled
            counts[key] += 1
    print('plates', dict(counts), 'cache', cache)


def verify_lotus():
    root = ASSETS / 'xinhai/v4'
    data = (root / 'lotus.glb').read_bytes()
    magic, version, length, size, kind = struct.unpack_from('<4sIII4s', data)
    assert (magic, version, length, kind) == (b'glTF', 2, len(data), b'JSON')
    gltf = json.loads(data[20:20+size])
    offset = 20 + size + 8
    views = gltf['bufferViews']
    prim, = gltf['meshes'][0]['primitives']
    access = gltf['accessors']
    position = access[prim['attributes']['POSITION']]
    uv = access[prim['attributes']['TEXCOORD_0']]
    assert abs(position['max'][1] - position['min'][1] - .218) < .0001
    assert uv['type'] == 'VEC2' and uv['componentType'] == 5126
    view = views[uv['bufferView']]
    start = offset + view.get('byteOffset', 0) + uv.get('byteOffset', 0)
    for i in range(uv['count']):
        pair = struct.unpack_from('<ff', data, start + i * view.get('byteStride', 8))
        assert all(-.00001 <= u <= 1.00001 for u in pair), (i, pair)
    assert 'NORMAL' in prim['attributes'] and uv['count'] == position['count']
    assert access[prim['indices']]['count'] == 3 * 604
    mat = gltf['materials'][prim['material']]
    pbr = mat['pbrMetallicRoughness']
    for texture, suffix in [(pbr['baseColorTexture'], 'BaseColor'),
                            (mat['normalTexture'], 'NormalGL'),
                            (mat['occlusionTexture'], 'ORM'),
                            (pbr['metallicRoughnessTexture'], 'ORM')]:
        image = gltf['images'][gltf['textures'][texture['index']]['source']]
        buf = views[image['bufferView']]
        start = offset + buf.get('byteOffset', 0)
        png = data[start:start+buf['byteLength']]
        assert struct.unpack_from('>II', png, 16) == (512, 512)
        assert png == (root / ('lotus_' + suffix + '.png')).read_bytes(), suffix
    settings = (root/'lotus.glb.import').read_text()
    assert 'meshes/generate_lods=true' in settings and 'meshes/ensure_tangents=true' in settings
    print('lotus 604 tris, 218 mm, UV in range, embedded and extracted PBR match')


if __name__ == '__main__':
    verify_lotus()
    verify_imports('--cache' in sys.argv)
