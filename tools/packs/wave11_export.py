"""Inspect or split Godot 4.7.2 --export-pack results, never build an application.

Only the installed base contains remaps, UIDs, code and the required-set marker.
The cold and warm lanes operate on the same fully audited monolithic export.
"""
import argparse
import collections
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import sys
import tempfile

import district_lane as lane

sys.path.insert(0, str(lane.ROOT/"tools/release"))
from package import check_pack, require

MARKER = "native/core/packs/required.cities"
BOOT = {"project.binary", "native/core/boot/BootShell.tscn.remap", "native/core/packs/launcher.gdc",
        "assets/noctis/castle_wall_slates_arm_1k.jpg.import", "assets/transport/door.ogg.import",
        "assets/transport/service_mobile.glb.import"}
ENTRY = struct.Struct("<QQ16sI")
HEADER = struct.Struct("<4sIIIIIQQ")
PATH = re.compile(rb'(?m)^path(?:\.[a-z0-9]+)?="res://([^"\n]+)"')


def sha(file):
    with file.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def index(file):
    items = {}
    with file.open("rb") as f:
        *header, base, directory = HEADER.unpack(f.read(HEADER.size))
        require(header == [b"GDPC",4,4,7,2,2] and 104 <= base <= 4096, "PCK layout")
        f.seek(directory)
        count, = struct.unpack("<I", f.read(4))
        require(0 < count < 200000, "index count")
        for _ in range(count):
            length, = struct.unpack("<I", f.read(4))
            require(0 < length <= 8192, "entry path")
            name = f.read(length).rstrip(b"\0").decode()
            offset, size, checksum, flags = ENTRY.unpack(f.read(ENTRY.size))
            require(name not in items and not flags and size <= 128*1024**2 and
                    base+offset+size <= directory, "bad entry "+name)
            items[name] = base+offset, size, checksum
        require(not f.read(1), "unexpected trailer")
    return items


def read(f, entry):
    offset, length, digest = entry
    f.seek(offset)
    data = f.read(length)
    require(len(data)==length and hashlib.md5(data, usedforsecurity=False).digest()==digest, "PCK entry")
    return data


def inventory(file, items):
    raw = collections.Counter()
    duplicates = collections.defaultdict(list)
    with file.open("rb") as f:
        for name, record in items.items():
            raw[Path(name).suffix] += record[1]
            duplicates[hashlib.sha256(read(f, record)).hexdigest()].append(name)
    return dict(bytes=file.stat().st_size, sha256=sha(file), count=len(items), by_extension=raw,
                largest=sorted(((r[1], n) for n,r in items.items()),reverse=True)[:50],
                duplicates={k:v for k,v in duplicates.items() if len(v)>1},
                raw_media=[n for n in items if n.lower().endswith((".mp4",".wav",".mp3"))])


def write_base(source, output, items, replace, omit):
    # Preserve the v4 user header, 16-byte alignment and each untouched payload.
    rows = []
    with source.open("rb") as src, output.open("xb") as dest:
        base = HEADER.unpack(src.read(HEADER.size))[-2]
        src.seek(0)
        dest.write(src.read(base))
        for name in [*items, MARKER]:
            if name in omit:
                continue
            data = replace[name] if name in replace else read(src,items[name])
            encoded = name.encode()
            encoded += b"\0"*(-len(encoded)%4)
            rows.append(struct.pack("<I",len(encoded))+encoded+ENTRY.pack(
                dest.tell()-base,len(data),hashlib.md5(data,usedforsecurity=False).digest(),0))
            dest.write(data)
            dest.write(b"\0"*(-dest.tell()%16))
        directory = dest.tell()
        dest.write(struct.pack("<I", len(rows)))
        dest.writelines(rows)
        dest.seek(32)
        dest.write(struct.pack("<Q",directory))
        dest.flush()
        os.fsync(dest.fileno())


def reviewed_blobs(folder, profile):
    extra,_ = lane.reviewed_cities()
    roads,_ = lane.surfaces()
    expected = set(lane.SOURCES+extra+roads)
    groups = lane.review()["cities"]
    approved = {name:(group,Path(name).stem+".ctex") for group,names in groups.items() for name in names}
    approved.update({name:("corridors",Path(name).stem.lower()+".ctex") for name in roads})
    approved.update(dict(zip(lane.SOURCES,[("core_shared","door.ogg"),("city_morozov","service.glb"),
                                           ("city_morozov","snow.ctex"),("city_morozov","relief.ctex")],strict=True)))
    evidence = json.loads((folder/"inputs.json").read_text())
    payload = json.loads((folder/"payload.json").read_text())
    target = ("ios","mobile","astc") if profile=="astc" else ("pc","forward_plus","desktop")
    require(payload["schema_version"]==6 and
            (payload["platform"],payload["renderer"],payload["texture"])==target and
            payload["engine"]=="ed1daf0bf001b61586d9930840f2f1394092c079" and
            payload["game_version"]=="1.0-rc.1" and payload["min_build"]==payload["max_build"]==1,
            "incompatible bake")
    require(len(payload["packs"])==6 and set(evidence)=={"core_shared","city_morozov","corridors",
            *lane.review()["cities"]}, "pack set")
    found = {}
    sizes = {}
    for row in payload["packs"]:
        group = row["id"]
        require(row["depends_on"]==([] if group=="core_shared" else ["core_shared"])
                and row["required_for"]==[group] and row["kind"]=="pck", "bundle dependencies")
        require(group not in sizes and row["policy"]=="data_only" and row["version"]==1 and
                re.fullmatch("[a-f0-9]{64}",row["sha256"]) and
                row["path"]==f'packs/{group}/1/{row["sha256"]}.pck', "bundle identity")
        pack = folder/row["path"]
        inputs = evidence[group]["inputs"]
        require(pack.resolve().is_relative_to(folder) and sha(pack)==row["sha256"]==evidence[group]["sha256"]
                and pack.stat().st_size==row["bytes"], "bundle checksum")
        sizes[group] = pack.stat().st_size
        entries = index(pack)
        require({"res://"+n for n in entries}==set(inputs), "archive membership")
        with pack.open("rb") as f:
            for uri, info in inputs.items():
                source = info["source"].removeprefix("res://")
                require(source in expected and source not in found and
                        sha(lane.ROOT/source)==info["source_hash"] and
                        sha(lane.ROOT/(source+".import"))==info["settings"], "unreviewed source "+source)
                require(approved[source][0]==group and uri=="res://media/"+group+"/"+approved[source][1] and
                        hashlib.sha256(read(f,entries[uri[6:]])).hexdigest()==info["hash"],"media digest")
                found[source] = (uri,info)
    require(set(found)==expected, "incomplete source coverage")
    return found,sizes,{row["id"]:row["sha256"] for row in payload["packs"]}


def split(source, items, folder, profile, destination):
    require(MARKER not in items and "native/core/packs/city_media.gdc" in items, "unsuitable base")
    found,sizes,hashes = reviewed_blobs(folder,profile)
    reviewed = lane.review()
    # Only these PC branches are provably unreachable on iOS, even at Mobile High.
    desktop = {}
    if profile=="astc":
        desktop = reviewed["desktop_only"]
        lane.verify_inputs(desktop)
        lane.verify_inputs(reviewed["selectors"])
    omit = set()
    replace = {MARKER:b"schema=6\n"}
    transfer = retired = 0
    with source.open("rb") as src:
        for name in sorted(set(found)|set(desktop)):
            if name in lane.SOURCES[:2]:
                # Keep both original fallbacks in the base, including the audited sound list.
                continue
            side = name+".import"
            data = read(src,items[side])
            target, = PATH.findall(data)
            original = target.decode()
            require(original.startswith(".godot/imported/") and
                    original.endswith(("."+profile+".ctex","."+profile+".ctexarray")) and
                    original not in omit and name not in items, "wrong GPU mapping "+name)
            omit.add(original)
            if name in desktop:
                omit.add(side)
                retired += items[original][1]
                continue
            uri, info = found[name]
            require(info["path"]=="res://"+original and uri.endswith(".ctex") and
                    hashlib.sha256(read(src,items[original])).hexdigest()==info["hash"],
                    "packed derivative differs from export "+name)
            transfer += items[original][1]
            replace[side] = data.replace(target,uri.removeprefix("res://").encode())
        for name,row in items.items():
            if name in replace or name in omit or not name.endswith((".import",".remap")):
                continue
            require(not any(p.decode() in omit for p in PATH.findall(read(src,row))), "shared target "+name)
    require(len(replace)==35 and not destination.exists(), "remap count or occupied output")
    with tempfile.TemporaryDirectory(dir=destination.parent) as tmp:
        part = Path(tmp)/"base.pck"
        write_base(source,part,items,replace,omit)
        checked = check_pack(part)
        require(checked==set(items)-omit|{MARKER} and BOOT<=checked, "base closure")
        result = index(part)
        require(all(result[n][1:]==items[n][1:] for n in checked-set(replace)), "unrelated resource changed")
        with part.open("rb") as f:
            for name,data in replace.items():
                require(read(f,result[name])==data, "remap drift")
        output = dict(base_bytes=part.stat().st_size, base_sha256=sha(part), data_bytes=sum(sizes.values()),
                      moved_texture_bytes=transfer, pc_only_derivative_bytes=retired, packs=sizes, pack_sha256=hashes,
                      base_entries=len(checked), remaps=len(replace)-1)
        os.link(part, destination)
    return output


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source",type=Path)
    parser.add_argument("--report",type=Path,required=True)
    parser.add_argument("--profile",required=True,choices=("astc","bptc"))
    parser.add_argument("--bake",type=Path,help="root of verified district_lane output")
    parser.add_argument("--base",type=Path)
    args=parser.parse_args()
    require(bool(args.base)==bool(args.bake) and args.source.suffix==".pck", "use --base with --bake")
    for dest in (args.base,args.report):
        if dest:
            require(not dest.resolve().is_relative_to(lane.ROOT) and not dest.exists(),"external new output only")
    require(BOOT<=check_pack(args.source),"missing boot assets")
    items=index(args.source)
    require(any(n.endswith("."+args.profile+".ctex") for n in items), "wrong profile")
    report=inventory(args.source,items)
    if args.base:
        require(args.base.suffix==".pck", "PCK only")
        report.update(split(args.source,items,args.bake.resolve()/args.profile,args.profile,args.base))
    with args.report.open("x") as out:
        json.dump(report,out,indent=2)
    print("WAVE11_PCK_PASS",args.profile,{k:v for k,v in report.items() if isinstance(v,(int,str))})


if __name__=="__main__":
    main()
