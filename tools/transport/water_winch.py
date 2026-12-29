"""Two original mono transport loops. No sampled recordings."""
from pathlib import Path
from math import sin, tau, exp
import random, struct, subprocess

root = Path(__file__).resolve().parents[2]/'assets/transport'
rate = 24000
for name in ['bow', 'capstan']:
    buffer = bytearray()
    rng = random.Random(92)
    low = hiss = 0.
    for i in range(3*rate):
        t = i/rate
        value = rng.uniform(-1,1)
        low += .018*(value-low)
        hiss += .26*(value-hiss)
        def tone(f):
            return sin(tau*f*t)
        if name=='bow':
            chop = .54+.23*tone(2)+.14*tone(11/3)+.07*tone(7)
            y = .085*tone(56)+.049*tone(110)+low*1.42+chop*(hiss-low)
        else:
            click = exp(-39*(t%.25))
            grain = sin(tau*183*t+.38*tone(4))
            y = low+.11*grain*(.7+.3*tone(2))+click*(.18*tone(242)+.48*hiss+.16*value)
        y *= min(1.,t*75.,(3-t)*75.)
        buffer.extend(struct.pack('<h',round(max(-1,min(y,1))*32766)))
    subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ar',str(rate),'-ac','1',
                    '-i','pipe:0','-c:a','libvorbis','-q:a','4',root/(name+'.ogg')],input=buffer,check=True)
