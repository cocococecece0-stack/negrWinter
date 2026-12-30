"""Validate Godot 4.7.2 PCK payloads and unsigned Xcode staging directories."""
import argparse
import hashlib
from pathlib import Path
import plistlib
import re
import struct


def require(ok, message):
    if not ok:
        raise ValueError(message)


def check_pack(path):
    seen = set()
    with path.open('rb') as f:
        magic, ver, major, minor, patch, flags, base, directory = struct.unpack('<4sIIIIIQQ', f.read(40))
        require((magic,ver,major,minor,patch)==(b'GDPC',4,4,7,2) and flags==2, 'unexpected pack version')
        f.seek(directory)
        count, = struct.unpack('<I', f.read(4))
        for _ in range(count):
            length, = struct.unpack('<I',f.read(4))
            require(0<length<8192,'invalid filename length')
            name = f.read(length).rstrip(b'\0').decode()
            require(name not in seen and '..' not in Path(name).parts and not name.startswith('/'),name)
            seen.add(name)
            require(not re.search(r'^(?:tools|docs|native/tests|build|\.git|\.godot/editor)/|\.mp3|motion_source|\.env$|\.(?:key|p12|pem|mobileprovision|jks|keystore)$',name,re.I),name)
            offset,size,digest,mode = struct.unpack('<QQ16sI', f.read(36))
            require(mode==0 and base+offset+size<=directory,name)
            pos=f.tell()
            f.seek(base+offset)
            data=f.read(size)
            require(hashlib.md5(data,usedforsecurity=False).digest()==digest,'corrupt '+name)
            require(b'-----BEGIN PRIVATE KEY-----' not in data and b'-----BEGIN RSA PRIVATE KEY-----' not in data,name)
            f.seek(pos)
    for name in ['project.binary','native/main.tscn.remap','native/morozov_destructible_demo.tscn.remap',
                 'assets/CREDITS.txt','assets/animations/LICENSE.txt','assets/transport/pacific/NOTICE.md',
                 'assets/transport/README.md','assets/environment_sfx/credits.json']:
        require(name in seen,'missing '+name)
    expected = {line.split(maxsplit=1)[1]+'.import' for line in
                Path(__file__).with_name('sfx.sha256').read_text().splitlines()}
    require({e for e in seen if e.lower().endswith(('.ogg.import','.wav.import','.flac.import'))}==expected,
            'unexpected sound manifest')
    print('verified',path,count,'entries',path.stat().st_size,'bytes')
    return seen


def prepare_ios(folder):
    proj=folder/'negrWinter.xcodeproj/project.pbxproj'
    text=re.sub(r'(?m)^\s*(?:DevelopmentTeam|DEVELOPMENT_TEAM) = XXXXXXXXXX;\s*$','',proj.read_text())
    require('XXXXXXXXXX' not in text and 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;' in text,'team/min OS')
    proj.write_text(text)
    info=folder/'negrWinter/negrWinter-Info.plist'
    props=plistlib.loads(info.read_bytes())
    for key in list(props):
        if key.endswith('UsageDescription'):
            require(not props[key],'unexpected entitlement request '+key)
            del props[key]
    require(set(props['UISupportedInterfaceOrientations'])=={'UIInterfaceOrientationLandscape'+d for d in ['Left','Right']}, 'orientation')
    info.write_bytes(plistlib.dumps(props,sort_keys=False))
    for path in folder.rglob('*'):
        require(path.suffix.lower() not in {'.p12','.mobileprovision','.key','.p8','.pem'},path)
    for lib in ['negrWinter','MoltenVK']:
        xc=folder/(lib+'.xcframework')
        meta=plistlib.loads((xc/'Info.plist').read_bytes())
        require(any('arm64' in row['SupportedArchitectures'] and row.get('SupportedPlatformVariant')!='simulator'
                    and (xc/row['LibraryIdentifier']/row['LibraryPath']).stat().st_size>100000
                    for row in meta['AvailableLibraries']),'missing device library '+lib)
    print('validated unsigned Xcode project, device libraries, orientations and usage descriptions')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('pack',type=Path)
    parser.add_argument('--inventory', type=Path)
    parser.add_argument('--ios',action='store_true')
    a=parser.parse_args()
    entries=check_pack(a.pack)
    if a.inventory:
        a.inventory.write_text(''.join(name+'\n' for name in sorted(entries)))
    if a.ios:
        require(any('.astc.' in e for e in entries) and not any('.bptc.' in e for e in entries),'wrong iOS texture formats')
        prepare_ios(a.pack.parent)
