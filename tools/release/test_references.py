import tempfile
import unittest
from pathlib import Path
from references import LFS, check_ref, inspect_input, literals


class References(unittest.TestCase):
    def test_shader_transform(self):
        source = """code.replace('#include "res://','#include "@')
          #include "../night.gdshaderinc"
          load( 'props.glb' )
        """
        self.assertEqual(literals(source), ['../night.gdshaderinc', 'props.glb'])

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)/'game'
        self.root.mkdir()
        self.tracked = set()
        self.ids = {}
        self.src = Path('native/ui/qa/check.gd')
        self.file('native/ui/world.gd')
        self.file('native/world.gd')

    def file(self, name, data=b''):
        p = Path(name)
        self.tracked.add(p)
        (self.root/p).parent.mkdir(exist_ok=True, parents=True)
        (self.root/p).write_bytes(data)
        return inspect_input(self.root,p,self.tracked,self.ids)

    def check(self, ref):
        check_ref(self.root,self.src,ref,self.tracked,self.ids)

    def test_local(self):
        for r in ('../world.gd','../../world.gd','res://native/world.gd','user://slot.cfg'):
            self.check(r)
        for r in ('res://../game/native/world.gd','../../../../world.gd','/tmp/out','../missing.gd'):
            self.assertRaises(ValueError,self.check,r)

    def test_link(self):
        (self.root/'link').symlink_to(self.root.parent)
        self.assertRaises(ValueError,self.check,'res://link/../native/world.gd')

    def test_dynamic(self):
        base='assets/north/snow_02_'
        for slot in ['arm','diff']:
            self.file(base+slot+'.jpg')
        self.assertRaises(ValueError,self.check,'res://'+base)
        self.file(base+'nor_gl.jpg')
        self.check('res://'+base)
        self.check('res://assets/north/%s.jpg')
        self.assertRaises(ValueError,self.check,'res://assets/north/%s.glb')
        self.assertRaises(ValueError,self.check,'res://assets/north/blind_')

    def test_uid_and_lfs(self):
        self.assertRaises(ValueError,self.check,'uid://abc')
        self.assertIsNone(self.file('native/world.gd.uid',b'uid://abc'))
        self.check('uid://abc')
        self.assertIn('duplicate UID', self.file('native/ui/world.gd.uid',b'uid://abc'))
        self.assertIn('orphan', self.file('native/missing.gd.uid',b'uid://dead'))
        self.assertIn('unfetched LFS', self.file('native/t.glb',LFS))
