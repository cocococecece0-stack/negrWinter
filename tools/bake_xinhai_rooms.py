"""Original interior light masks for the lock windows. Run with Pillow from the project root."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

root = Path("assets/xinhai")
root.mkdir(exist_ok=True, parents=True)
atlas = Image.new("L", (4096, 4096))
rng = Random(120)
for i in range(16):
    room = Image.new("L", (1024, 1024), 32)
    draw = ImageDraw.Draw(room)
    rect = draw.rectangle
    # Indirect light on the far wall. Dark edges where returns meet ceiling and floor.
    for j in range(32):
        rect((j*4, j*4, 1023-j*4, 1023-j*4), 36+j*2)
    rect((48, 88, 976, 114), 27)
    rect((58, 869, 966, 916), 16)
    # Alternating shop displays, bookcases, framed prints and blinds.
    if i % 4 < 2:
        for x in (96, 601):
            rect((x, 225, x+326, 884), 23)
            for y in (370, 531, 692, 853):
                rect((x+11, y-142, x+315, y), 62)
                rect((x+12, y-142, x+314, y-137), 178)
                for col in range(7):
                    t = x+20+col*41
                    h = rng.randrange(61, 125)
                    if rng.random() < .67:
                        rect((t, y-h, t+36, y), rng.choice([13, 35, 107, 139]))
                        rect((t+3, y-h+13, t+32, y-h+17), 78)
                    else:
                        draw.ellipse((t, y-61, t+35, y), 128)
                        rect((t+11, y-h, t+26, y-32), 128)
    else:
        for x in range(130, 850, 265):
            rect((x, 250, x+201, 601), 21)
            rect((x+8, 258, x+193, 593), 161)
            draw.ellipse((x+37, 301, x+151, 415), 65)
            draw.polygon([(x+17, 554), (x+135, 352), (x+183, 564)], 42)
        for y in range(91, rng.choice([180, 311, 508]), 21):
            rect((41, y, 983, y+11), 27)
        for x in (180, 540):
            draw.rounded_rectangle((x, 694, x+282, 864), 28, 33)
            rect((x+12, 709, x+268, 789), 54)
    for x in ([502] if i % 3 else [300, 500, 700]):
        y = rng.randrange(202, 421)
        rect((x-3, 0, x+3, y), 18)
        draw.ellipse((x-62, y-93, x+62, y+93), 250)
        for d in range(-70, 71, 20):
            w = round(61*(1-(d/94)**2)**.5)
            rect((x-w, y+d, x+w, y+d+2), 164)
        rect((x-19, y+91, x+19, y+103), 28)
    for edge in (0, 1):
        for j in range(rng.randrange(3, 11)):
            t = j*19 if not edge else 1005-j*19
            rect((t, 0, t+18, 966), 51)
            rect((t, 0, t+6, 966), 29)
    atlas.paste(room, ((i%4)*1024, (i//4)*1024))
atlas.save(root/"lock_rooms_4k.png", optimize=True)
atlas.resize((1024, 1024), Image.Resampling.LANCZOS).save(root/"lock_rooms_1k.png", optimize=True)
