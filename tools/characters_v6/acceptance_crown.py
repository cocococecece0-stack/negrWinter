"""One-time localized migration from exact Wave6 donor. Does not regenerate
the fitted outfits/attachments or replace the face, rig, texture, or IDs.
The same crown fitting is part of cast.groom for future official builds.
"""
import json, subprocess, numpy as np
from pathlib import Path
from cast import compact_document,round_gallery_crown
from surface import Doc,R,H,S,digest,normals
DONOR='9387434323d5709b11182890187d15b9f692c7cb'
def main():
    manifest_path=H/'cast6.json'
    manifest=json.loads(manifest_path.read_text())
    for tier in ('mobile','pc','far'):
        path=S/'citizens'/tier/'gallery.glb';rel=str(path.relative_to(R))
        d=Doc(path);old_bytes=subprocess.check_output(['git','show',DONOR+':'+rel],cwd=R)
        import hashlib
        assert digest(path)==hashlib.sha256(old_bytes).hexdigest(),('Already fitted or wrong donor',tier)
        node=next(n for n in d.g['nodes'] if n['name']=='PartnerLocks')
        mesh=d.g['meshes'][node['mesh']]
        for part in mesh['primitives']:
            a={k:d.read(i) for k,i in part['attributes'].items()}
            t=d.read(part['indices']).astype(int).reshape(-1,3)
            old=a['POSITION'].copy()
            round_gallery_crown(a['POSITION'])
            normals(a,t,old)
            assert a['POSITION'][:,1].max()>1.765 and a['POSITION'][:,1].max()<1.772,tier
            assert np.array_equal(a['POSITION'][old[:,1]<=1.711],old[old[:,1]<=1.711])
            part.update(d.prim(a,t,part['material']))
        compact_document(d)
        temp=path.with_suffix('.part');d.save(temp);temp.replace(path)
        manifest['outputs'][rel]['sha256']=digest(path)
        print(tier,rel,digest(path),'triangles unchanged')
    manifest_path.write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n')
if __name__=='__main__':main()
