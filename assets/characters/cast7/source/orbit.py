"""Measure the visible cornea through the skinned lids in bind coordinates."""
import numpy as np


def depth(p, t, x, y):
    # Parallel rays from -Z. The near surface can be either eyelid.
    screen = np.full((len(x),len(y)),np.inf)
    a = p[t].astype(float)
    keep = (a[:,:,1].max(1)>y[0]) & (a[:,:,1].min(1)<y[-1]) & (a[:,:,2].max(1)<-.035)
    a = a[keep]
    for i,u in enumerate(x):
        b = a[(a[:,:,0].max(1)>=u)&(a[:,:,0].min(1)<=u)]
        if not len(b):
            continue
        v,e,f = b[:,0],b[:,1]-b[:,0],b[:,2]-b[:,0]
        det = e[:,0]*f[:,1]-e[:,1]*f[:,0]
        det[np.abs(det)<1.e-13] = np.nan
        xx,yy = (u-v[:,0])[:,None], y[None,:]-v[:,1,None]
        left = (xx*f[:,1,None]-yy*f[:,0,None])/det[:,None]
        right = (yy*e[:,0,None]-xx*e[:,1,None])/det[:,None]
        z = v[:,2,None]+e[:,2,None]*left+f[:,2,None]*right
        screen[i] = np.min(np.where((left>=0)&(right>=0)&(left+right<=1),z,np.inf),axis=0)
    return screen


def aperture(a,t,side,blink=False):
    lane = a['TEXCOORD_0'][t[:,0],0]//2
    p = a['POSITION'].copy()
    p[:,0] *= side
    if blink:
        uv = a['TEXCOORD_1']
        mask = (uv[:,0]>.001)&(uv[:,0]<.5)
        p[mask,1:] += (uv[mask]-[.25,.5])/12.
    x = np.arange(11.,50.,.5)*.001
    y = np.arange(1617.,1656.,.2)*.001
    cornea = depth(p,t[lane==4],x,y)
    skin = depth(p,t[lane==1],x,y)
    visible = cornea < skin
    return x,y,visible,skin,cornea
