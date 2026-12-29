"""Repack licensed field and foley effects from a verified offline source directory."""
import json
import hashlib
import re
import subprocess
import sys
import zipfile
from pathlib import Path

src = Path(sys.argv[1])
dest = Path(__file__).resolve().parents[2] / 'assets' / 'environment_sfx'
dest.mkdir(parents=True, exist_ok=True)
manifest = dest/'credits.json'
prior = json.loads(manifest.read_text()) if manifest.exists() else {}
cc = 'https://creativecommons.org/licenses/by/3.0/'
zero = 'https://creativecommons.org/publicdomain/zero/1.0/'
registry = {}
oga = 'https://opengameart.org/'
commit = '2617ea9081882955f16a98bb0298fab656e351eb'
luanti = 'https://raw.githubusercontent.com/luanti-org/minetest_game/'+commit+'/mods/default/'

def source(file, title, author, version, slug, license=cc):
    data = (src/file).read_bytes()
    entry = dict(title=title, author=author, version=version, license=license,
                 page=oga+'content/'+slug if slug else luanti+'README.md',
                 source=oga+'sites/default/files/'+file if slug else luanti+'sounds/default_'+file,
                 sha256=hashlib.sha256(data).hexdigest(), outputs={})
    if prior and prior[file]['sha256'] != entry['sha256']:
        raise ValueError('Source revision mismatch: '+file)
    registry[file] = entry
    return file

def encode(key, name, member='', effects='anull'):
    data = zipfile.ZipFile(src/key).read(member) if member else (src/key).read_bytes()
    filt = 'aresample=24000,'+effects
    command = ['ffmpeg','-nostdin','-hide_banner','-loglevel','info','-i','pipe:','-ac','1','-af']
    scan = subprocess.run(command+[filt+',volumedetect','-f','null','-'],input=data,
                          stderr=subprocess.PIPE,check=True)
    peak = float(re.search(rb'max_volume: ([-.0-9]+) dB',scan.stderr)[1])
    filt += ',volume=%.2fdB'%(-4.-peak)
    target = dest/(name+'.ogg')
    subprocess.run(command+[filt,'-map_metadata','-1','-c:a','libvorbis','-q:a','4','-y',str(target)],
                   input=data,stderr=subprocess.PIPE,check=True)
    registry[key]['outputs'][target.name] = dict(member=member or key,
        input_sha256=hashlib.sha256(data).hexdigest(), changes='mono Vorbis, '+filt)

for kind, artist, ref, terms in [('snow','Ryding',94337,zero),('ice','InspectorJ',416967,cc)]:
    for i in [1,2,3]:
        key = source(f'{kind}_footstep.{i}.ogg','default_'+kind+'_footstep',
                     artist+' via Minetest Game',commit,'',terms)
        registry[key]['original'] = f'https://freesound.org/people/{artist}/sounds/{ref}/'
        encode(key,kind+str(i),effects='highpass=f=65')
key = source('footsteps_0.zip','Footsteps on different surfaces',
             'congusbongus, swuing, EminYILDIRIM','2021-12-17','footsteps-on-different-surfaces')
for folder, name in [('boots','stone'),('wood','wood'),('water','wet'),('grass','brush')]:
    with zipfile.ZipFile(src/key) as z:
        registry[key][folder+'_credits'] = z.read('footsteps/'+folder+'/license.txt').decode()
    for i in range(3):
        encode(key,name+str(i+1),f'footsteps/{folder}/{i}.ogg')
key = source('rpg_sound_pack.zip','RPG Sound Pack','artisticdude','2011-05-19','rpg-sound-pack',zero)
for file, name in [('metal-small1','iron1'),('metal-small2','iron2'),('wood-small','knock'),
                   ('cloth-heavy','cloth'),('bottle','ceramic')]:
    encode(key,name,'RPG Sound Pack/inventory/'+file+'.wav')
key = source('wind.zip','Wind','IgnasD','2015-03-04','wind',zero)
encode(key,'wind','wind/Wind.ogg','highpass=f=52,afade=t=in:d=0.21,afade=t=out:st=6.22:d=0.4')
encode(key,'gust','wind/Wind2.ogg','atrim=start=1:end=4.5,asetpts=PTS-STARTPTS,highpass=f=90')
key = source('rain_thunder_loop.wav','Rain and Thunder Loop','DoKashiteru','2009-06-25','rain-and-thunder-loop')
# Isolate the steady rain band. Thunder has an independent propagation delay.
encode(key,'rain',effects='highpass=f=560,highpass=f=560')
encode(key,'roof',effects='highpass=f=315,lowpass=f=1100')
key = source('thunderclap_0.ogg','Thunder','Jerimee (instrument by René Nyffenegger)','2015-02-16','thunder')
encode(key,'thunder',effects='atrim=start=0.98:end=7.34,asetpts=PTS-STARTPTS')
key = source('water_sounds.wav','Water sounds','Vinrax, https://opengameart.org/users/vinrax','2018-07-23','water-sounds')
for name, start, end in [('drop1',.197,.89),('drop2',1.41,1.99),('splash',2.07,3.44)]:
    encode(key,name,effects=f'atrim=start={start}:end={end},asetpts=PTS-STARTPTS,afade=t=out:st={end-start-.09}:d=.08'.replace('d=.08','d=0.08'))
manifest.write_text(json.dumps(registry,indent=2,ensure_ascii=False)+'\n')
