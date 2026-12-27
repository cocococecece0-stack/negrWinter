"""Original brass inlay height plate. Run from the Godot project root with Pillow."""
from pathlib import Path
from math import cos, sin, pi
from PIL import Image, ImageDraw

out = Path("assets/xinhai")
out.mkdir(exist_ok=True)
plate = Image.new("L", (4096, 4096), 29)
pen = ImageDraw.Draw(plate)
# Interlocking fish scales, chased edges and an eight-petal rosette.
for row in range(-1, 9):
    for col in range(-1, 5):
        x = 1024 * col + (row % 2) * 512
        y = 512 * row
        pen.ellipse((x-512,y-512,x+512,y+512), fill=31)
        for radius, tone, width in [(510, 97, 6), (501, 224, 11), (486, 137, 6),
                                    (467, 194, 9), (445, 106, 4), (228, 167, 11),
                                    (214, 237, 5), (71, 242, 12)]:
            pen.ellipse((x-radius,y-radius,x+radius,y+radius), outline=tone, width=width)
        for n in range(16):
            a = n * pi / 8
            def polar(rad, offset=0):
                return round(x + rad*cos(a+offset)), round(y + rad*sin(a+offset))
            pen.polygon([polar(248),polar(346,.113),polar(419),polar(346,-.113)],
                        fill=86, outline=207, width=9)
            pen.line((polar(276),polar(391)), fill=185, width=7)
            if n % 2 == 0:
                pen.polygon([polar(79),polar(142,.248),polar(197),polar(142,-.248)],
                            fill=161, outline=233, width=7)
# The output wraps in both dimensions. Save the phone version from this master.
for k in [4, 1]:
    dest = out / f"river_inlay_{k}k.png"
    plate.resize((k*1024, k*1024), Image.Resampling.LANCZOS).save(dest, optimize=True)
