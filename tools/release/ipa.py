"""Validate a newly unpacked *device* IPA. Never sign, provision or install."""
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import struct
import subprocess as sp
import sys
import tempfile
from zipfile import ZipFile

from package import check_pack, require


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1024*1024), b''):
            h.update(chunk)
    return h.hexdigest()


def device_binary(binary):
    arch = sp.check_output(['xcrun','lipo','-archs',binary],text=True).strip()
    require(arch == 'arm64', 'not thin arm64')
    # Mach-O headers distinguish the iOS device from arm64 iOS Simulator.
    with binary.open('rb') as f:
        magic,cpu,_,kind,ncmds,cmdbytes,_,_ = struct.unpack('<8I',f.read(32))
        require((magic,cpu)==(0xfeedfacf,0x100000c) and 0<ncmds<65536,'bad arm64 header')
        build = None
        for _ in range(ncmds):
            pos=f.tell()
            cmd,size=struct.unpack('<II',f.read(8))
            require(8<=size and pos+size<=32+cmdbytes,'invalid load command')
            require(cmd!=0x1d,'unexpected LC_CODE_SIGNATURE in '+binary.name)
            if cmd==0x32:
                build=struct.unpack('<II',f.read(8))
            f.seek(pos+size)
        require(build and build[0]==2,'missing iOS device platform in '+binary.name)
    return kind,build[1]


def verify(ipa, source, out):
    revision=(out/'REVISION').read_text().strip()
    require(re.fullmatch('[0-9a-f]{40}',revision) and
            revision==sp.check_output(['git','rev-parse','HEAD'],text=True).strip(),'revision mismatch')
    with ZipFile(ipa) as z:
        names=z.namelist()
        require(len(names)==len(set(names)) and all(name=='Payload/' or
                (name.startswith('Payload/negrWinter.app/') and '..' not in Path(name).parts)
                for name in names),'unexpected IPA tree')
        require(z.testzip() is None,'bad ZIP CRC')
        (out/'contents.txt').write_text('\n'.join(sorted(names))+'\n')
    with tempfile.TemporaryDirectory() as scratch:
        sp.run(['ditto','-x','-k',ipa,scratch],check=True)
        app=Path(scratch)/'Payload/negrWinter.app'
        props=plistlib.loads((app/'Info.plist').read_bytes())
        expected={'CFBundleIdentifier':'io.github.cocococecece0.negrwinter',
                  'CFBundleExecutable':'negrWinter','CFBundlePackageType':'APPL',
                  'CFBundleShortVersionString':'1.0','CFBundleVersion':'1','MinimumOSVersion':'15.0',
                  'DTPlatformName':'iphoneos','CFBundleSupportedPlatforms':['iPhoneOS']}
        for key,value in expected.items():
            require(props.get(key)==value, f'{key} mismatch: {props.get(key)!r}')
        require(1 in props['UIDeviceFamily'],'missing phone support')
        require((app/'REVISION').read_text().strip()==revision,'embedded revision')
        exe=app/'negrWinter'
        require(os.access(exe,os.X_OK) and device_binary(exe)==(2,15<<16),'device executable or deployment target')
        print(sp.check_output(['xcrun','vtool','-show-build',exe],text=True).strip().replace(str(exe),exe.name))
        codesign=sp.run(['codesign','-d',app],stderr=sp.PIPE,text=True,env=dict(os.environ,LC_ALL='C'))
        require(codesign.returncode!=0 and 'not signed at all' in codesign.stderr,'unsigned status not confirmed')
        paths=list(app.rglob('*'))
        total=0
        for path in paths:
            require(not path.is_symlink() and path.name not in {'_CodeSignature','CodeResources','.env'}
                    and path.suffix.lower() not in {'.mobileprovision','.provisionprofile','.p12','.p8','.key',
                                                   '.pem','.mp3','.cer','.pfx','.jks','.keystore'},'forbidden '+path.name)
            if not path.is_file(): continue
            total+=path.stat().st_size
            with path.open('rb') as f:
                magic=f.read(4)
            if magic==b'\xcf\xfa\xed\xfe' and path!=exe:
                device_binary(path)
            elif path.suffix in ('.dylib','.so') or path.parent.suffix=='.framework' and path.stem==path.parent.stem:
                raise ValueError('unverified embedded executable '+path.name)
        pack=app/'negrWinter.pck'
        require(list(app.rglob('*.pck'))==[pack] and digest(pack)==digest(source),'PCK mismatch')
        entries=check_pack(pack)
        require(any('.astc.' in n for n in entries) and not any('.bptc.' in n for n in entries),'wrong iOS textures')
        require(1024**2<ipa.stat().st_size<=1536*1024**2 and total<=3*1024**3,'size outside bounds')
        report=dict(expected,sha=revision,architecture='arm64',platform='iOS device (2)',
                    executable_min_os='15.0',signed=False,provisioned=False,entries=len(entries),
                    pck_sha256=digest(pack),ipa_bytes=ipa.stat().st_size,app_bytes=total,
                    ipa_sha256=digest(ipa),run_id=os.environ['GITHUB_RUN_ID'],
                    attempt=os.environ['GITHUB_RUN_ATTEMPT'],xcode=sp.check_output(['xcodebuild','-version'],text=True).strip())
        (out/'device.json').write_text(json.dumps(report,indent=2)+'\n')
        print(json.dumps(report))
        print('PASS unsigned iphoneos arm64')


if __name__=='__main__':
    verify(*map(Path,sys.argv[1:]))
