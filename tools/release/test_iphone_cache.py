"""Policy and failure paths. Real editor coverage lives in import_rehearsal."""
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import iphone_cache as cache


class DeviceImports(unittest.TestCase):
    def test_protected_dispatch(self):
        ref="refs/heads/work/accepted"
        sha="0"*40
        env=dict(GITHUB_REF=ref,GITHUB_SHA=sha,EXPECT=sha,GITHUB_REPOSITORY="team/game",
                 GITHUB_WORKFLOW_REF="team/game/.github/workflows/unsigned-ipa.yml@"+ref,
                 GITHUB_EVENT_NAME="workflow_dispatch",GITHUB_REF_PROTECTED="true")
        self.assertTrue(cache.trusted(env))
        for bad in (dict(GITHUB_EVENT_NAME="pull_request"),dict(GITHUB_REF_PROTECTED="false"),
                    dict(GITHUB_SHA="1"*40),dict(GITHUB_SHA="",EXPECT=""),
                    dict(GITHUB_WORKFLOW_REF="team/game/.github/workflows/ios.yml@"+ref),
                    dict(GITHUB_REF="refs/tags/test"),dict(GITHUB_REPOSITORY="other/game")):
            self.assertFalse(cache.trusted(env|bad),bad)

    def test_leaf_edges(self):
        names={"normal.jpg","arm.jpg"}
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder)
            def value(extra):
                return cache.leaf_digest(root,names,"arm.jpg","[params]\n"+extra,["arm.ctex"],"a"*64)
            (root/"normal.jpg").write_bytes(b"source 1")
            old=value('roughness/src_normal="res://normal.jpg"')
            (root/"normal.jpg").write_bytes(b"source 2")
            self.assertNotEqual(old,value('roughness/src_normal="res://normal.jpg"'))
            self.assertIsNone(value('external="uid://untracked"'))
            with self.assertRaises(ValueError):
                value('roughness/src_normal="res://../foreign"')

    def test_default_removal_is_directional(self):
        name="assets/test.png.import"
        before=b'importer="texture"\nuid="uid://abc"\n[params]\ncompress/high_quality_mode=0\nmipmaps/generate=true\n'
        after=before.replace(b"compress/high_quality_mode=0\n",b"")
        self.assertTrue(cache.expected_rewrite(name,before,after))
        for wrong in (after.replace(b"abc",b"bad"),after.replace(b"true",b"false"),
                      before.replace(b"=0",b"=1"),after+b"foreign=true\n"):
            self.assertFalse(cache.expected_rewrite(name,before,wrong))
        self.assertFalse(cache.expected_rewrite(name,after,before))
        self.assertFalse(cache.expected_rewrite(name,before.replace(b"=0",b"=1"),after))
        self.assertEqual(cache.unexpected_drift({"lost":b""},{"new":b""}),["lost","new"])

    def test_unexpected_editor_drift_falls_back(self):
        # Exercise the real rollback boundary without a device export.
        for damage in ("deleted","added","rewritten","derivative"):
            with self.subTest(damage=damage), tempfile.TemporaryDirectory() as d:
                root=Path(d)
                side=root/"a.png.import"
                extra=root/"extra.png.import"
                side.write_bytes(b"original")
                imported=root/".godot/imported"
                calls=[]
                def restore(*args,verified):
                    imported.mkdir(parents=True)
                    path=imported/"a.ctex"
                    path.write_bytes(b"checked")
                    verified[path.name]=cache.read_hash(path)[0]
                    return 7
                def gate(mode):
                    calls.append(mode)
                    if mode=="warm":
                        if damage=="deleted":side.unlink()
                        if damage=="added":extra.write_bytes(b"new")
                        if damage=="rewritten":side.write_bytes(b"changed")
                        if damage=="derivative":(imported/"a.ctex").write_bytes(b"changed")
                    else:
                        self.assertFalse(imported.exists())
                        self.assertFalse(extra.exists())
                        self.assertEqual(side.read_bytes(),b"original")
                    return 0
                previous=Path.cwd()
                try:
                    os.chdir(root)
                    with patch.object(cache,"ROOT",root), patch.object(cache,"restore",restore), \
                            patch.object(cache,"gates",gate), patch.object(cache,"note"), \
                            patch.object(cache,"publish") as publish:
                        self.assertEqual(cache.run_lane({"key":"x"},root/"cache","x"),0)
                        self.assertEqual(calls,["warm","cold"])
                        publish.assert_not_called()
                finally:
                    os.chdir(previous)


if __name__=="__main__":
    unittest.main()
