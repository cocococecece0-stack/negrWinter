"""Integrate stationary light flux in Noctis metres. This is a light
volume, not a colour map. RGB is the first angular moment, A is intensity.
Moving machinery, player-dependent effects and the procession stay dynamic.
"""
from pathlib import Path
import numpy as np
from PIL import Image

heights = [0, 3, 6, 10, 32, 36, 40, 64]
X, Z = np.meshgrid(np.arange(512)*.625-60, np.arange(256)*.75-80)
energy = np.zeros((8,256,512,4), dtype=np.float32)

def add(x,y,z,lumens,reach,room=None):
    x0,x1 = np.searchsorted(X[0],[x-reach,x+reach])
    z0,z1 = np.searchsorted(Z[:,0],[z-reach,z+reach])
    dx,dz = x-X[z0:z1,x0:x1], z-Z[z0:z1,x0:x1]
    # Thick workshop walls separate the displays and the outer court.
    wall = 1.
    if room is not None:
        inside = (abs(x-dx-room)<11.8)&(abs(z-dz-89)<9.2)
        opening = (abs(x-dx-room)<3)&(z-dz<81)
        wall = np.where(opening | (inside == (abs(x-room)<11.8 and 80<z<98)),1.,.045)
    for j,h in enumerate(heights):
        dy = y-h
        if abs(dy)>=reach: continue
        d2 = dx*dx+dy*dy+dz*dz
        soft = np.maximum(0,1.-d2/(reach*reach))
        E = wall*lumens*soft*soft/(2.25+d2)
        field = energy[j,z0:z1,x0:x1]
        field[:,:,3] += E
        flux = E/np.sqrt(.6+d2)
        for c,v in enumerate((dx,dy,dz)): field[:,:,c] += flux*v

for ward in (0,100,200):
    for s in (-1,1):
        for z in (5,16,27):
            add(ward+s*5.25,3.69,z,7.,9.)
        for z in (5,16,27,38):
            add(ward+s*15.,7.,z,4.4,8.)
        for z in (10.5,21.5,32.5):
            add(ward+s*15.6,10.,z,4.,7.5)
        for z in (78,86,94):
            add(ward+s*17.6,2.68,z,4.2,6.,ward)
        for j in range(7):
            add(ward+s*27.8,2.66,74+j*4,5.,5.4,ward)
        for x in (5.84,8.84):
            add(ward+s*x,3.22,78.39,4.,5.5,ward)
        for j in range(3):
            add(ward+s*(4.36+j*3),3.1,79.1,2.4,5.8,ward)
            add(ward+s*(4.12+j*2.72),3.3,97.,3.,6.,ward)
        add(ward+s*6.7,5.,-39.6,6.,9.)
        for z in (-30,37):
            add(ward+s*2.8,3.,z,4.,7.)
    add(ward,4.,78.35,5.,7.,ward)
    for x in (-4,0,4):
        for z in (84,89,94):
            add(ward+x,6.45,z,9.,10.,ward)
for s in (-1,1):
    for k in range(5):
        for side in (-1,1):
            add(150+side*2.38,34.9,21.5+s*(16+8*k),4.,6.)
    for x in (-8,-4,0,4,8):
        add(150+x,3.5,21.5+s*11.6,5.,9.)
    for y in (34,39):
        for x in (-6.4,6.4):
            add(150+x,y,21.5+s*11.5,4.,8.)
    for side in (-1,1):
        for k in range(4):
            add(150+side*12.6,36,21.5+s*64+k*5-7.5,6.,9.)
        for k in range(3):
            add(150+side*(5+3*k),36,21.5+s*49.6,4.8,8.)
        add(150+side*7.84,37,21.5+s*76,9.,11.)
        add(150+s*11,65.8,21.5+side*10,5.,9.)
    add(150,37,21.5+s*64,7.,12.)
add(158,36,21.5,8.,9.)
# Encode directionality separately, including cancellation between sources.
energy[:,:,:,:3] = .5+.5*energy[:,:,:,:3]/(.002+energy[:,:,:,3:])
energy[:,:,:,3] = np.sqrt(energy[:,:,:,3]/4.)
atlas = energy.reshape(4,2,256,512,4).transpose(0,2,1,3,4).reshape(1024,1024,4)
Image.fromarray(np.uint8(np.clip(atlas*255+.5,0,255))).save(
    Path(__file__).resolve().parents[2]/'assets/noctis/irradiance.png')
