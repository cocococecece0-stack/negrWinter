"""Original Foley only. Seeded pressure/noise models, no recordings or music."""
from pathlib import Path
import hashlib
import csv
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/audio/cinematics_v2'
RATE = 24000
rows = []
rng = np.random.default_rng(223707)


def clock(seconds):
    global t
    t = np.arange(int(RATE * seconds)) / RATE


def air(lo, hi):
    # Warm up the filter before the first sample.
    n = rng.normal(size=len(t) + RATE // 2)
    wave = sosfilt(butter(3, [lo, hi], fs=RATE, btype='band', output='sos'), n)[-len(t):]
    return wave / wave.std()


def blow(delay, decay, lo, hi):
    s = np.maximum(t-delay, 0)
    return air(lo, hi) * (1 - np.exp(-s*1300)) * np.exp(-s/decay)


def mode(hz, decay, delay=0.):
    s = np.maximum(0, t-delay)
    return np.sin(2*np.pi*s*hz)*np.exp(-s/decay)*(1-np.exp(-s*590))


def emit(name, y, model, loop=False):
    if loop:
        # Overlap into the loop tail, avoiding a discontinuity.
        n = int(.36*RATE)
        f = np.linspace(0., np.pi/2, n)
        y[-n:] = y[-n:]*np.cos(f) + y[:n]*np.sin(f)
        y = y[n:]
    else:
        y[-240:] *= np.linspace(1, 0, 240)
    y = .61*y/np.max(abs(y))
    dest = OUT/(name+'.ogg')
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(RATE),'-ac','1',
                    '-i','pipe:0','-c:a','libvorbis','-q:a','4','-fflags','+bitexact',
                    '-flags:a','+bitexact',str(dest)], input=y.astype('<f4').tobytes(),check=True)
    rows.append([dest.name,len(y),RATE,'loop' if loop else 'one-shot',model,
                 'negrWinter · original DSP · tools/cinematics_v2/synthesize.py',
                 'CC0-1.0','https://creativecommons.org/publicdomain/zero/1.0/',
                 hashlib.sha256(dest.read_bytes()).hexdigest()])


def bed(name, night):
    clock(16.36)
    gust = .54+.23*np.sin(1.31*t)+.19*np.cos(t*.83)
    y = air(44,230)*gust*.46
    if name=='north':
        y += air(270,910)*gust**2 + .16*air(1200,2500)
        y += .29*air(94,103)*np.exp(-((t-10)/2)**2)
    if name=='bay':
        y += air(112,1250)*(.15+.84*np.sin(.56*t)**4)
        y += .32*air(1400,4930)*np.sin(.56*t-.28)**6
    if name=='canal':
        y += .5*air(670,6100)*gust+.24*air(105,460)
        for at in rng.uniform(.45,16.,36):
            y += mode(rng.uniform(540,2040),.016,at)
    if name=='gorge':
        y += air(85,420)*gust+.2*air(1320,2700)
        y += .13*air(400,406)*np.sin(.58*t)**2
    if night:
        y = .65*y + .4*air(56,159)*gust + .08*air(1810,1830)
    else:
        y += air(900,1760)*.12
    emit(name+('_night' if night else '_day'),y,name+' · pressure layers',True)


if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    for zone in ['north','bay','canal','gorge']:
        for dark in [False,True]:
            bed(zone,dark)
    clock(12.36)
    emit('rain',air(2670,8400)*(.5+.2*np.sin(t))+.4*air(350,980),'canopy rain',True)
    emit('air',air(100,840)*(.46+.34*np.sin(t*1.5))+.1*air(820,2200),'air slip',True)
    for i in range(3):
        static = air(725,3190)
        if i==0: static += 2*air(190,590)*np.sin(t*.85)**2
        if i==1: static = static*.16+air(360,630)*np.sign(np.sin(3*t))*(np.sin(5*t)>.1)
        if i==2: static *= .2+(np.cos(t*6+np.sin(17*t))>.36)
        emit('radio'+str(i),static,'AM receiver · '+str(i),True)
    clock(.54)
    for surface,lo,hi,d in [('snow',1300,5450,.083),('asphalt',340,3300,.036),
                             ('stone',120,2200,.027),('puddle',1800,8210,.094),
                             ('wood',210,1160,.052),('metal',1550,4700,.03)]:
        for v in range(3):
            k = rng.uniform(.91,1.085)
            foot = blow(.009,.035,52,145)+.64*blow(.016,d,lo*k,hi*k)
            foot += .38*blow(.085+v*.008,.043,lo,hi)
            if surface=='snow': foot += .48*blow(.072,.106,813,6310)*(np.sin(t*143)>.0)
            if surface=='stone': foot += .88*mode(660*k,.04,.017)
            if surface=='puddle':
                for at in rng.uniform(.04,.24,10): foot += .5*mode(rng.uniform(690,2700),.012,at)
            if surface in ['wood','metal']:
                hz=925 if surface=='metal' else 177
                foot += mode(hz*k,.122,.018)+.47*mode(hz*2.34*k,.088,.018)
            emit(surface+str(v),foot,'heel / toe · '+surface)
    clock(3.4)
    bell = sum(mode(f,.98/(1+i*.5))/(1+i*.6) for i,f in enumerate([431,622,1114,1878,2674]))
    emit('bell',bell+.21*blow(.001,.035,200,6000),'inharmonic bell')
    emit('train',air(62,350)*np.sin(t*.94)**4+.31*air(260,265),'distant train')
    emit('rewind',bell[::-1]+.22*blow(2.51,.72,174,2760),'reverse bell and slip')
    emit('gull',.52*air(997,1080)*np.exp(-((t-.47)/.15)**2)+.27*air(822,846)*np.exp(-((t-.74)/.112)**2),'gull call')
    clock(1.2)
    for name,lo,hi,d,f in [('door',47,285,.079,89),('switch',2000,7000,.017,1343),
            ('lever',237,2500,.11,377),('rail',90,570,.58,234),('tire',417,3903,.32,71),
            ('wiper',252,826,.17,313),('wing',65,1490,.34,133),('heat',152,1708,.47,264),
            ('cafe',1300,6700,.077,1842),('knock',145,511,.052,311),('stone_echo',157,851,.15,364),
            ('water',208,2800,.31,625),('core',46,166,.34,63)]:
        y=blow(.006,d,lo,hi)+.51*mode(f,d*1.44,.008)+.34*blow(.12,d,lo,hi)
        if name in ('rail','wiper','stone_echo'): y+=.48*np.roll(y,int(.43*RATE))
        emit(name,y,name+' · friction and resonant body')
    with (ROOT/'docs/handoff/cinematics_v2/AUDIO_MANIFEST.csv').open('w',newline='') as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow(['file','samples','hz','use','synthesis','origin','license','terms','sha256'])
        w.writerows(rows)
    print(len(rows),'mono Vorbis files')
