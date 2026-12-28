"""Prepare Godot maps from the original Poly Haven JPGs. Run from repository root."""
from PIL import Image
from pathlib import Path
import sys
src = Path(sys.argv[1])
out = Path('assets/two_city_v5')
def rgb(name, size=512):
    return Image.open(src/(name+'.jpg')).convert('RGB').resize((size,size),Image.Resampling.LANCZOS)
def pack(name,*channels):
    Image.merge('RGBA',channels).save(out/(name+'.png'))

shrub='textures/shrub_02_'
pack('shrub_rgba', *rgb(shrub+'diff_1k').split(),rgb('shrub_02_Alpha').getchannel(0))
for field in ['nor_gl','arm']:
    rgb(shrub+field+'_1k').save(out/('shrub_'+field+'.jpg'),quality=95,subsampling=0)

# The quay and the port are resident together. Encode floor luminance,
# elevation, roughness, AO and tangent slopes without a third full texture.
deck='concrete_floor_worn_02_'
pack('deck',rgb(deck+'diff',1024).convert('L'),rgb(deck+'disp',1024).getchannel(0),
    *rgb(deck+'arm',1024).split()[:2])
rgb(deck+'nor_gl',1024).save(out/'deck_n.jpg',quality=95,subsampling=0)
