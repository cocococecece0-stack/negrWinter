#!/usr/bin/env python3
"""Retarget selected CC0 GLB motion clips to the native Courier.

Run with the two pinned originals; numpy/scipy only needed to regenerate.
No animation is synthesized here. The actual source transforms are resampled
at 30 Hz, mapped from mannequin joint axes into the courier's joint axes,
then serialized as Godot AnimationLibrary resources.
"""
import argparse
import copy
import hashlib
import json
import struct
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp

PACKS = {
    "ual1": ("69591853d817488edaa8fd9bf8fc1d821eaeaf789f8627b3cd23b41c4ed67997",
             {"Idle_Loop":"idle", "Walk_Loop":"walk", "Jog_Fwd_Loop":"jog",
              "Sprint_Loop":"sprint", "Jump_Start":"jump_takeoff",
              "Jump_Loop":"jump_air", "Jump_Land":"jump_land"}),
    "ual2": ("8cee20ab1bc55130092447e810e26df22dd2803eccc54f52137a7d54d7ab88a8",
             {"ClimbUp_1m":"climb"}),
}
# Native pose tracks in exactly the same order as courier_motion.gd.
TARGETS = [
    ("hips","pelvis","", "rest"),
    ("chest","spine_03","hips","rest"),
    ("head","Head","chest","rest"),
    ("thigh_l","thigh_l","hips","leg"),
    ("shin_l","calf_l","thigh_l","leg"),
    ("boot_l","foot_l","shin_l","rest"),
    ("thigh_r","thigh_r","hips","leg"),
    ("shin_r","calf_r","thigh_r","leg"),
    ("boot_r","foot_r","shin_r","rest"),
    ("arm_l","upperarm_l","chest","arm"),
    ("fore_l","lowerarm_l","arm_l","arm"),
    ("arm_r","upperarm_r","chest","arm"),
    ("fore_r","lowerarm_r","arm_r","arm"),
]
TRIMMED_HASHES = {
    "ual1": "4b0f36132791739bd60a0cef9b2a85b3d5d3496df1895dcca164cf949b877ea3",
    "ual2": "810ece86163ff13f60bbb66dd1c08048050f4c9f410caee981e9e0bb3d0ef0ae",
}
C = R.from_euler("y", np.pi)
LEG = R.from_euler("z", np.pi)
ARM = R.from_euler("x", np.pi)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read_glb(path):
    raw = path.read_bytes()
    assert raw[:4] == b"glTF"
    length,typ = struct.unpack_from("<II", raw, 12)
    assert typ == 0x4E4F534A
    j = json.loads(raw[20:20+length])
    n,typ = struct.unpack_from("<II", raw, 20+length)
    assert typ == 0x004E4942
    return j,raw[28+length:28+length+n],sha(raw)


def selected_glb(j,b,names,path):
    """Exact original channel bytes; only unrelated clips/buffers omitted."""
    j=copy.deepcopy(j)
    j["animations"]=[a for a in j["animations"] if a["name"] in names]
    used=set()
    for skin in j.get("skins", []):
        used.add(skin["inverseBindMatrices"])
    for mesh in j["meshes"]:
        for p in mesh["primitives"]:
            used.update(p["attributes"].values())
            if "indices" in p:used.add(p["indices"])
            for target in p.get("targets",[]):used.update(target.values())
    for an in j["animations"]:
        for s in an["samplers"]:used.update((s["input"],s["output"]))
    accesses=sorted(used)
    amap={old:new for new,old in enumerate(accesses)}
    j["accessors"]=[j["accessors"][i] for i in accesses]
    for skin in j.get("skins", []):
        skin["inverseBindMatrices"]=amap[skin["inverseBindMatrices"]]
    for mesh in j["meshes"]:
        for p in mesh["primitives"]:
            p["attributes"]={k:amap[v] for k,v in p["attributes"].items()}
            if "indices" in p:p["indices"]=amap[p["indices"]]
            for ix,target in enumerate(p.get("targets",[])):
                p["targets"][ix]={k:amap[v] for k,v in target.items()}
    for an in j["animations"]:
        for s in an["samplers"]:
            s["input"],s["output"]=amap[s["input"]],amap[s["output"]]
    views=sorted({a["bufferView"] for a in j["accessors"]})
    vmap={old:new for new,old in enumerate(views)}
    packed=bytearray()
    new_views=[]
    for i in views:
        v=j["bufferViews"][i].copy()
        start=v.get("byteOffset",0)
        data=b[start:start+v["byteLength"]]
        packed += b"\0"*((-len(packed))%4)
        v["byteOffset"]=len(packed)
        packed+=data
        new_views.append(v)
    j["bufferViews"]=new_views
    for a in j["accessors"]:a["bufferView"]=vmap[a["bufferView"]]
    packed += b"\0"*((-len(packed))%4)
    j["buffers"]=[{"byteLength":len(packed)}]
    raw=json.dumps(j,separators=(",",":")).encode()
    raw+=b" "*((-len(raw))%4)
    out=struct.pack("<4sII",b"glTF",2,12+8+len(raw)+8+len(packed))
    out+=struct.pack("<II",len(raw),0x4E4F534A)+raw
    out+=struct.pack("<II",len(packed),0x004E4942)+packed
    path.write_bytes(out)
    return sha(out)


class Glb:
    def __init__(self,j,b):
        self.j,self.b=j,b
        self.nodes=j["nodes"]
        self.ids={n["name"]:i for i,n in enumerate(self.nodes)}
        self.parent={kid:i for i,n in enumerate(self.nodes) for kid in n.get("children",[])}
        self.rest=self.globals({})

    def acc(self,i):
        a=self.j["accessors"][i];v=self.j["bufferViews"][a["bufferView"]]
        assert a["componentType"]==5126, f"expected float {i}"
        dim={"SCALAR":1,"VEC3":3,"VEC4":4}[a["type"]]
        offset=v.get("byteOffset",0)+a.get("byteOffset",0)
        return np.ndarray((a["count"],dim),dtype="<f4",buffer=self.b,offset=offset,
                          strides=(v.get("byteStride",dim*4),4)).astype(np.float64)

    def globals(self,values):
        glob={}
        def node(i):
            if i in glob:return glob[i]
            n=self.nodes[i]
            p=np.asarray(values.get((i,"translation"),n.get("translation",[0,0,0])))
            r=R.from_quat(values.get((i,"rotation"),n.get("rotation",[0,0,0,1])))
            if i in self.parent:
                parent_rot,parent_pos=node(self.parent[i])
                p=parent_rot.apply(p)+parent_pos
                r=parent_rot*r
            glob[i]=r,p
            return glob[i]
        for i in self.ids.values():node(i)
        # Source faces +Z (Godot courier points -Z). Convert handedness by
        # a true 180-degree Y rotation, not reflection.
        return {self.nodes[i]["name"]:(C*r,C.apply(p)) for i,(r,p) in glob.items()}

    def frames(self,source):
        anim=next(a for a in self.j["animations"] if a["name"]==source)
        data={}
        for c in anim["channels"]:
            t=c["target"];s=anim["samplers"][c["sampler"]]
            if t["path"] not in ["rotation","translation"]:continue
            x=self.acc(s["input"]).ravel();y=self.acc(s["output"])
            assert s.get("interpolation","LINEAR")=="LINEAR"
            if t["path"]=="rotation":
                interp=Slerp(x,R.from_quat(y)) if len(x)>1 else None
            else:interp=None
            data[(t["node"],t["path"])]=(x,y,interp)
        length=max(x[-1] for x,y,z in data.values())
        times=np.linspace(0,length,int(round(length*30))+1)
        vals={}
        for key,(x,y,f) in data.items():
            if len(x)==1:vals[key]=np.tile(y[0],(len(times),1))
            elif f:vals[key]=f(np.clip(times,x[0],x[-1])).as_quat()
            else:vals[key]=np.stack([np.interp(times,x,y[:,k]) for k in range(y.shape[1])],axis=1)
        frames=[]
        for k,t in enumerate(times):
            frames.append(self.globals({key:v[k] for key,v in vals.items()}))
        return length,times,frames


def retarget(g,source,alias):
    length,times,frames=g.frames(source)
    data={name:[] for name,*_ in TARGETS}
    data["hips_position"]=[]
    rest_pos=g.rest["pelvis"][1]
    for poses in frames:
        globals={}
        for target,src,parent,mode in TARGETS:
            r,p=poses[src]
            if mode=="leg":q=r*LEG
            elif mode=="arm":q=r*ARM
            else:q=r*g.rest[src][0].inv()
            # The target joints here all have an orthogonal identity rest
            # basis. Preserve the source segment axis and twist but express
            # each joint in its *new* parent frame.
            globals[target]=q
            local=globals[parent].inv()*q if parent else q
            val=local.as_quat()
            seq=data[target]
            if seq and np.dot(seq[-1],val)<0:val=-val
            seq.append(val)
        pelvis=poses["pelvis"][1]-rest_pos
        # Root motion stays in game physics. Keep genuine local sway and
        # vertical animation; compress excess pelvis height for the mantle.
        data["hips_position"].append(np.array([np.clip(pelvis[0],-.10,.10),
             .918+np.clip(pelvis[1],-.46,.20 if alias!="climb" else .09),
             np.clip(pelvis[2],-.115,.115)]))
    return length,times,data


def serialize(clips,path):
    lines=['[gd_resource type="AnimationLibrary" format=3]','']
    names=[]
    def floats(a):return ", ".join(f"{v:.7g}" for v in a)
    for alias,source,length,times,data in clips:
        names.append(alias)
        lines+= [f'[sub_resource type="Animation" id="{alias}"]',
                 f'resource_name = "{source}"',
                 f'length = {length:.7f}',
                 f'loop_mode = {int(alias in ("idle","walk","jog","sprint","jump_air"))}']
        for k,(track,values) in enumerate(data.items()):
            position=track=="hips_position"
            lines+= [f'tracks/{k}/type = "{ "position_3d" if position else "rotation_3d"}"',
                     f'tracks/{k}/imported = true',f'tracks/{k}/enabled = true',
                     f'tracks/{k}/path = NodePath("{ "hips" if position else track}")',
                     f'tracks/{k}/interp = 1', f'tracks/{k}/loop_wrap = true']
            keys=np.column_stack([times,np.ones(len(times)),np.asarray(values)]).ravel()
            lines += [f'tracks/{k}/keys = PackedFloat32Array({floats(keys)})']
        lines+= ['']
    lines+= ['[resource]','_data = {',',\n'.join(f'&"{name}": SubResource("{name}")' for name in names),'}','']
    path.write_text("\n".join(lines))


def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("ual1",type=Path)
    ap.add_argument("ual2",type=Path)
    ap.add_argument("--out",type=Path,default=Path("assets/animations"))
    args=ap.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    clips=[]
    manifest={}
    for pack,(digest,names) in PACKS.items():
        inp=getattr(args,pack)
        j,b,h=read_glb(inp)
        # A trimmed input may be reused, but its clip names must exactly
        # match the original selected list. Full inputs are pinned.
        trimmed=h==TRIMMED_HASHES[pack] and set(a["name"] for a in j["animations"])==set(names)
        if h!=digest and not trimmed:raise SystemExit(f"SHA mismatch {pack}: {h}")
        file=args.out/f"{pack}_motion_source.glb"
        derived=selected_glb(j,b,names,file)
        assert derived==TRIMMED_HASHES[pack],f"Non-deterministic source subset: {pack}"
        manifest[pack]={"original_glb_sha256":digest,"selected_glb_sha256":derived,
                        "selected_clips":names}
        g=Glb(j,b)
        for original,alias in names.items():
            length,times,data=retarget(g,original,alias)
            clips.append((alias,original,length,times,data))
            print(pack,alias,len(times),round(length,3))
    output=args.out/"courier_motion.tres"
    serialize(clips,output)
    manifest["retargeted_library_sha256"]=sha(output.read_bytes())
    (args.out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")


if __name__=="__main__":
    main()
