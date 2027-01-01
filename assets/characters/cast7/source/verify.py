"""Run in a Git worktree. Check every regenerated primitive against its donor."""
from sculpt import *
from mesh import area

manifest = json.loads((HERE/'geometry.json').read_text())
textures = json.loads((HERE/'skin_sources.json').read_text())
assert manifest['base']==BASE
total = 0
worst = 0
for row in textures['textures'].values():
    for stem,sha in row['outputs'].items():
        assert digest(HERE/'dermis'/(stem+'.png')) == sha
for path,info in manifest['outputs'].items():
    path = Path(path)
    assert digest(path)==info['sha256']
    current = Doc(path)
    with TemporaryDirectory() as tmp:
        source = Path(tmp)/path.name
        source.write_bytes(subprocess.check_output(['git','show',BASE+':'+str(path)]))
        assert digest(source)==info['source']
        previous = Doc(source)
    assert joint_names(current)==joint_names(previous)
    assert previous.g['nodes']==current.g['nodes']
    assert np.array_equal(*[d.read(d.g['skins'][0]['inverseBindMatrices']) for d in (previous,current)])
    assert [m.get('extras') for m in previous.g['meshes']]==[m.get('extras') for m in current.g['meshes']]
    for (node,a,t),(old,b,u) in zip(current.pieces(),previous.pieces(),strict=True):
        assert old==node
        total+=1
        for k,arr in a.items(): assert np.isfinite(arr).all(),(path,k)
        lengths = np.linalg.norm(a['NORMAL'],axis=1)
        assert np.sum(abs(lengths-1.)>.005)<=np.sum(abs(np.linalg.norm(b['NORMAL'],axis=1)-1.)>.005)
        assert t.min()>=0 and t.max()<len(lengths)
        assert np.max(abs(a['WEIGHTS_0'].sum(1)-1))<.002
        assert a['JOINTS_0'].max()<info['joints']
        assert (area(a['POSITION'],t)<1.e-11).sum()<=(area(b['POSITION'],u)<1.e-11).sum(),(path,node)
        if node!='Waterline':
            for k in ('TEXCOORD_0','JOINTS_0','WEIGHTS_0'):
                if k in b:assert np.array_equal(a[k][:len(b[k])],b[k]),(path,node,k)
        if path.stem=='gallery' and node=='PartnerLocks':
            assert np.array_equal(a['POSITION'],b['POSITION'])
    if path.stem in LEADS and path.parent.name!='far':
        _,a,t=next(current.pieces())
        _,b,u=next(previous.pieces())
        for sign in (-1,1):
            v = [aperture(*pair,sign,True)[2].sum()/10. for pair in ((b,u),(a,t))]
            assert v[-1]==0,(path,sign,v)
            visible=aperture(a,t,sign)[2].sum()/10.
            assert 85<visible<220
            print(path.parent.name,path.stem,sign,'cornea_mm2 open',visible,'closed',*v)
print('GEOMETRY_PASS glb',len(manifest['outputs']),'primitives',total,'pages',len(textures['textures']))
