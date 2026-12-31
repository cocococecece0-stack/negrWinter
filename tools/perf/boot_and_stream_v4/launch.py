"""Validate the pinned 4.7.2 Launch Screen and prepare the exporter-equivalent fixture."""
import hashlib
import sys
import struct
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
IOS = ROOT / "platform/ios_launch"
FIXTURE = IOS / "Launch Screen.storyboard"
SHA = '2f1d1db0c3ce9481e14aea7bcedd0a4c26c15c13d2290c29af70e4b7327c946d'
RGB = [25, 28, 34]
COLOR = ", ".join(f'{channel/255:.9f}' for channel in RGB) + ", 1"
if len(sys.argv) > 1:
    src = Path(sys.argv[1]).read_bytes()
    assert hashlib.sha256(src).hexdigest() == SHA
    color = ' '.join(f'{key}="{v/255:.9f}"' for key, v in zip(('red','green','blue'), RGB))
    FIXTURE.write_text(src.decode().replace('$launch_screen_image_mode', 'scaleAspectFit')
                       .replace('$launch_screen_background_color', color+' alpha="1"'))
doc = ET.parse(FIXTURE)
assert doc.getroot().get('launchScreen') == 'YES'
assert doc.getroot().get('useSafeAreas') == 'YES'
ids = [n.get('id') for n in doc.iter() if n.get('id')]
assert len(ids) == len(set(ids)) and doc.getroot().get('initialViewController') in ids
for node in doc.iter():
    assert not ({'customClass','customModule','selector','keyPath'} & node.attrib.keys())
    assert node.tag not in ('userDefinedRuntimeAttributes','connections','animation','label','button')
    for key in ('firstItem','secondItem'):
        assert key not in node.attrib or node.get(key) in ids
view, = doc.findall('.//imageView')
assert view.get('contentMode') == 'scaleAspectFit'
assert view.get('image') == doc.find('.//resources/image').get('name') == 'SplashImage'
assert {n.get('firstAttribute') for n in doc.findall('.//constraint')} == {'top','leading','bottom','trailing'}
bg = doc.find('.//color')
assert bg.get('customColorSpace') == 'sRGB'
assert [round(float(bg.get(k))*255) for k in ('red','green','blue','alpha')] == RGB+[255]
patch = (ROOT/'docs/handoff/wave4/boot-audio/01-launch.patch').read_text()
for factor, size in ((2,512),(3,768)):
    name = f'compass-{size}.png'
    png = (IOS/name).read_bytes()
    assert png[:8] == b'\x89PNG\r\n\x1a\n'
    assert struct.unpack('>IIBB', png[16:26]) == (size,size,8,6)
    assert f'storyboard/custom_image@{factor}x="res://platform/ios_launch/{name}"' in patch
assert patch.count('Color('+COLOR+')') == 2
assert "storyboard/image_scale_mode=2" in patch and "boot_splash/stretch_mode=1" in patch
assert 'boot_splash/image="res://platform/ios_launch/compass-768.png"' in patch
# Landscape test envelopes in points. The exporter fills the entire view.
for w,h,l,r,b in [(812,375,44,44,21),(932,430,59,59,21),(667,375,0,0,0),(1024,768,0,0,20)]:
    radius = min(w,h)*134/768
    assert radius < min(h/2-b,w/2-max(l,r))
print("PASS launch template, scale, sRGB, references and alpha")
