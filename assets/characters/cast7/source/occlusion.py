"""Bake local hemisphere visibility on the actual fitted mesh. Blender 5.3."""
from mathutils.bvhtree import BVHTree
from mathutils import Vector
import math
import numpy as np
from pathlib import Path
import sys

N = 24
hemisphere = []
for k in range(N):
    a = k*2.39996322973
    r = math.sqrt((k+.5)/N)
    hemisphere.append(Vector((r*math.sin(a),r*math.cos(a),math.sqrt(1-r*r))))
for path in sorted(Path(sys.argv[-1]).glob('*.bake.npz')):
    data = np.load(path)
    p,n,t = data['p'],data['n'],data['t']
    tree = BVHTree.FromPolygons(p.tolist(), t.tolist(), all_triangles=True)
    ao = np.ones(len(p),np.float32)
    for i in np.where(data['use'])[0]:
        direction = Vector(n[i]).normalized()
        if direction.length<.9:
            continue
        basis = direction.to_track_quat('Z','Y')
        origin = Vector(p[i])+direction*.00054
        limit = .027 if p[i,1]>1.485 else .048
        blocked = 0.
        for ray in hemisphere:
            distance = tree.ray_cast(origin,basis@ray,limit)[-1]
            if distance is not None:
                blocked += (1.-distance/limit)
        ao[i] = 1.-blocked/N
    np.save(path.with_suffix('.npy'),ao)
