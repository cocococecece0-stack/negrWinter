"""Pack CC0 source files from the local folder described in SOURCES.md (Pillow)."""
from pathlib import Path
from PIL import Image
import sys, shutil
src = Path(sys.argv[1])
out = Path('assets/two_city_v5')

def read(name):
    return Image.open(src/(name+'.jpg')).convert('RGB')

def channel(name, i=0):
    return read(name).getchannel(i)

def pack(name,*channels):
    Image.merge('RGBA',channels).save(out/(name+'.png'))

stone = 'precast_stone_paving_'
for t in ['nor_gl','diff']:
    shutil.copyfile(src/(stone+t+'.jpg'),out/('quay_'+t+'_1k.jpg'))
pack('quay_armh',*read(stone+'arm').split(),channel(stone+'disp'))
salt = 'asphalt_snow_'
pack('winter',read(salt+'diff').convert('L'),channel(salt+'disp'),
     channel('muddy_tracks_disp'),channel('muddy_tracks_arm'))
pack('winter_surface',*read(salt+'nor_gl').split()[:2],*read(salt+'arm').split()[:2])
