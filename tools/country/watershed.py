"""Bake 5 m vertical samples and engineering stationing. Metres, +Z south.
python3 tools/country/watershed.py && godot --headless -s tools/country/pack.gd
"""
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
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
# Absolute field coordinates keep every 80-row slab and every LOD continuous.
# Warp drainage first, then cut beds and foundations into the parent landform.
grid=np.random.default_rng(31242).normal(size=(1024,1024))
def field(x,z,scale,k):
    return map_coordinates(grid,[z/scale+17.53*k,x/scale-71.18*k],
                           mode='grid-wrap',order=1,prefilter=False)
def basin(x,z):
    ridge=128*gauss(x,z,6020,2750,1310,3620)+181*gauss(x,z,5890,4300,870,840)+156*gauss(x,z,750,-2860,5030,670)
    g=gauss(x,z,0,7220,2620,1450)
    distance=np.minimum.reduce([x+4950,7050-x,z+2650,9350-z])
    near_sea=smooth(6400,7900,z)
    fault=smooth(4850,5810,x)*smooth(7510,5120,z)
    u=x+field(x,z,251,1)*43+field(x,z,62,2)*11
    v=z+field(x,z,178,3)*32
    spur=field(u,v,103,9)
    hill=field(u,v,211,10)
    ledges=field(u*.93+v*.36,v*.77-u*.24,38,5)
    loose=field(u,v,14,7)
    crags=(np.sin(x/98+np.sin(z/143))+np.cos(z/58-x/103))*.22+np.sin(x/244)*np.cos(z/280)
    y=9+ridge+(14+ridge*.17)*crags+np.cos(z/23+x/41)*1.7+np.sin(z/12-x/17)*.57
    # Long spurs fall into talus fans with groups of harder bedrock strata.
    y+=(hill*6+spur*4.4+ledges*1.7+loose*.46)*(1.-near_sea*.73)
    y+=fault*(13*hill + 17*(.41-abs(spur)) + 5.6*ledges + 1.1*loose)
    y+=smooth(540,0,distance)*(142+17*hill+12*spur)
    y+=smooth(990,180,distance)*(8.*ledges+4.*loose)
    # Avoid the planar ring of mountains along the coast.
    y-=smooth(8100,9160,z)*smooth(1100,400,distance)*135
    y-=42*g+smooth(7210,8770,z)*36
    # Shoreline, meandering outflow, a distributary and a submerged shelf.
    coast=8190+28*spur+8*ledges+210*np.sin(x/421)+100*np.cos(x/166)
    y+=smooth(270,0,np.hypot(x-1040,z-8150))*18
    y-=smooth(-100,330,z-coast)*83
    river=6560+9*spur+5*ledges+90*np.sin(x/680)+32*np.cos(x/180)
    delta=abs(x-240+13*spur+6*ledges+115*np.sin(z/219))
    gorge=abs(x-5810+11*spur+3*ledges-24*np.cos(z/68))
    for d,w,power in [(abs(z-river),128,smooth(5180,3990,x)),(delta,98,smooth(6330,6650,z)),(abs(z-7550),14,smooth(2840,3230,x)*smooth(4310,3760,x)),(gorge,84,smooth(2070,2550,z)*smooth(3620,3150,z))]:
        y=np.minimum(y,y+(-48-y)*smooth(w*2.7,w*.53,d)*power)
    # Melt channels and silt bars below the old crossing.
    branches=abs(x-750+92*np.sin(z/197)+21*spur+8*ledges)
    y-=np.maximum(y+39,0)*smooth(6330,6820,z)*smooth(8170,7720,z)*smooth(131,28,branches)
    y+=near_sea*smooth(-52,-37,y)*smooth(-20,-31,y)*(1.1*ledges+.47*loose)
    # The outer reef is part of the surveyed land (including collision).
    # A string of eroded stacks follows the old fault beyond the lighthouse.
    reef=np.maximum.reduce([gauss(u,v,1760,8590,355,185),gauss(u,v,2090,8650,260,160),
                  gauss(u,v,525,8430,251,125),gauss(u,v,1220,8800,175,118),
                  gauss(u,v,3060,8500,390,205),gauss(u,v,3985,8200,144,183)])
    y+=smooth(.05,.38,reef)*np.maximum(0.,-88+reef*124+smooth(.04,.55,reef)*(7*hill+6*spur+3*ledges+1.6*loose)-y)
    # Coalescing headlands, not a circular pedestal under the watch tower.
    granite=np.maximum(gauss(x,z,1141,8199,71,44),gauss(x,z,981,8252,44,63))
    y+=smooth(.05,.23,granite)*np.maximum(0.,-58.+granite*51.+granite*(4*ledges+2.5*loose)-y)
    # Fractured scarps. The ravine does not follow a single smooth V profile.
    lip=smooth(250,124,gorge)*smooth(44,84,gorge)*smooth(2000,2630,z)*smooth(3650,3100,z)
    bedding=y+u*.079-v*.007+ledges*1.97
    y+=lip*(13*ledges+11*spur+2.6*loose)
    y+=fault*(smooth(.3,.71,np.mod(bedding,17.)/17.)-np.mod(bedding,17.)/17.)*9.
    fade=np.ones_like(y)
    for a,b,c,d,h,r in [(-3050,-2050,5050,6050,0,505),(-3650,7050,-1550,9150,-32,315),(3250,7200,3750,7900,-32,305),(5950,2900,6300,3150,68,175)]:
        dist=np.hypot(np.maximum(0,np.maximum(a-x,x-c)),np.maximum(0,np.maximum(b-z,z-d)))
        # Preserve each urban boundary exactly, vary the *outer* transition.
        # A wooded apron and outwash replace the uniform flat buffer.
        reach_scale=np.clip(1.+.18*hill+.09*spur,.51,1.38)
        y=h+(y-h)*smooth(0,r*reach_scale,dist)
        fade=np.minimum(fade,smooth(4,48,dist))
    for a,b,h in [(-1210,6250,-6),(1040,8180,-23),(5970,4090,218),(180,7160,-31),(5730,2620,7),(-1630,6970,-21),(4260,7860,-22)]:
        # Limit the construction cut to the building pad. The inherited
        # fixed-radius blend produced a perfectly circular, near-vertical
        # 110 m wall at the receiver. Spread uphill cuts along strike and
        # keep fingers of rock between the apron and the natural ridge.
        reach=np.hypot(x-a,z-b)
        if a==5970:
            extent=169.+np.minimum(100.,abs(y-h)*.74)+spur*13.
            amount=smooth(extent,42.,reach)
            shelf=smooth(43,104,reach)*smooth(extent,108,reach)
            y+=(h-y)*amount+shelf*(7.*ledges+5.*spur+2.1*loose)
        else:
            y+=(h-y)*smooth(116,50,reach)
    # Keep landing pads level under the authored footprints, break up the
    # old 100 m diameter clear-cut plateaus with drift banks and dry gullies.
    earth=loose*.29+ledges*.72+spur*1.03
    terrain_weight=fade
    foundations=[(-1234,6232),(-1209,6228),(-1187,6244),(-1202,6274),(-1231,6270),
                 (1059,8180),(1032,8197),(5990,4090),(5967,4075),(5746,2636)]
    for fx,fz in foundations:
        terrain_weight=np.minimum(terrain_weight,smooth(8,17,np.hypot(x-fx,z-fz)))
    y+=earth*terrain_weight*(1+fault*.56)*smooth(-35,-20,y)
    # Paired windbreaks frame the last junction. The original threshold
    # and through line remain open, with wind-scoured drifts on the lee side.
    y+=terrain_weight*(gauss(x,z,-1171,6282,14,47)*3.9+gauss(x,z,-1260,6227,45,11)*3.3)
    y+=terrain_weight*gauss(x,z,1047,8192,105,73)*(ledges*1.49+loose*.53)
    # Drowned terrace. Keep the spur dry, with two submerged lanes and
    # a disused approach opposite the west bank.
    flood=np.hypot((x-176)*.82,z-7196)
    y+=(-35.2-y)*smooth(100,41,flood)
    # Discontinuous silt shelves, islands and shallow channels around the
    # flooded lots. Retain the dock footings and the existing drivable spur.
    delta_weight=smooth(213.,72.,flood)
    berm=abs(x-175.+6*spur+4*ledges)
    toe=-33.68+1.32*ledges+.54*loose+.78*spur+.45*hill
    y+=(np.maximum(y,toe)-y)*delta_weight*smooth(13,29,berm)*smooth(110,66,berm)
    for a,b in [(148,7180),(144,7158),(214,7164),(222,7194),(131,7217)]:
        y+=(np.minimum(y,-35.)-y)*smooth(11,5,np.hypot(x-a,z-b))
    # Break the tops of the bench cuts into local buttresses and gullies.
    # Keep a service yard at each foundation, and the entire trail profile.
    for a,b,rx,rz,depth in [(6000,4042,69,24,16),(5913,4094,33,67,19),
                            (5788,2590,38,76,27),(5695,2686,31,65,18),
                            (1101,8163,22,54,6),(-1162,6207,39,23,6)]:
        buttress=gauss(x,z,a,b,rx,rz)
        cut=.55+.23*spur+.31*ledges+.11*loose
        y+=depth*buttress*cut*terrain_weight*smooth(20.,43.,np.hypot(x-6003,z-4071))*smooth(13.,36.,np.hypot(x-5767,z-2622))*smooth(19.,37.,np.hypot(x-1077,z-8169))*smooth(15.,34.,np.hypot(x+1191,z-6220))
    # Grade shoulders along track, leave rivers and the gorge below viaducts.
    ds,ix=tree.query(np.c_[x.ravel(),z.ravel()],distance_upper_bound=112,workers=3)
    near=ix<len(beds)
    ids=ix[near]
    t=beds[ids]; ramp=(1-t[:,3])*smooth(71,t[:,4]*.5+8,ds[near])
    deck=t[:,1]+(x.ravel()[near]-t[:,0])*t[:,5]+(z.ravel()[near]-t[:,2])*t[:,6]
    # Irregular cuts outside a stable central formation. The first several
    # metres beyond each shoulder drain into a shallow side swale.
    distance=ds[near]-t[:,4]*.5
    wash=np.exp(-((distance-5.8)/2.45)**2)*smooth(1.2,5.,distance)*.46
    spoil=earth.ravel()[near]*smooth(4,21,distance)*(.38+.41*fault.ravel()[near])
    verge=(spoil-wash)*terrain_weight.ravel()[near]
    # Split the compacted bank into a firm crown, eroded toe and damp
    # ditch. Do not run a constant-height ruler down either verge.
    toe=smooth(4.,11.,distance)*smooth(20.,12.,distance)*(.31+.21*spur.ravel()[near])
    verge+=toe*terrain_weight.ravel()[near]
    y.flat[near]=y.ravel()[near]*(1-ramp)+(deck-.24+verge)*ramp
    # The wide 71 m road embankment used to backfill the drowned
    # houses and close the inlets. Keep the centre formation and the
    # pedestrian landing at its end, narrow only this local causeway.
    at_delta=flood.ravel()[near]
    if np.any(at_delta<126):
        bank_width=6.9+1.52*ledges.ravel()[near]+.9*loose.ravel()[near]
        creek=smooth(bank_width,bank_width+9.,ds[near])*smooth(126.,60.,at_delta)
        bed=-33.97+.59*ledges.ravel()[near]+.48*spur.ravel()[near]
        y.flat[near]+=creek*np.minimum(0.,bed-y.ravel()[near])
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
        heights=basin(x,z)
        assert heights.min()>-256 and heights.max()<1382
        f.write(np.round((heights+256)*40).astype('<u2').tobytes())


# Shared 10 m ecology channels sampled by terrain, planting and the map.
# Snow transport, drainage and canopy permit use the SAME triangulated relief.
h=np.fromfile(D/'height.tmp','<u2').reshape(2401,2401)[::2,::2].astype(float)*.025-256
x,z=np.meshgrid(np.arange(-4950,7051,10.),np.arange(-2650,9351,10.))
dz,dx=np.gradient(h,10.)
slope=np.hypot(dx,dz)
hollow=np.clip((gaussian_filter(h,2.4)-h)*.38,-1,1)
broad=field(x,z,132,16)
fine=field(x,z,39,17)
patch=field(x,z,18,18)
mist=smooth(6950,7640,z+125*broad)*smooth(-2100,1650,x)
salt=smooth(-26,-32.58,h)
alpine=smooth(4600,5880,x)
wet=np.clip(.24+.37*mist+.46*salt+.15*broad+.13*fine+.17*hollow-.21*slope,0,1)
frost=smooth(7390,6360,z-2*h+133*broad+47*fine)
frost*=1-alpine*.34
frost=np.clip(frost+.23*hollow+.18*dx+.16*fine+.09*patch-.16*salt,0,1)
frost*=smooth(1.5,.4,slope)
# Keep open grassland and occasional stands of pines on the west coast.
grove=.46+.29*broad+.29*fine+.19*patch+.09*wet-.32*alpine-.18*mist
grove=np.clip(grove,0,1)*smooth(1.02,.32,slope)*smooth(-32.5,-30.3,h)*smooth(299,226,h)
occ=np.clip(.09+.32*hollow+.14*slope,0,1)
out=np.stack((frost,wet,grove,occ),axis=-1)
(np.rint(out*63)*4).astype('u1').tofile(D/'ecology.tmp')

# Tide is -32.68. Retain a 2.32 m dry buffer to interpolate shoals.
bed=np.fromfile(D/'height.tmp','<u2').astype(np.float32)*.025-256.
np.clip(np.rint((-30.-bed)*12.),0,255).astype('u1').tofile(D/'seabed.tmp')

# Every point below tide votes for its 50 m patch, shared edges included.
# Dilate one cell so waves also cover coarser LOD shore interpolation.
from scipy.ndimage import maximum_filter
submerged=(bed.reshape(2401,2401)<-32.42)
shore_map=maximum_filter(submerged,size=31)[5::10,5::10]
shore_map.astype('u1').tofile(D/'water.tmp')
