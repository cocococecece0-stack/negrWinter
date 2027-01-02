"""Release preflight and admission to a disposable, empty Godot checkout."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import iphone_cache as cache


class DevicePolicy(unittest.TestCase):
    def test_reviewed_lane(self):
        self.assertEqual(cache.read_hash(cache.ROOT/".github/workflows/unsigned-ipa.yml")[0][1],
                         cache.WORKFLOW_SHA256)

    def test_device_build_and_scope(self):
        args = ["Darwin", "arm64", {"RUNNER_OS":"macOS", "RUNNER_ARCH":"ARM64"},
                "Xcode 26.3\nBuild version 17C529",
                "/Applications/Xcode_26.3.app/Contents/Developer/Platforms/iPhoneOS.platform",
                "26.2", "23C53"]
        good = cache.device_toolchain(*args)
        self.assertNotEqual(good, cache.device_toolchain(*args[:-1], "23C54"))
        for index, wrong in enumerate(["Linux", "x86_64", {}, "Xcode 26.3",
                                       args[4].replace("iPhoneOS","iPhoneSimulator"), "", ""]):
            with self.subTest(index=index), self.assertRaises(ValueError):
                cache.device_toolchain(*args[:index], wrong, *args[index+1:])

    def test_quarantine_before_publication(self):
        for damage in ("none","index","truncated","foreign","uid","hash","receipt","mapping","stale","quota"):
            with self.subTest(damage=damage), tempfile.TemporaryDirectory() as temp:
                base = Path(temp)
                src = base/"project/.godot/imported"
                src.mkdir(parents=True)
                data = b"blocks"
                (src/"one.ctex").write_bytes(data)
                digest = hashlib.md5(data,usedforsecurity=False).hexdigest()
                (src/"one.md5").write_text(f'source_md5="{"1"*32}"\ndest_md5="{digest}"\n')
                spec = dict(key="test",leaves={},rows={"one.md5":["uid://a","1"*32,["one.ctex"]]})
                vault = base/"vault"
                if damage=="quota":
                    with self.assertRaises(ValueError):
                        cache.stage(base/"project",vault,spec,limit=2)
                    self.assertFalse(vault.exists())
                    continue
                size = cache.stage(base/"project",vault,spec)
                target = base/"new"
                target.mkdir()
                files = vault/"imported"
                if damage=="none":
                    self.assertEqual(size,cache.restore(target,vault,spec))
                    continue
                index = vault/cache.INDEX
                meta = json.loads(index.read_text())
                if damage=="foreign": (files/"a.gd").touch()
                if damage=="truncated": (files/"one.ctex").write_bytes(data[:-1])
                if damage=="receipt": (files/"one.md5").write_bytes(b"wrong")
                if damage=="stale": meta["key"]="old"
                if damage=="uid": meta["mappings"]["one.md5"][0]="uid://other"
                if damage=="mapping": meta["mappings"]["one.md5"][2]=["../bad"]
                if damage=="hash": meta["files"]["one.ctex"][1]="0"*64
                index.write_text("{" if damage=="index" else json.dumps(meta))
                with self.assertRaises(ValueError):
                    cache.restore(target,vault,spec)
                self.assertFalse((target/".godot").exists())
