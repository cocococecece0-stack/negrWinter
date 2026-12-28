"""Build the 16 swatches shared by the city kit. No baked lights in colour."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

from decoration import blossom, brocade, clock, river
from sources import ART, SOURCES, restore

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('cache', type=Path)
args = parser.parse_args()
size = 512
Y, X = np.mgrid[0:size, 0:size].astype(np.float32) / size
rng = np.random.default_rng(506)
maps = [Image.new('RGB',(size*4, size*4)) for _ in range(3)]
white = np.ones_like(X)


def pixels(img):
    return np.asarray(img.convert('RGB').resize((size,size), Image.Resampling.LANCZOS), np.float32)/255


def read(name):
    restore(args.cache, name)
    files = list(SOURCES[name]['files'])
    return [pixels(Image.open(args.cache / name / f)) for f in files]


def grey(color):
    return color @ np.array([.30,.58,.12],np.float32)


def grain(color, power):
    luma = grey(color)
    return (1+power*(luma/np.maximum(np.mean(luma),.001)-1)).clip(.49,1.58)[:,:,None]


def xyz(data):
    return data/np.maximum(.001,np.linalg.norm(data,axis=2,keepdims=True))


def detail(norm, strength=1., height=None):
    vector = norm*2-1
    vector[:,:,:2] *= strength
    if height is not None:
        dy, dx = np.gradient(height)
        # Images are top-down. The OpenGL tangent Y axis points up.
        vector[:,:,0] -= dx
        vector[:,:,1] += dy
    return xyz(vector)*.5+.5


def put(index, rgb, normal, ao, rough, metal=0.):
    # 16 px wrap gutters (8 in mobile). MIP gradients come from continuous
    # unwrapped coordinates in the shader, before tile selection.
    orm = np.stack((white*ao,white*rough,white*metal),axis=-1)
    for sheet, part in zip(maps, (rgb,normal,orm)):
        src = Image.fromarray(np.uint8(np.clip(np.rint(part*255),0,255)))
        tile = src.resize((480,480),Image.Resampling.LANCZOS)
        sheet.paste(Image.fromarray(np.pad(np.asarray(tile),((16,16),(16,16),(0,0)),mode='wrap')),
                    ((index%4)*size, (index//4)*size))


# Preserve longitudinal grain and the relative microsurface contrast.
# Pigment lives in linear vertex colour. The diffuse plates modulate it.
def base(i,name,rough,level,power,depth,metal=0.):
    d,n,a = read(name)
    tone = (np.array(level,np.float32)*grain(d,power)).clip(0,1)
    put(i,tone,detail(n,depth),a[:,:,0],rough+(a[:,:,1]-np.mean(a[:,:,1]))*.88,metal)
    return d,n,a


wood,wn,wa = base(0,'rosewood_veneer_02',.39,[.80,.72,.64],2.45,1.85)
base(1,'lacquered_cherry_wood',.285,[.76,.66,.57],1.42,1.9)
base(2,'bamboo_veneer',.55,[.93,.88,.76],4.5,2.)
stone,sn,sa = base(3,'marble_rock_02',.67,[.89,.89,.87],1.08,.58)
mill,mn,ma = base(4,'metal_plate_02',.325,[.95,.94,.92],.72,.59,1.)
paint,pn,pa = base(5,'blue_metal_plate',.36,[.89,.91,.9],.53,.72)
base(6,'brown_leather',.48,[.84,.81,.78],.93,.85)
linen,ln,la = base(7,'rough_linen',.78,[.87,.88,.89],2.6,.85)
wave = np.sin(Y*2*np.pi*22)
ink = pixels(blossom())
put(8, ink*grain(linen,2.)*(.96+.04*wave[:,:,None]), detail(ln,.6,.40*wave),
    la[:,:,0]*.55+.45,la[:,:,1]*.46+.21)
china = pixels(river())
put(9, china*grain(stone,.19), detail(sn,.04), .99,.19+grey(china)*.07)
z = np.load(args.cache/'relief.npy')
h = np.asarray(Image.fromarray(z.astype(np.float32)).resize((size,size)))/.006
relief = pixels(Image.open(args.cache/'lotus_n.png'))
crest = np.clip((h-.17)*2.2,0,1)
put(10, (np.array([.55,.37,.26])+crest[:,:,None]*[.41,.49,.41])*grain(wood,1.25),
    detail(relief,.93),.76+.24*crest,.57-.27*crest,crest)
cloth,cn,ca = read('quatrefoil_jacquard_fabric')
damask = np.clip((ca[:,:,2]-.12)*4.,0,1)
silk_thread = pixels(brocade())[:,:,0]
ground = np.array([.68,.74,.81])+damask[:,:,None]*[.26,.22,.13]
stitch = silk_thread[:,:,None]
put(11, (ground*(1-stitch)+stitch*[.94,.82,.57])*grain(cloth,1.35),
    detail(cn,1.1,.65*silk_thread),ca[:,:,0],ca[:,:,1]-.265*silk_thread,.27*silk_thread)
dial = pixels(clock())
put(12,dial*grain(wood,.2),detail(wn,.12),.99,.29+.11*grey(dial))
# Longitudinal vein and paired secondaries, in leaf-local coordinates.
rib = np.exp(-abs(X-.5)*73)
veins = np.maximum(0,np.cos(2*np.pi*17*(Y+.22*abs(X-.5))))**12
patina = .57+.24*Y+.095*veins+.16*rib+.073*rng.standard_normal(X.shape)
put(13,patina[:,:,None]*[.94,1.,.82],detail(wn,.5,.87*rib+.19*veins),
    .86+.14*Y, .59-.06*veins)
# Plain glaze with the same inclusions as the painted porcelain.
put(14,grain(stone,.28)*[.94,.95,.95],detail(sn,.092),.99,.195+.06*grey(stone))
# Brushed hardware, separate from the cast backing and painted supports.
polish = .045*np.sin(Y*2*np.pi*103)+.035*rng.standard_normal((size,1))
put(15, grain(mill,.47)*[.975,.97,.97],detail(mn,.34,polish),
    ma[:,:,0]*.19+.81,.22+.48*(ma[:,:,1]-.65)+polish,1.)

ART.mkdir(exist_ok=True)
for sheet, kind in zip(maps,('base','normal','orm')):
    for n in (1024,2048):
        src = sheet.resize((n,n), Image.Resampling.LANCZOS)
        if kind=='normal':
            src = Image.fromarray(np.uint8(np.rint((xyz(np.asarray(src,np.float32)/127.5-1)*.5+.5)*255)))
        src.save(ART/f'loom_{kind}_{n}.jpg',quality=96,subsampling=0,optimize=True)
