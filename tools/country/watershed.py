"""Bake 5 m vertical samples and engineering stationing. Metres, +Z south.
python3 tools/country/watershed.py && godot --headless -s tools/country/pack.gd
"""
import numpy as np
from scipy.interpolate import CubicHermiteSpline
from scipy.spatial import cKDTree
import json
from pathlib import Path
D=Path('tools/country')
# Width is full formation. Control points are easting, north-to-south, grade.
lines=[
('М-1 · Солёный мост',14,[(-2000,6050,0),(-2000,6110,-1),(-1900,6270,-5),(-1870,6420,-7),(-1870,6710,-12),(-1995,6930,-29),(-2000,7050,-32)]),
('М-2 · Волчий Клык',14,[(5050,3000,0),(5130,3000,3),(5270,2940,17),(5380,2820,31),(5520,2820,42),(5650,2940,55),(5760,3020,64),(5950,3020,68)]),
('Р-3 · Дельта',12,[(-1550,7700,-32),(-1460,7700,-30),(-1180,7580,-17),(-700,7370,-15),(-230,7460,-21),(340,7620,-24),(880,7490,-17),(1320,7440,-16),(1890,7660,-22),(2520,7780,-18),(2920,7730,-19),(3160,7650,-30),(3250,7650,-32)]),
('Р-3 · Перевал',12,[(3750,7650,-32),(3840,7650,-30),(4340,7560,-13),(4940,7110,6),(5410,6790,24),(5600,6260,53),(5440,5740,77),(5390,5140,109),(5610,4790,126),(5900,4560,147),(5900,4380,161),(5480,4160,181),(5430,3960,173),(5600,3700,144),(5490,3350,106),(5520,2820,42)]),
('М-1 · Восточная ветвь',12,[(3500,6050,0),(3500,6120,-1),(3600,6330,-6),(3560,6630,-10),(3500,6860,-17),(3500,7090,-29),(3500,7200,-32)]),
('Волчий Клык · настил',5,[(5950,3020,68),(5982,3020,68)]),
('Берег маяка',6,[(880,7490,-17),(970,7780,-17),(970,7960,-20),(1040,8180,-23)]),
('Старый разъезд',6,[(-1900,6270,-5),(-1510,6280,-4),(-1210,6250,-6)]),
('Радиостанция',5,[(5900,4380,161),(6100,4340,186),(6080,4160,207),(5970,4090,218)]),
('Старая переправа',5,[(340,7620,-24),(250,7440,-28),(180,7160,-31)]),
('Тропа каменотёсов',3,[(5760,3020,64),(5770,2870,46),(5820,2740,24),(5730,2620,7)]),
('ЖД · Приморская',5,[(-2300,6050,0),(-2300,6200,-3),(-2340,6700,-12),(-2300,6890,-17),(-2080,6980,-20),(-1630,6970,-21),(-960,7050,-19),(170,6810,-15),(970,6730,-13),(2600,6900,-16),(3100,7050,-24),(3260,7190,-31)]),
('ЖД · Верхняя',5,[(5050,2600,0),(5320,2600,6),(5550,2480,12),(5870,2400,19),(6270,2500,27),(6500,3000,40),(6480,4320,49),(6210,5420,34),(6030,6660,12),(5500,7170,0),(4900,7610,-12),(4260,7860,-22),(3770,7820,-31)])]
# Densely sample a common centreline. The collision strip, cartography,
# verge exclusions and routing reuse exactly these same stations.
beds=[]; network=[]
for j,(name,width,control) in enumerate(lines):
    p=np.array(control,float)[:,[0,2,1]]
    dist=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p[:,[0,2]],axis=0),axis=1))]
    v=np.gradient(p,dist,axis=0)
    v[[0,-1],1]=0
    f=CubicHermiteSpline(dist,p,v)
    t=np.r_[np.arange(0,dist[-1],5),dist[-1]]
    pts=f(t)
    x,h,z=pts.T
    bridge= ((j in (0,4,11)) & (z>6310)&(z<6820)) | ((j==1)&(x>5670)&(x<5920)) | (j==5) | ((j==2)&(x>-80)&(x<240)) | ((j==11)&(x>-460)&(x<620))
    bridge |= (j==11)&(x>-2050)&(x<-1950)
    network.append([name,width,np.c_[pts.round(3),bridge.astype(int)].tolist()])
    tangent=np.gradient(pts,t,axis=0)
    gradient=tangent[:,[0,2]]*tangent[:,1:2]/np.maximum(.0001,np.sum(tangent[:,[0,2]]**2,axis=1)[:,None])
    beds.append(np.c_[pts,bridge,np.full(len(x),width),gradient])
beds=np.concatenate(beds)
tree=cKDTree(beds[:,[0,2]])
roads=beds[:sum(len(row[2]) for row in network[:11])]
paving=cKDTree(roads[:,[0,2]])
(D/'network.tmp').write_text(json.dumps(network,ensure_ascii=False))
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)
def gauss(x,z,a,b,w,d): return np.exp(-((x-a)/w)**2-((z-b)/d)**2)
def basin(x,z):
    ridge=128*gauss(x,z,6020,2750,1310,3620)+181*gauss(x,z,5890,4300,870,840)+156*gauss(x,z,750,-2860,5030,670)
    g=gauss(x,z,0,7220,2620,1450)
    distance=np.minimum.reduce([x+4950,7050-x,z+2650,9350-z])
    crags=(np.sin(x/98+np.sin(z/143))+np.cos(z/58-x/103))*.22+np.sin(x/244)*np.cos(z/280)
    y=9+ridge+(14+ridge*.17)*crags+np.cos(z/23+x/41)*1.7+np.sin(z/12-x/17)*.57
    y+=smooth(550,0,distance)*159
    y-=42*g+smooth(7210,8770,z)*36
    # Shoreline, meandering outflow, a distributary and a submerged shelf.
    coast=8190+210*np.sin(x/421)+100*np.cos(x/166)
    y+=smooth(270,0,np.hypot(x-1040,z-8150))*18
    y-=smooth(-100,330,z-coast)*83
    river=6560+90*np.sin(x/680)+32*np.cos(x/180)
    delta=abs(x-240+115*np.sin(z/219))
    gorge=abs(x-5810-24*np.cos(z/68))
    for d,w,power in [(abs(z-river),128,smooth(5180,3990,x)),(delta,98,smooth(6330,6650,z)),(abs(z-7550),14,smooth(2840,3230,x)*smooth(4310,3760,x)),(gorge,84,smooth(2070,2550,z)*smooth(3620,3150,z))]:
        y=np.minimum(y,y+(-48-y)*smooth(w*2.7,w*.53,d)*power)
    for a,b,c,d,h,r in [(-3050,-2050,5050,6050,0,505),(-3650,7050,-1550,9150,-32,315),(3250,7200,3750,7900,-32,305),(5950,2900,6300,3150,68,175)]:
        dist=np.hypot(np.maximum(0,np.maximum(a-x,x-c)),np.maximum(0,np.maximum(b-z,z-d)))
        y=h+(y-h)*smooth(0,r,dist)
    for a,b,h in [(-1210,6250,-6),(1040,8180,-23),(5970,4090,218),(180,7160,-31),(5730,2620,7),(-1630,6970,-21),(4260,7860,-22)]:
        y+=(h-y)*smooth(116,50,np.hypot(x-a,z-b))
    # Drowned terrace. Keep the spur dry, with two submerged lanes and
    # a disused approach opposite the west bank.
    flood=np.hypot((x-176)*.82,z-7196)
    y+=(-35.2-y)*smooth(100,41,flood)
    # Grade shoulders along track, leave rivers and the gorge below viaducts.
    ds,ix=tree.query(np.c_[x.ravel(),z.ravel()],distance_upper_bound=112,workers=3)
    near=ix<len(beds)
    ids=ix[near]
    t=beds[ids]; ramp=(1-t[:,3])*smooth(71,t[:,4]*.5+8,ds[near])
    deck=t[:,1]+(x.ravel()[near]-t[:,0])*t[:,5]+(z.ravel()[near]-t[:,2])*t[:,6]
    y.flat[near]=y.ravel()[near]*(1-ramp)+(deck-.24)*ramp
    # Cut through ridge shoulders underneath the deck. The rail overpass
    # must not bring its formation or an abutment through the car lane.
    qs=np.c_[x.ravel()[near],z.ravel()[near]]
    dist,rid=paving.query(qs,workers=2)
    r=roads[rid]
    crown=r[:,1]+(qs[:,0]-r[:,0])*r[:,5]+(qs[:,1]-r[:,2])*r[:,6]
    amount=smooth(39,r[:,4]*.5+9,dist)
    y.flat[near]-=np.maximum(0,y.ravel()[near]-crown+.21)*amount
    return y
with (D/'height.tmp').open('wb') as f:
    for j in range(0,2401,80):
        x,z=np.meshgrid(np.arange(-4950,7051,5.),np.arange(-2650+j*5,min(9351,-2650+(j+80)*5),5.))
        f.write(np.round((basin(x,z)+256)*40).astype('<u2').tobytes())
