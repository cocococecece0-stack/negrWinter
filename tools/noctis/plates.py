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

# The four public-domain models have unique UVs. Keep their original charts.
cargo = ['food_pomegranate_01','wooden_crate_01','wicker_basket_01','food_apple_01']
for channel in ['diff','nor_gl','arm']:
    sheet = Image.new('RGB',(1024,1024))
    for i,asset in enumerate(cargo):
        for key in records[asset]['files']:
            source(asset,key)
        if i in (0,3) and channel=='arm':
            rough = Image.open(source(asset,'rough_1k.jpg')).convert('L')
            tile = Image.merge('RGB',(Image.new('L',rough.size,255),rough,Image.new('L',rough.size)))
        else:
            tile = Image.open(source(asset,channel+'_1k.jpg')).convert('RGB')
        tile = tile.resize((496,496),Image.Resampling.LANCZOS)
        cell = Image.new('RGB',(512,512))
        cell.paste(tile,(8,8))
        for edge in (0,504):
            n = 8 if edge==0 else 503
            cell.paste(cell.crop((n,8,n+1,504)).resize((8,496)),(edge,8))
        for edge in (0,504):
            n = 8 if edge==0 else 503
            cell.paste(cell.crop((0,n,512,n+1)).resize((512,8)),(0,edge))
        sheet.paste(cell,(512*(i%2),512*(i//2)))
    sheet.save(art/f'cargo_{channel}.jpg',quality=97,subsampling=0)

# Static shelf inventory shares an atlas across all districts. Source and
# target chart order must match atelier.py. Data channels stay linear.
slots = ['bench_vice_01','cross_pein_hammer','jug_01','brass_pot_02','wooden_bookshelf_worn',
         'gothic_coffee_table','book_encyclopedia_set_01','book_encyclopedia_set_01']
for channel in ['diff','nor_gl','arm']:
    sheet = Image.new('RGB',(2048,1024))
    for i,asset in enumerate(slots):
        for key in records[asset]['files']: source(asset,key)
        prefix = ['cover_','paper_'][i-6] if i>=6 else ''
        if i==7 and channel=='arm':
            rough = Image.open(source(asset,'paper_roughness_1k.jpg')).convert('L')
            tile = Image.merge('RGB',(Image.new('L',rough.size,255),rough,Image.new('L',rough.size)))
        else:
            tile = Image.open(source(asset,prefix+channel+'_1k.jpg')).convert('RGB')
        t = tile.resize((496,496),Image.Resampling.LANCZOS)
        cell = Image.new('RGB',(512,512))
        for x in (-488,8,504):
            for y in (-488,8,504): cell.paste(t,(x,y))
        sheet.paste(cell,(512*(i%4),512*(i//4)))
    sheet.save(art/f'atelier_{channel}.jpg',quality=97,subsampling=0)
