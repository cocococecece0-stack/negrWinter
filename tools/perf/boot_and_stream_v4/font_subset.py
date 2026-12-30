"""Rebuild the optional Xinhai signage island from Debian fonts-noto-cjk, never a network dependency."""
import hashlib
import sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

root=Path(__file__).resolve().parents[3]
src=Path(sys.argv[1]) if len(sys.argv)>1 else Path('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc')
assert hashlib.sha256(src.read_bytes()).hexdigest()=='b76b0433203017ca80401b2ee0dd69350349871c4b19d504c34dbdd80541690a'
font=TTFont(src,fontNumber=2,recalcTimestamp=False)
assert font['name'].getDebugName(1)=='Noto Sans CJK SC'
options=subset.Options()
options.name_IDs=[0,1,2,3,4,5,6,13,14]
ss=subset.Subsetter(options)
chars=' 山川水江船厂茶新海'
ss.populate(text=chars)
ss.subset(font)
family='Winter Harbor Signs'
ps='WinterHarborSigns-Regular'
name=font['name']
for n in name.names:
    if n.nameID in (1,3,4,6):
        n.string=({1:family,3:ps+' 1.0',4:family+' Regular',6:ps}[n.nameID]).encode(n.getEncoding())
cff=font['CFF '].cff
top=cff.topDictIndex[0]
cff.fontNames=[ps]
top.FamilyName=family
top.FullName=family+' Regular'
for i,fd in enumerate(top.FDArray):
    fd.FontName=ps+'-'+str(i)
assert set(map(ord,chars))<=font.getBestCmap().keys()
font.save(root/'native/core/boot/harbor.otf')
