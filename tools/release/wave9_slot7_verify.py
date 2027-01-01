"""Exercise portable verifier checks. No SDK, signing operation or IPA."""
from pathlib import Path
from subprocess import CompletedProcess
import struct
import tempfile
import unittest
import ipa


class DeviceChecks(unittest.TestCase):
    def setUp(self):
        scratch=tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.base=Path(scratch.name)

    def image(self, platform=2, arch=0x100000c, signed=False, duplicate=False, size=24):
        binary=self.base/"negrWinter"
        command=struct.pack("<6I",0x32,size,platform,15<<16,26<<16,0)
        body=command*(1+duplicate)+(struct.pack("<4I",0x1d,16,0,0) if signed else b"")
        binary.write_bytes(struct.pack("<8I",0xfeedfacf,arch,0,2,1+signed+duplicate,len(body),0,0)+body)
        return binary

    def test_device(self):
        self.assertEqual(ipa.parse_device_binary(self.image()),(2,15<<16))
        for malformed in [dict(platform=7),dict(platform=1),dict(arch=0x1000007),
                          dict(signed=True),dict(duplicate=True),dict(size=8)]:
            with self.subTest(malformed),self.assertRaises(ValueError):
                ipa.parse_device_binary(self.image(**malformed))
        p=self.image()
        p.write_bytes(p.read_bytes()[:-1])
        with self.assertRaises(ValueError):
            ipa.parse_device_binary(p)

    def test_metadata(self):
        props=dict(CFBundleIdentifier="io.github.cocococecece0.negrwinter",
                   CFBundleExecutable="negrWinter",CFBundlePackageType="APPL",
                   CFBundleShortVersionString="1.0",CFBundleVersion="1",MinimumOSVersion="15.0",
                   DTPlatformName="iphoneos",CFBundleSupportedPlatforms=["iPhoneOS"],UIDeviceFamily=[1])
        ipa.device_metadata(props)
        for key in props:
            with self.subTest(key),self.assertRaises(ValueError):
                ipa.device_metadata(dict(props,**{key:[] if key=="UIDeviceFamily" else "wrong"}))

    def test_detached_resources(self):
        source=self.base/"master"
        app=self.base/"fixture"
        app.mkdir()
        source.write_bytes(b"hash input only")
        p=app/"negrWinter.pck"
        p.write_bytes(source.read_bytes())
        self.assertEqual(ipa.verify_resources(app,source),p)
        p.write_bytes(b"changed")
        with self.assertRaises(ValueError):
            ipa.verify_resources(app,source)
        p.write_bytes(source.read_bytes())
        (app/"extra.pck").touch()
        with self.assertRaises(ValueError):
            ipa.verify_resources(app,source)

    def test_unsigned(self):
        ipa.unsigned(CompletedProcess([],1,stderr="code object is not signed at all"))
        for rc,text in ((0,""),(1,"cannot open"),(1,"invalid signature")):
            with self.assertRaises(ValueError):
                ipa.unsigned(CompletedProcess([],rc,stderr=text))
        for name in ("embedded.mobileprovision","_CodeSignature","CodeResources","key.p12","track.mp3",".env"):
            with self.subTest(name),self.assertRaises(ValueError):
                ipa.member(self.base/name)


if __name__=="__main__":
    unittest.main()
