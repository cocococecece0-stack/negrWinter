"""Repack the selected CC0 glTF textures into one shared PBR sheet per city.
Use a scratch root containing one directory per asset and its original glTF
relative files. The committed manifest pins the inputs and the original URLs.
"""
from pathlib import Path
from PIL import Image, ImageOps
import sys,json,hashlib

here=Path(__file__).resolve().parent
dest=here.parents[1]/'assets/authentic'
groups=[line.split() for line in (here/'selection.txt').read_text().splitlines()]
side=384
def rect(cell,n,i):
    cols=1 if n==1 else 2 if n<=4 else 3
    rows=(n+cols-1)//cols
    w,h=side//cols,side//rows
    return (cell%4*side+i%cols*w+5,cell//4*side+i//cols*h+5,w-10,h-10)

def load_map(d,data,entry,sz,default):
    if not entry:return Image.new('RGB',sz,default)
    src=data['images'][data['textures'][entry['index']]['source']]['uri']
    img=Image.open(d/src).convert('RGB').resize(sz,Image.Resampling.LANCZOS)
    if '_rough' in src:
        return Image.merge('RGB',(Image.new('L',sz,255),img.getchannel('G'),Image.new('L',sz,0)))
    return img

def pad(img):
    # Duplicate edge texels for trilinear filtering across chart boundaries.
    frame=ImageOps.expand(img,5)
    w,h=img.size
    for x,u in [(0,0),(w+5,w-1)]:
        frame.paste(img.crop((u,0,u+1,h)).resize((5,h)),(x,5))
    for y,v in [(0,5),(h+5,h+4)]:
        frame.paste(frame.crop((0,v,w+10,v+1)).resize((w+10,5)),(0,y))
    return frame

def main(src):
    ledger=json.loads((dest/'sources.json').read_text())
    for area,group in enumerate(groups):
        if len(sys.argv)>2 and area!=int(sys.argv[2]):continue
        sheets=[Image.new('RGB',(4*side,4*side),color) for color in [(86,65,49),(128,128,255),(255,177,0)]]
        for cell,key in enumerate(group):
            d=src/key
            for path,(_,digest) in ledger[key]['files'].items():
                assert hashlib.sha256((d/path).read_bytes()).hexdigest()==digest,path
            data=json.loads((d/'model.gltf').read_text())
            for i,m in enumerate(data['materials']):
                p=m['pbrMetallicRoughness']
                x,y,w,h=rect(cell,len(data['materials']),i)
                for j,(entry,default) in enumerate([(p.get('baseColorTexture'),(209,202,184)),
                      (m.get('normalTexture'),(128,128,255)),(p.get('metallicRoughnessTexture'),(255,110,0))]):
                    img=load_map(d,data,entry,(w,h),default)
                    if j==2 and p.get('metallicFactor')==0:img=Image.merge('RGB',(*img.split()[:2],Image.new('L',(w,h),0)))
                    if j==0:img=img.point(lambda v:max(8,min(247,v)))
                    sheets[j].paste(pad(img),(x-5,y-5))
        for name,img in zip(['diff','gl','orm'],sheets):
            img.save(dest/f'{area}_{name}.jpg',quality=94,subsampling=0,optimize=True)
        print('Verified and packed',area,group,flush=True)

if __name__=='__main__':main(Path(sys.argv[1]))
