"""Feature-weighted retopology of the licensed cast. Work in the source
bind frame (+Y up, -Z front). No mesh welding across material/UV islands.
"""
from pathlib import Path
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "asset_quality_v4"))
from mesh import Doc, unit, R, S, H, digest

# Jaw, midface, chin projection (mm), bridge, orbital tilt, lip fullness,
# shoulder ease, waist ease and sagittal ease. Order matches the look book.
FITS = {
    "courier": (1.04, 1.02, 2, 1.4, -.35, .55, 1, 1, 1),
    "north12": (.94, 1.045, -1, -2, .45, 1.6, .97, .98, 1.015),
    "gallery": (.91, .984, 2.1, .4, .95, 1.25, .94, .93, .966),
    "dispatch": (1.01, 1.036, .85, 1.1, .2, 1, .99, .958, .98),
    "archive": (.955, 1.004, 2.65, 1.8, -.5, 1.48, .95, .965, 1.01),
    "bakery": (.97, 1.052, -.65, -.9, .7, 1.3, .98, 1.08, 1.08),
    "relay": (1.09, 1.05, 3, 1.8, -.85, .55, 1.075, 1.12, 1.10),
    "broker": (.99, .98, 2, .7, -.6, .71, 1.036, 1.016, .998),
    "barista": (.92, 1.04, -1, .9, .5, 1.1, .946, .97, .99),
    "docks": (1.095, 1.04, 2.6, 1.9, .3, .8, 1.09, 1.075, 1.07),
    "garden": (1.03, 1.03, 0, -.9, -.78, 1.1, .97, 1.086, 1.077),
    "smith": (1.07, .99, 2.8, 2.2, -.85, .55, 1.085, 1.098, 1.105),
    "market": (.98, .984, 1, 1, -.54, 1.3, .975, 1.034, 1.038),
}
LEADS = ("courier", "north12", "gallery", "dispatch", "archive")


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t*t*(3-2*t)


def silhouette(p, name):
    """Continuous fields across every material, eyelid, lash, hair and hat.
    Preserve ears at the hood, mounting bones, soles and grip positions."""
    x, y, z = p.T
    r = abs(x)
    jaw, cheek, chin, bridge, tilt, lip, shoulders, waist, depth = FITS[name]
    o = p.copy()
    shell = smooth(.73, .97, y)*smooth(1.53, 1.33, y)
    # Leave arm reach unchanged. Taper back before the elbow.
    o[:, 0] *= 1 + shell*smooth(.30, .187, r)*(
        waist-1 + (shoulders-waist)*smooth(1.12, 1.35, y))
    o[:, 2] *= 1 + shell*(depth-1)*smooth(.29, .17, r)
    face = smooth(1.47, 1.53, y)*smooth(1.707, 1.663, y)*smooth(-.018, -.088, z)*smooth(.094, .068, r)
    def soft(cx, cy, width, height):
        return face*np.exp(-((r-cx)/width)**2-((y-cy)/height)**2)
    malar = soft(.047, 1.599, .029, .019)
    mandible = soft(.042, 1.542, .04, .028)
    o[:, 0] += x*((cheek-1)*malar + (jaw-1)*mandible)
    o[:, 2] -= .001*(chin*soft(.0, 1.523, .023, .016)
                     + bridge*soft(.0, 1.602, .013, .026)
                     + 1.65*malar - 1.15*soft(.052, 1.565, .017, .017))
    # Move the socket and eyelid together. The commissures lift independently.
    o[:, 1] += .001*(tilt*soft(.046, 1.633, .014, .016)
                      + .7*soft(.027, 1.556, .006, .005)*np.sign(x))
    o[:, 2] -= .001*lip*(soft(0, 1.553, .021, .0045)
                        + .71*soft(.006, 1.562, .014, .0035)
                        - .26*soft(0, 1.558, .022, .0017))
    return o


def weights(a, b):
    # Combine by joint *id*, never interpolate bone indices.
    j = np.column_stack([a['JOINTS_0'], b['JOINTS_0']])
    w = np.column_stack([a['WEIGHTS_0'], b['WEIGHTS_0']])*.5
    for i in range(1, 8):
        for k in range(i):
            common = j[:, i] == j[:, k]
            w[common, k] += w[common, i]
            w[common, i] = 0
    order = np.argsort(-w, axis=1, kind='stable')[:, :4]
    keep = np.take_along_axis(w, order, axis=1)
    return np.take_along_axis(j, order, axis=1), keep/keep.sum(1, keepdims=True)


def eyelids(u, v):
    # A zero in the second UV set is an UNUSED channel, not a coordinate.
    # Decode the discontinuous lid/lip domains before interpolation.
    def decode(x):
        return np.where(x[:, 0] <= .001, 0, np.where(x[:, 0] > .5, 2, 1))
    a, b = decode(u), decode(v)
    center = np.column_stack([np.maximum(a, b)*.5-.25, np.full(len(a), .5)])
    r = .5*(np.where((a==0)[:, None], center, u) + np.where((b==0)[:, None], center, v))
    r[(a+b==0) | ((a!=b) & (a*b!=0))] = 0.
    return r


# Split only requested edges, including the neighbouring triangle on its
# other side. Subtriangles have the same winding. 3,4,5 = AB,BC,CA midpoints.
PATTERNS = [
    [[0,1,2]], [[0,3,2],[3,1,2]], [[1,4,0],[4,2,0]],
    [[3,1,4],[0,3,2],[3,4,2]], [[2,5,1],[5,0,1]],
    [[0,3,5],[3,1,2],[3,2,5]], [[2,5,4],[5,0,1],[5,1,4]],
    [[0,3,5],[1,4,3],[2,5,4],[3,4,5]],
]


def refine(attr, tri, hero, pc, cloth_only=False):
    p, n = attr['POSITION'], attr['NORMAL']
    edges, inv = np.unique(np.sort(tri[:, [[0,1],[1,2],[2,0]]].reshape(-1,2), axis=1),
                           axis=0, return_inverse=True)
    start, end = edges.T
    lane = (attr['TEXCOORD_0'][:,0]//2).astype(int)
    same = lane[start] == lane[end]
    l = lane[start]
    e = p[end] - p[start]
    width = np.linalg.norm(e, axis=1)
    x,y,z = ((p[start]+p[end])*.5).T
    head = (l==1) & (y>1.488) & (z<.008) & (abs(x)<.09)
    sharp = np.sum(n[start]*n[end], axis=1)
    # Detail allocation is driven by physical size and curvature. Leave
    # disconnected card edges, eyes, buttons and material splits intact.
    cloth = (l==0) & (width>(.042 if hero else .074)) & (y>.75)
    pick = same & (sharp>-.05) & (cloth | (head & (width>(.0044 if hero else .011))))
    if cloth_only:
        pick = same & (l==3) & (width>.027)
    if pc:
        pick &= (sharp<.945) | (width>.034)
    if not pick.any():
        return attr, tri
    # Protect open boundaries, including UV splits, from T-junctions.
    valence = np.bincount(inv.ravel(), minlength=len(edges))
    pick &= valence==2
    start, end = edges[pick].T
    a = {k:v[start] for k,v in attr.items()}
    b = {k:v[end] for k,v in attr.items()}
    mid = {k:(a[k]+b[k])*.5 for k in attr}
    mid['JOINTS_0'], mid['WEIGHTS_0'] = weights(a,b)
    if 'TEXCOORD_1' in attr:
        mid['TEXCOORD_1'] = eyelids(a['TEXCOORD_1'], b['TEXCOORD_1'])
    mid['NORMAL'] = unit(mid['NORMAL'])
    # Cubic Hermite patches from the donor shading normals, bounded to
    # avoid crossing the eyeball, opposing lip surface or underlying boot.
    d = .125*np.sum(e[pick]*(b['NORMAL']-a['NORMAL']),axis=1)
    bound = np.minimum(.058*width[pick], np.where(head[pick], .00056, .0026))
    mid['POSITION'] += mid['NORMAL']*np.clip(d, -bound, bound)[:,None]
    ids = np.full(len(edges), -1)
    ids[pick] = np.arange(len(start))+len(p)
    idx = ids[inv.reshape(-1,3)]
    code = (idx>=0) @ [1,2,4]
    ref = np.column_stack([tri,idx])
    t = np.vstack([ref[code==i][:, pat].reshape(-1,3) for i,pat in enumerate(PATTERNS)])
    return {k:np.vstack((v,mid[k])) for k,v in attr.items()}, t


def normals(a, t, before):
    def field(p):
        v = np.zeros_like(p)
        u,b,c = p[t].transpose(1,0,2)
        f = np.cross(b-u,c-u)
        for col in t.T:
            np.add.at(v,col,f)
        return unit(v)
    # Preserve the artist's split and smoothed normals, adding only the
    # rotation introduced by the new fitting.
    new = unit(a['NORMAL'] + field(a['POSITION']) - field(before))
    use = np.linalg.norm(new, axis=1)>.99
    a['NORMAL'][use] = new[use]
