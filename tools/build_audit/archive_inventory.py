"""Read existing Godot 4.7 PCKs in place. No mounts, unpacking or export."""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import zipfile


def read_index(stream, size):
    magic, version, major, minor, patch, flags, base, index = struct.unpack(
        "<4sIIIIIQQ", stream.read(40))
    if (magic != b"GDPC" or version not in (3, 4) or flags & ~2
            or not 104 <= base <= index <= size - 4):
        raise ValueError("Expected a plain standalone v3/v4 archive")
    stream.seek(index)
    count, = struct.unpack("<I", stream.read(4))
    if not 0 < count <= (size - index) // 40:
        raise ValueError("Invalid directory size")
    entries = {}
    kinds = Counter()
    for _ in range(count):
        length, = struct.unpack("<I", stream.read(4))
        if not 0 < length <= 8192:
            raise ValueError("Invalid name length")
        name = stream.read(length).rstrip(b"\0").decode()
        offset, length, mode = struct.unpack("<QQ16xI", stream.read(36))
        if name in entries or mode or base + offset + length > index:
            raise ValueError("Repeated, non-plain or out of bounds entry")
        entries[name] = length
        suffix = Path(name).suffix
        if suffix == ".ctex":
            suffix = next((k for k in ["astc", "etc2", "s3tc", "bptc"]
                           if "." + k + "." in name), "other_ctex")
        kinds[suffix] += length
    return dict(engine=f"{major}.{minor}.{patch}", version=version, bytes=size,
                files=count, payload_bytes=dict(kinds),
                largest=Counter(entries).most_common(50))


def inspect(path):
    with path.open("rb") as src:
        sha = hashlib.file_digest(src, "sha256").hexdigest()
    if zipfile.is_zipfile(path):
        packs = {}
        with zipfile.ZipFile(path) as z:
            for entry in z.infolist():
                if entry.filename.endswith(".pck"):
                    with z.open(entry) as stream:
                        packs[entry.filename] = read_index(stream, entry.file_size)
        if not packs:
            raise ValueError(f"No PCK in {path.name}")
    else:
        with path.open("rb") as src:
            packs = {path.name: read_index(src, path.stat().st_size)}
    return dict(name=path.name, bytes=path.stat().st_size, sha256=sha, packs=packs)


def tracked(ref):
    def git(*args):
        return subprocess.check_output(["git", *args])

    revision = git("rev-parse", "--verify", ref + "^{commit}").decode().strip()
    files = {}
    assets = {}
    by_blob = defaultdict(list)
    for row in git("ls-tree", "-rlz", revision).split(b"\0"):
        if not row:
            continue
        header, path = row.split(b"\t", 1)
        _, kind, blob, length = header.split()
        if kind != b"blob":
            continue
        path = path.decode()
        files[path] = int(length)
        if path.startswith("assets/"):
            assets[path] = int(length)
            by_blob[blob].append(path)
    duplicates = {}
    for blob, paths in by_blob.items():
        if len(paths) > 1:
            digest = hashlib.sha256(git("cat-file", "blob", blob)).hexdigest()
            duplicates[digest] = dict(paths=paths, bytes_each=files[paths[0]])
    return dict(revision=revision, tracked_bytes=sum(files.values()),
                assets_bytes=sum(assets.values()), largest=Counter(assets).most_common(50),
                media={p: n for p, n in files.items() if p.lower().endswith((".wav", ".mp4"))},
                duplicates=duplicates, redundant_bytes=sum(
                    d["bytes_each"] * (len(d["paths"]) - 1) for d in duplicates.values()))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("artifacts", nargs="*", type=Path)
    args = parser.parse_args()
    report = dict(source=tracked(args.revision),
                  independent_archives=[inspect(p) for p in args.artifacts])
    args.out.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
