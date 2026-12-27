"""Assert the actual embedded image dimensions, rig and animation of demo GLBs."""
import json,struct,sys
from pathlib import Path
base=Path(sys.argv[1])
for profile,limit in (("mobile",1024),("mobile_far",512),("pc",4096)):
    raw=(base/(profile+".glb")).read_bytes()
    magic,version,length=struct.unpack_from("<4sII",raw)
    assert magic==b"glTF" and version==2 and length==len(raw)
    n,t=struct.unpack_from("<II",raw,12); assert t==0x4e4f534a
    j=json.loads(raw[20:20+n])
    blen,btype=struct.unpack_from("<II",raw,20+n);assert btype==0x004e4942
    binary=raw[28+n:28+n+blen]
    dims={}
    assert len(j.get("skins",[]))>=1 and len(j.get("animations",[]))>=1
    for im in j.get("images",[]):
        assert "uri" not in im, "expected embedded images"
        view=j["bufferViews"][im["bufferView"]]
        data=binary[view.get("byteOffset",0):view.get("byteOffset",0)+view["byteLength"]]
        assert data.startswith(b"\x89PNG\r\n\x1a\n"), "fixture expects PNG"
        dims[im.get("name","image")]=struct.unpack_from(">II",data,16)
    assert len(dims)>=2 and max(max(x) for x in dims.values())<=limit,(profile,dims)
    largest=max(max(x) for x in dims.values())
    assert largest=={"mobile":1024,"mobile_far":512,"pc":2048}[profile],(profile,dims)
    print("GLB_EMBEDDED_TEXTURE_PASS", profile, dims)
