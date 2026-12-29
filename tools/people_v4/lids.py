"""Encode two localized expressions into a single UV channel, in metres.

Each displacement stays on its original loop through Blender's edge collapse.
X selects lids (< .5) or speech. glTF will flip V, decoded in wear.gdshader.
"""
import numpy as np


def encode(mesh, part, data, keep, loops):
    values = np.zeros((len(keep), 2), dtype='f')
    if part == 'face':
        lids, jaw = data['lid'][keep], data['speech'][keep]
        speak = (np.abs(jaw).max(axis=1) > np.abs(lids).max(axis=1))
        values[:] = np.where(speak[:,None], jaw, lids)
    else:
        # Retract the cornea under the lid during full closure. Never add
        # a second lid, overlapping lash cards or a translucent eyeball.
        values[:, 1] = .0028
        speak = np.zeros(len(keep), dtype=bool)
    values *= (12., -12.)
    values[speak] *= .42
    values[:,0] += np.where(speak, .75, .25)
    values[:,1] += .5
    assert values.min() >= 0 and values.max() <= 1
    uv = np.ascontiguousarray(values[loops.ravel()]).ravel()
    mesh.uv_layers.new(name='Expression', do_init=False).data.foreach_set('uv', uv)
    mesh.uv_layers.active_index = 0
