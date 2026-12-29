"""Original synthesised transport effects. No third party samples or music."""
from pathlib import Path
import struct, math, wave, random, subprocess, tempfile

rng = random.Random(8509)
rate = 24000
target = Path(__file__).resolve().parents[2]/'assets/transport'
for name,seconds in [('rail',2),('tyre',2),('door',.44),('air',.49)]:
    buf=bytearray()
    slow=fast=0.
    for i in range(round(rate*seconds)):
        t=i/rate
        v=rng.uniform(-1,1)
        slow += .014*(v-slow)
        fast += .24*(v-fast)
        n=fast-slow
        def tone(freq): return math.sin(math.tau*freq*t)
        if name=='rail':
            u=t%.5
            knock=math.exp(-40*u)+.68*math.exp(-54*((u-.077)%.5))
            y=.53*slow+.086*tone(97)+.044*tone(284)+knock*(.23*tone(172)+n*.62)
        elif name=='door':
            latch=math.exp(-80*abs(t-.392))
            y=.41*n+.06*tone(489-275*t)+latch*(.28*tone(149)+.55*v)
        elif name=='air':
            y=(v-fast)*.39*math.exp(-4*t)
        else:
            y=.45*n+1.35*slow+.051*tone(67)
        y*=min(1,t*130,(seconds-t)*130)
        buf.extend(struct.pack('<h',round(max(-1,min(y,1))*32766)))
    with tempfile.TemporaryDirectory() as temp:
        path=Path(temp)/'take.wav'
        with wave.open(str(path),'wb') as w:
            w.setparams((1,2,rate,0,'NONE',''))
            w.writeframes(buf)
        subprocess.run(['ffmpeg','-v','error','-y','-i',path,'-c:a','libvorbis','-q:a','4',target/(name+'.ogg')],check=True)
