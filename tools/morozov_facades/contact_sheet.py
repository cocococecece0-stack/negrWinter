"""Assemble Cycles' four independent linear AO receivers into one editable 1K sheet."""
from pathlib import Path
import subprocess
import sys
from atlases import sheet

src = Path(sys.argv[1]).resolve(strict=True)
assert subprocess.check_output(["magick","identify","-format","%wx%h",str(src)]) == b"1024x1024"
layers = []
for i, label in enumerate(("sill", "parapet", "pier", "canopy")):
    x, y = (i%2)*512, (i//2)*512
    # These are scalar visibility data. Do not apply a display transform.
    pixels = subprocess.check_output([
        "magick",str(src),"-crop",f"512x512+{x}+{y}","+repage","-strip",
        "-blur","0x1.35","-quality","94","jpg:-",
    ])
    layers.append((label,x,y,512,512,pixels))
sheet("bay_ao",1024,1024,layers,"Linear contact occlusion baked with Blender Cycles. UV receivers in modules.py.")
