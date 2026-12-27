"""Four-metre shuttered concrete relief. CC0 original layer over grey_plaster.
Pillow, run from the Godot project directory. Values are linear heights.
"""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

root = Path("assets/xinhai")
root.mkdir(parents=True, exist_ok=True)
rng = Random(771)
tile = Image.new("L", (4096,4096), 56)
pen = ImageDraw.Draw(tile)
for row in range(4):
    for col in range(2):
        x, y = col*2048, row*1024
        value = rng.randrange(165,185)
        for inset, tone in [(2,85),(4,108),(5,123),(6,131),(7,151),(9,value)]:
            pen.rectangle((x+inset,y+inset,x+2047-inset,y+1023-inset),tone)
        for u in [264, 1024, 1784]:
            for v in [192, 832]:
                for r, z in [(23,147),(21,196),(18,126),(17,76),(14,91),(11,114)]:
                    pen.ellipse((x+u-r,y+v-r,x+u+r,y+v+r),z)
        # Shrinkage chips along form edges and entrained-air voids.
        for i in range(86):
            u = x+rng.randrange(29,2019)
            v = y+rng.choice([9,1015])
            length = rng.randrange(3,28)
            pen.polygon([(u-length,v),(u,v+rng.randrange(-14,15)),(u+9,v)],rng.randrange(93,157))
        for i in range(265):
            u = x+rng.randrange(17,2031)
            v = y+rng.randrange(17,1007)
            r = rng.choice([1,2,2,3,5])
            pen.ellipse((u-r,v-r,u+r,v+r),rng.randrange(97,158))
        if row % 2 == col:
            u, v = rng.randrange(200,1800), 9
            for i in range(80):
                a, b = u+rng.randint(-13,13), v+rng.randint(2,13)
                pen.line((x+u,y+v,x+a,y+b), 103+i//2, width=2 if i<32 else 1)
                u, v = a,b
tile.save(root/"lock_cast_4k.png", optimize=True)
tile.resize((1024,1024), Image.Resampling.LANCZOS).save(root/"lock_cast_1k.png", optimize=True)
