"""Pin immediate inputs. Upstream authors / licences in the linked donor ledgers."""
from mesh import *
from tailor import people
inputs=[]
for root in ['people_v4/mobile','people_v4/pc','human_v3/mobile_far']:
    for index in [16]+list(people):inputs.append(root+'/%02d.glb'%index)
for tier in profiles[:2]:
    inputs += ['human_v3/'+tier+'/palms.glb','transport/road/v3/voyage/'+tier+'.glb']
for folder,pattern in [('human_v3/maps','*.jpg'),('human_v3/maps','*.png'),('interior_world','*.jpg'),('transport/road/fittings','*.glb'),('streets','marble_01*jpg'),('pbr_library','ice*jpg'),('pbr_library','ice*png'),('transport/road','*/liner*.png'),('transport/pacific','liner*.png'),('people_v4','irises.jpg'),('people_v4','sources.json'),('human_v3','*.json')]:
    inputs.extend(str(x.relative_to(R/'assets')) for x in sorted((R/'assets'/folder).glob(pattern)))
(H/'sources.json').write_text(json.dumps({x:digest(R/'assets'/x) for x in inputs},indent=2)+'\n')
