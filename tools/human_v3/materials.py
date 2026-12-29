"""Repack only licensed surface maps. No random textures or baked-in lights.
Run after patterns.py, with the same three paths. All height estimates and
roughness variation come from the actual garment or exposed skin albedo.
"""
from patterns import *
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, maximum_filter

out=DEST/'maps'
out.mkdir(exist_ok=True)
ledger.update(json.loads((TEMP/'sources.json').read_text()))
def open_file(p,sz,mode='RGB'):
    return Image.open(record(p)).convert(mode).resize((sz,sz),Image.Resampling.LANCZOS)

def from_mat(path):
    mat=record(next(path.glob('*.mhmat'))).read_text()
    def key(k):
        result=re.search('^'+k+r'\s+(\S+)',mat,flags=re.M|re.I)
        return path/result[1] if result else None
    return key('diffuseTexture'),key('normalmapTexture'),key('specularmapTexture')

def save(img,name):
    img.save(out/(name+'.jpg'),quality=93,subsampling=0,optimize=True)

def rgb(channels):
    return Image.fromarray(np.clip(np.stack(channels,axis=2),0,255).astype('u1'))

def response(albedo,normal,ao,spec,key,skin=False):
    luma=np.asarray(albedo.convert('L'),float)
    residual=luma-gaussian_filter(luma,2.4)
    if normal is None:
        # Height proxy from local changes in the photographed/painted source.
        dy,dx=np.gradient(gaussian_filter(residual,.72)*(.0035 if skin else .007))
        inv=1/np.sqrt(1+dx*dx+dy*dy)
        normal=rgb([127.5-127.5*dx*inv,127.5+127.5*dy*inv,127.5+127.5*inv])
    save(normal,key+'_gl')
    rough=(137 if skin else 201)-.6*residual
    if spec is not None:rough-=.19*np.asarray(spec,float)
    occlusion=np.asarray(ao,float) if ao is not None else 251+np.minimum(residual*1.5,0)
    save(rgb([occlusion,rough,np.zeros_like(rough)]),key+'_orm')

# Keep the head, neck and hand UV islands used by the clothed meshes only.
for k,name in enumerate(SKINS):
    src,_,_=from_mat(KIT/'skins'/name)
    pic=open_file(src,1024)
    mask=Image.new('L',pic.size,0)
    draw=ImageDraw.Draw(mask)
    for i,spec in enumerate(CAST):
        if spec[4]!=k:continue
        with np.load(TEMP/f'{i}.npz') as arrays:
            for part in ('face','hands'):
                uv=arrays[part+'u'].copy()
                uv[:,:,0]=(uv[:,:,0]-2.05)/.9
                uv[:,:,1]=1-uv[:,:,1]
                for poly in (uv*1024).astype(int):
                    draw.polygon(poly.ravel().tolist(),fill=255)
    mask=Image.fromarray(maximum_filter(np.asarray(mask),size=19))
    clean=Image.new('RGB',pic.size,(122,84,69))
    clean.paste(pic,mask=mask)
    key='skin'+str(k)
    save(clean,key)
    response(clean.resize((512,512),Image.Resampling.LANCZOS),None,None,None,key,True)

for i,cut in enumerate(CUTS):
    path=KIT/'clothes'/cut
    diffuse,normal,spec=from_mat(path)
    ao=next(path.glob('*_ao.png'),None)
    for suffix,sz in [('',1024 if i==0 else 512),('_pc',1024)]:
        if i==0 and suffix:continue
        key='look'+str(i)+suffix
        a=open_file(diffuse,sz)
        save(a,key)
        response(a,open_file(normal,sz) if normal else None,open_file(ao,sz,'L') if ao else None,
                 open_file(spec,sz,'L') if spec else None,key)

atlas=Image.new('RGBA',(1024,1024),(51,42,35,255))
normal=Image.new('RGB',atlas.size,(128,128,255))
for i,name in enumerate(HAIR+SHOES+['eyebrow001','eyebrow002','brown']):
    if i<12:
        p=KIT/('hair' if i<8 else 'clothes')/name
        diffuse,n,_=from_mat(p)
    elif i<14:
        diffuse=KIT/'eyebrows'/name/(name+'.png')
        n=None
    else:
        diffuse=KIT/'eyes/materials/brown_eye.png'
        n=None
    point=(i%4*256+4,i//4*256+4)
    atlas.paste(open_file(diffuse,248,'RGBA'),point)
    if n:normal.paste(open_file(n,248),point)
atlas.save(out/'details.png')
response(atlas,normal,None,None,'details')
(DEST/'provenance.json').write_text(json.dumps({
    "license":"CC0-1.0",
    "base":{"authors":"Data Collection AB, Joel Palmius, Jonas Hauquier, original morphs by Manuel Bastioni",
        "url":"https://raw.githubusercontent.com/makehumancommunity/makehuman/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/",
        "paths":{"base.obj":"3dobjs/base.obj","rig.json":"rigs/default.mhskel","default_weights.mhw":"rigs/default_weights.mhw","*.target":"targets/macrodetails/"}},
    "packs":[{"url":"https://files.makehumancommunity.org/asset_packs/"+key+"/"+key+"_cc0.zip",
        "catalog":"https://static.makehumancommunity.org/assets/assetpacks/"+key+".html",
        "sha256":sha,"author":author,"selection":parts} for key,author,parts,sha in [
        ('makehuman_system_assets','MakeHuman system artists, Data Collection AB, Joel Palmius, Jonas Hauquier',
         'All indexed subdirectories except the two following patterns','b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107'),
        ('suits01','Margaret Toigo','clothes/toigo_*','2b1d8676f3863b188e9eea98c1d8f234543d54c440e791d92b819f8ee1861f19'),
        ('hats01','AEthelraed_Unraed','clothes/aethelraed_unraed_cloche_hat','97b70d7bd90e74ee87a49faeb7c4a1b2762b311902974db575851daaae05b50e')]],
    "source_sha256":dict(sorted(ledger.items()))},indent=2)+'\n')
