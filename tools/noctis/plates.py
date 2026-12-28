"""Pack CC0 photographs without mixing roughness or lighting into colour."""
import argparse, hashlib, json, subprocess
from pathlib import Path
from urllib.request import urlopen
from PIL import Image

p = argparse.ArgumentParser()
p.add_argument('cache', type=Path)
cache = p.parse_args().cache
art = Path(__file__).resolve().parents[2]/'assets/noctis'
records = json.loads((art/'SOURCES.json').read_text())['assets']

def source(asset, tail):
    path, record = next((k,v) for k,v in records[asset]['files'].items() if k.endswith(tail))
    f = cache/asset/path
    if not f.exists():
        f.parent.mkdir(exist_ok=True,parents=True)
        f.write_bytes(urlopen(record['url'],timeout=60).read())
    assert hashlib.sha256(f.read_bytes()).hexdigest()==record['sha256']
    return f

tiles = ['roof_slates_03','metal_plate_02','rough_linen','mossy_stone_wall']
for channel in ['diff','nor_gl','arm']:
    sheet = Image.new('RGB',(1024,1024))
    for i,asset in enumerate(tiles):
        # 8 texel repeat guard. All four source sets are OpenGL, never DX.
        t = Image.open(source(asset,channel+'_1k.jpg')).convert('RGB').resize((496,496),Image.Resampling.LANCZOS)
        cell = Image.new('RGB',(512,512))
        for x in (-488,8,504):
            for y in (-488,8,504):
                cell.paste(t,(x,y))
        sheet.paste(cell,(512*(i%2),512*(i//2)))
    sheet.save(art/f'guild_{channel}.jpg',quality=97,subsampling=0)
sky = source('kloofendal_48d_partly_cloudy_puresky','sky.hdr')
subprocess.run(['convert',sky,'-colorspace','Gray','-auto-level','-level','3%,95%,0.78',
                '-colorspace','sRGB','-quality','95',art/'overcast.jpg'],check=True)
