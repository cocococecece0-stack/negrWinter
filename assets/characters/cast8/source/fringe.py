"""A swept parting for Kira. Extra guides live on the existing head skin.
All distances in mm. Keep the accepted foundation cards and their UVs.
"""
import numpy as np
from scipy.interpolate import CubicSpline

# Crown, fringe, side locks. The free ends of a bob curl in opposite
# directions, rather than moving all the ends away from the temples.
GUIDES = [
 (13,[(26,1732,-87),(8,1748,-100),(-17,1746,-111),(-45,1728,-111),(-69,1693,-92),(-82,1657,-56),(-80,1627,-41)]),
 (15,[(33,1715,-110),(19,1729,-127),(-14,1722,-129),(-44,1704,-123),(-69,1672,-103),(-79,1645,-78),(-84,1623,-68)]),
 (11,[(42,1713,-85),(23,1719,-124),(1,1710,-126),(-36,1690,-114),(-57,1670,-105),(-72,1644,-90),(-75,1610,-70)]),
 (5,[(12,1716,-106),(-8,1700,-118),(-35,1684,-112),(-52,1666,-103),(-64,1647,-95),(-67,1618,-78)]),
 (11,[(31,1743,-77),(52,1727,-93),(67,1704,-92),(73,1672,-89),(76,1636,-70),(75,1601,-53),(75,1582,-41)]),
 (7,[(46,1718,-82),(60,1709,-108),(71,1680,-104),(73,1653,-94),(71,1631,-77),(63,1612,-67)]),
 (5,[(-72,1650,-51),(-78,1638,-74),(-81,1605,-68),(-77,1578,-61),(-68,1559,-56)]),
 (9,[(62,1660,-53),(78,1633,-67),(87,1606,-60),(91,1579,-45),(86,1549,-32),(74,1522,-28)]),
 (12,[(47,1702,-103),(59,1680,-107),(68,1652,-95),(75,1628,-81),(78,1607,-60),(76,1591,-47)]),
 (7,[(53,1672,-84),(62,1658,-97),(71,1644,-93),(77,1614,-75),(79,1585,-56),(67,1560,-45)]),
 (10,[(-52,1699,-91),(-70,1680,-101),(-75,1648,-94),(-82,1623,-85),(-84,1590,-65),(-79,1565,-52)]),
 (5,[(-29,1746,-41),(-20,1761,-56),(-4,1766,-60),(23,1760,-51),(50,1741,-43),(64,1704,-35)]),
 (5,[(20,1753,-46),(14,1759,-76),(-9,1760,-79),(-32,1754,-78),(-56,1726,-72),(-61,1690,-51)]),
 (8,[(-73,1687,-3),(-90,1651,-16),(-89,1615,-4),(-97,1563,8),(-94,1532,10),(-83,1513,4)]),
 (8,[(65,1684,-3),(86,1655,-19),(90,1613,-12),(97,1572,0),(93,1542,7),(79,1510,3)]),
]

def sweep(a,t,tier):
    count=10 if tier=="mobile" else 16
    layers=2 if tier=="pc" else 1
    points,tex,norm,tri=[],[],[],[]
    for i,(width,path) in enumerate(GUIDES):
        guide=CubicSpline(np.linspace(0,1,len(path)),path,bc_type="natural")
        for layer in range(layers):
            # Sample narrow paths along the real CC0 fibre pattern in
            # bob02, lower island. Tangent from the spline, no screen billboards.
            u=np.linspace(0,1,count+1)
            p=guide(u)
            out=p-[0,1652,0]
            out[:,1]*=.5
            side=np.cross(guide(u,1),out)
            side/=np.linalg.norm(side,axis=1,keepdims=True)
            n=np.cross(side,guide(u,1))
            n/=np.linalg.norm(n,axis=1,keepdims=True)
            w=((np.sin(u*np.pi)**.68)*(1.-.49*u)+.019)*width*.59
            if layer:
                p=p+side*(.7*width)+n*(2.*np.sin(4*u))[:,None]
                w*=.19
            start=len(points)
            for j in range(count+1):
                for sign in (-1.,1.):
                    points.append(p[j]+side[j]*sign*w[j])
                    normal=n[j]+.15*side[j]*sign
                    norm.append(normal/np.linalg.norm(normal))
                    q=(.17+(i*.057)% .32)+sign*.009
                    tex.append([4.05+.9*(1.+.0175+.965*q)*.25,.25*(.0175+.965*(.43+.25*u[j]))])
                if j:
                    k=start+2*j
                    tri.extend([[k-2,k-1,k],[k-1,k+1,k]])
    # Head-bone assignment follows the exact head attachment of PartnerLocks.
    m=len(points)
    t=np.vstack([t,np.array(tri)+len(a['POSITION'])])
    attrs={'POSITION':np.array(points)/1000.,'NORMAL':norm,'TEXCOORD_0':tex,
           'TEXCOORD_1':np.zeros((m,2)),'JOINTS_0':np.tile([6,0,0,0],(m,1)),
           'WEIGHTS_0':np.tile([1.,0.,0.,0.],(m,1)),'COLOR_0':np.tile([.9,0.,0.,1.],(m,1))}
    for attr,values in a.items():
        a[attr]=np.vstack([values,np.asarray(attrs[attr],dtype=values.dtype)])
    return t
