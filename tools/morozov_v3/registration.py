"""Five fictitious fleet marks. Original vector strokes in a 512px mip atlas."""
from PIL import Image,ImageDraw
glyphs={
'M':'09 00 25 40 49',
'K':'09 00/04 40/14 49',
'T':'00 40/20 29',
'X':'00 49/09 40',
'P':'09 00 30 41 43 34 04',
'A':'09 20 49/16 36',
'B':'00 09 39 48 46 35 05/00 30 41 43 35',
'1':'03 20 29',
'2':'01 10 30 41 43 07 09 49',
'3':'01 10 30 41 43 24 45 48 39 19 08',
'4':'30 06 46/40 49',
'5':'40 00 04 34 45 48 39 19 08',
'6':'40 10 01 08 19 39 48 45 34 04',
'7':'00 40 19',
'8':'14 03 01 10 30 41 43 34 14 05 08 19 39 48 45 34',
'9':'09 39 48 41 30 10 01 04 15 45'}
def letter(ch,x,y,w,h,line):
    for stroke in glyphs[ch].split('/'):
        draw.line([(x+w*int(p[0])/4,y+h*int(p[1])/9) for p in stroke.split()],21,line,joint='curve')
image=Image.new('L',(512,512),178)
draw=ImageDraw.Draw(image)
for row,number in enumerate(['K729MX','A642PT','T135KB','P367TA','M481XK']):
    y=9+100*row
    draw.rounded_rectangle((5,y,506,y+90),8,fill=232,outline=35,width=4)
    draw.line([(392,y),(392,y+90)],35,4)
    for k,c in enumerate(number):
        cap=15 if k in (0,4,5) else 0
        letter(c,34+k*58,y+10+cap,36,68-cap,8)
    for k,c in enumerate('51'):
        letter(c,415+42*k,y+10,26,45,7)
    for k,c in enumerate('MX'):
        letter(c,429+27*k,y+63,13,15,3)
    for x in (18,493):
        draw.ellipse((x-4,y+40,x+4,y+48),53)
image.save('assets/morozov_v3/registration.png')
