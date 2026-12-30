# Sections are expressed in metres. +Z projects out of the wall.
from math import hypot


def rail(p, a, b, z, w, d, mat=IRON, bevel=0.):
    x, y = a
    v, u = b
    k = .5*w/hypot(v-x, u-y)
    dx, dy = (y-u)*k, (v-x)*k
    p.prism([(x+dx,y+dy),(v+dx,u+dy),(v-dx,u-dy),(x-dx,y-dy)],
            z-d/2,z+d/2,mat,bevel)


def slice_yz(p, profile, left, right, mat, bevel=0., ao=1.):
    p.solid(*[[(x,y,z) for z,y in profile] for x in (left,right)],mat,bevel,ao)


def course(p, footprint, y, h, mat, bevel=0., ao=1.):
    p.solid(*[[(x,j,z) for x,z in footprint] for j in (y,y+h)],mat,bevel,ao)


def collar(p, x, y, z, r, h, mat, sides=10):
    p.drum(x,y,z,r*.84,r,h*.22,mat,sides)
    p.drum(x,y+h*.22,z,r,r,h*.56,mat,sides)
    p.drum(x,y+h*.78,z,r,r*.84,h*.22,mat,sides)


def hoop(p, x, y, z, outer, inner, depth, mat, n):
    # Continuous annular web in the XY plane. Its centre stays open.
    for j in range(n):
        a, b = j*2*pi/n,(j+1)*2*pi/n
        p.prism([(x+r*cos(t),y+r*sin(t)) for r,t in
                 [(outer,a),(outer,b),(inner,b),(inner,a)]],z-depth/2,z+depth/2,mat)
