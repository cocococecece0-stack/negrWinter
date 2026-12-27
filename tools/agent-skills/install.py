"""Install explicitly selected, pinned repo skills without executing their code."""
import argparse, hashlib, json, re, shutil, tarfile, tempfile, time, urllib.error, urllib.request
from pathlib import Path, PurePosixPath
HERE=Path(__file__).resolve().parent
LOCK=json.loads((HERE/"lock.json").read_text())
LIMIT=64*1024*1024
MAX_FILE=8*1024*1024

def digest(data): return hashlib.sha256(data).hexdigest()

def fetch(url, sha, cache):
    assert re.fullmatch(r"[0-9a-f]{64}",sha)
    cache.mkdir(parents=True,exist_ok=True)
    dest=cache/sha
    if dest.is_file() and not dest.is_symlink() and digest(dest.read_bytes())==sha:
        return dest.read_bytes()
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url,timeout=60) as response:
                data=response.read(LIMIT+1)
            break
        except (urllib.error.URLError, TimeoutError) as error:
            if isinstance(error,urllib.error.HTTPError) and error.code not in (408,429,500,502,503,504):
                raise
            if attempt==3:
                raise
            time.sleep(2**attempt)
    if len(data)>LIMIT or digest(data)!=sha:
        raise RuntimeError("Archive/file SHA-256 mismatch or too large: "+url)
    with tempfile.NamedTemporaryFile(dir=cache,delete=False) as fp:
        fp.write(data);tmp=Path(fp.name)
    tmp.replace(dest)
    return data

def is_safe_relative(path):
    return not path.is_absolute() and all(p not in (".","..","") for p in path.parts)

def package_files(package, cache):
    import io
    repo,rev=package["repo"],package["revision"]
    data=fetch(f"https://codeload.github.com/{repo}/tar.gz/{rev}",package["sha256"],cache)
    chosen={name:{} for name in package["skills"]}
    license_bytes=None
    with tarfile.open(fileobj=io.BytesIO(data),mode="r:gz") as archive:
        for member in archive:
            path=PurePosixPath(member.name)
            if not is_safe_relative(path): raise RuntimeError("Unsafe archive path")
            parts=path.parts[1:]
            if parts==("LICENSE",):
                if not member.isfile() or member.size>MAX_FILE: raise RuntimeError("Invalid license")
                license_bytes=archive.extractfile(member).read();continue
            if len(parts)<3 or parts[0]!="skills" or parts[1] not in chosen: continue
            if member.isdir(): continue
            if not member.isfile() or member.size>MAX_FILE:raise RuntimeError("Unsafe selected archive member: "+member.name)
            relative=PurePosixPath(*parts[2:])
            if not is_safe_relative(relative):raise RuntimeError("Unsafe skill path")
            files=chosen[parts[1]]
            if str(relative) in files: raise RuntimeError("Duplicate archive member")
            files[str(relative)]=archive.extractfile(member).read()
    if not license_bytes: raise RuntimeError("Upstream license missing")
    for name,files in chosen.items():
        if "SKILL.md" not in files: raise RuntimeError("No SKILL.md for "+name)
        files.setdefault("UPSTREAM-LICENSE.txt",license_bytes)
        alias=package.get("aliases",{}).get(name,name)
        if alias!=name:
            # Avoid collisions in Blender-core's blender-*/scripts catalog.
            old=b"name: "+name.encode()+b"\n"
            assert files["SKILL.md"].count(old)==1
            files["SKILL.md"]=files["SKILL.md"].replace(old,b"name: "+alias.encode()+b"\n",1)
        yield alias,files,{"repo":repo,"revision":rev,"archive_sha256":package["sha256"],"license":package["license"],"upstream_skill":name,"local_skill":alias}

def single_files(package,cache):
    files={}
    for name,sha in package["files"].items():
        assert is_safe_relative(PurePosixPath(name))
        files[name]=fetch(f'https://raw.githubusercontent.com/{package["repo"]}/{package["revision"]}/{package["path"]}{name}',sha,cache)
    return package["name"],files,{"repo":package["repo"],"revision":package["revision"],"license":package["license"]}

def install(name,files,source,dest):
    assert re.fullmatch(r"[a-z0-9-]+",name)
    assert "SKILL.md" in files
    src=files["SKILL.md"].decode("utf-8")
    if not re.search(r"^name:\s*"+re.escape(name)+r"\s*$",src,re.M):
        raise RuntimeError("Unexpected SKILL.md metadata "+name)
    manifest={**source,"files":{p:digest(data) for p,data in sorted(files.items())}}
    target=dest/name
    if target.exists() or target.is_symlink():
        if target.is_symlink() or not target.is_dir(): raise RuntimeError("Refusing existing file: "+str(target))
        marker=target/".negrwinter-source.json"
        try: previous=json.loads(marker.read_text())
        except (FileNotFoundError,ValueError): raise RuntimeError("Existing unowned skill not overwritten: "+str(target))
        if previous!=manifest or any((target/p).is_symlink() or not (target/p).resolve().is_relative_to(target.resolve()) or not (target/p).is_file() or digest((target/p).read_bytes())!=h for p,h in manifest["files"].items()):
            raise RuntimeError("Existing skill changed; preserve it and choose a clean target: "+str(target))
        print("UNCHANGED",name);return
    stage=Path(tempfile.mkdtemp(prefix=".skill-tmp-",dir=dest))
    try:
        for rel,data in files.items():
            path=stage/rel
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(data)
            # Don't run anything; local agents invoke Python scripts explicitly.
            path.chmod(0o644)
        (stage/".negrwinter-source.json").write_text(json.dumps(manifest,indent=2)+"\n")
        if target.exists() or target.is_symlink(): raise RuntimeError("Skill already exists: "+str(target))
        stage.rename(target)
        print("INSTALLED",name)
    finally:
        if stage.exists():shutil.rmtree(stage)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target",type=Path,default=Path.cwd(),help="target project root (not CODEX_HOME)")
    parser.add_argument("--cache",type=Path,default=HERE/".cache")
    parser.add_argument("--list",action="store_true")
    a=parser.parse_args()
    if a.list:
        for p in LOCK["packages"]:print(p["repo"],p["revision"],*(p.get("aliases",{}).get(s,s) for s in p["skills"]),sep="\n  ")
        for p in LOCK["single"]:print(p["repo"],p["revision"],p["name"],sep="\n  ")
        return
    root=a.target.resolve(strict=True)
    if not root.is_dir():raise RuntimeError("Target must be existing directory")
    dest=root/".agents"/"skills"
    for part in (root/".agents",dest):
        if part.is_symlink():raise RuntimeError("Refusing symlink directory: "+str(part))
        part.mkdir(exist_ok=True)
    for package in LOCK["packages"]:
        for name,files,source in package_files(package,a.cache.resolve()):install(name,files,source,dest)
    for package in LOCK["single"]:install(*single_files(package,a.cache.resolve()),dest)
    print("NEGR_SKILLS_INSTALL_PASS",sum(len(p["skills"]) for p in LOCK["packages"])+len(LOCK["single"]),"skills",dest)
if __name__=="__main__":main()
