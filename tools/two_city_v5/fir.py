"""Build four compound sprays from the Poly Haven Fir Tree 01 twig sheet.
Blades are grouped on the existing four 1:2 card UVs. Rotate the normal
vectors as well as their pixels. Extend edge colours under the scissor.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

root = Path(sys.argv[1])
out = Path('assets/two_city_v5')
layers = [Image.open(root/('fir_tree_01_twig_'+k+'.jpg')).convert('RGB')
          for k in ['diff','nor_gl','arm','alpha']]
# Exclude the diagonal wood strip and neighbours touching two lower crops.
mask_wood = ImageDraw.Draw(layers[3])
mask_wood.polygon([(783,894),(1024,644),(1024,1024),(783,1024)],fill=(0,0,0))
mask_wood.polygon([(286,602),(323,640),(394,801),(286,831)],fill=(0,0,0))
# Four complete sprays. Exclude the unwrapped trunk and branch strips.
rect = [(181,36,440,310),(652,32,983,393),(313,416,649,801),(655,448,983,853)]
atlas = np.zeros((1024,1024,10),np.float32)
for i in range(4):
    plane = atlas[:,256*i:256*i+256]
    # Root at bottom centre. Independent secondaries branch along the leader.
    for j,(y,angle,w,h) in enumerate([(979,0,214,468),(859,18,154,371),(775,-21,159,346),(700,25,175,343),
             (607,-22,177,365),(514,11,215,386),(435,-6,209,403)]):
        box = rect[(i+j)%4]
        a = angle*(1 if i%2 else -1)
        parts = [p.crop(box).resize((w,h),Image.Resampling.LANCZOS)
                    .rotate(a,Image.Resampling.BICUBIC,expand=True) for p in layers]
        patch = np.concatenate([np.asarray(p) for p in parts],axis=2).astype(float)[:,:,:10]
        r = np.radians(a)
        c,s = np.cos(r),np.sin(r)
        patch[:,:,3:5] = (patch[:,:,3:5]-127.5) @ np.array([[c,s],[-s,c]]) + 127.5
        patch[:,:,:3] *= (.76+.046*j)*np.array([.84,1.09,1.13])
        x0 = round(128-patch.shape[1]/2-s*h/2)
        y0 = round(y-patch.shape[0]/2-c*h/2)
        x1,y1 = max(5,x0),max(6,y0)
        x2,y2 = min(251,x0+patch.shape[1]),min(1018,y0+patch.shape[0])
        src = patch[y1-y0:y2-y0,x1-x0:x2-x0]
        dst = plane[y1:y2,x1:x2]
        alpha = src[:,:,9:10]/255.
        opacity = alpha+(1.-alpha)*dst[:,:,9:10]/255.
        dst[:,:,:9] += (src[:,:,:9]-dst[:,:,:9])*alpha/np.maximum(opacity,.0001)
        dst[:,:,9:10] = opacity*255
mask = atlas[:,:,9]<30
indices = distance_transform_edt(mask,return_distances=False,return_indices=True)
atlas[mask,:9] = atlas[tuple(indices[:,mask])][:,:9]
a = np.clip(atlas,0,255).astype('uint8')
Image.fromarray(a[:,:,[0,1,2,9]]).save(out/'fir.png')
for k,index in [('nor_gl',3),('arm',6)]:
    Image.fromarray(a[:,:,index:index+3]).save(out/('fir_'+k+'.jpg'),quality=94,subsampling=0)
print('coverage',np.mean(a[:,:,9]>100))
