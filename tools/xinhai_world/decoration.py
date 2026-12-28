"""Original repeat prints. Coordinates are design units on a 512-square strip."""
from math import sin, cos, tau
from random import Random

from PIL import Image, ImageDraw

S = 3


class Print:
    def __init__(self, ground):
        self.image = Image.new('RGB', (512*S,512*S), ground)
        self.draw = ImageDraw.Draw(self.image)

    def stroke(self, points, color, width=1):
        self.draw.line([(x*S,y*S) for x,y in points], fill=color,
                       width=max(1,round(width*S)),joint='curve')

    def spot(self, x, y, radius, color):
        self.draw.ellipse(((x-radius)*S,(y-radius)*S,(x+radius)*S,(y+radius)*S),fill=color)

    def solid(self, points, color):
        self.draw.polygon([(x*S,y*S) for x,y in points], fill=color)

    def edge(self, y, ink):
        for dy,w in [(-23,5),(-16,1.8),(16,1.8),(23,5)]:
            self.stroke([(0,y+dy),(512,y+dy)],ink,w)
        for x in range(0,512,32):
            path = [(0,11),(25,11),(25,-4),(13,-4),(13,4),(18,4),
                    (18,1),(18,4),(13,4),(13,-4),(25,-4),(25,11),(32,11)]
            for sign in (-1,1):
                self.stroke([(x+(16+sign*(a-16)),y+b*sign) for a,b in path],ink,2.25)

    def finish(self):
        return self.image.resize((512,512),Image.Resampling.LANCZOS)


def blossom():
    # A russet branch, open five-petal flowers and buds. The ink lightens
    # through the paper, the collar and longitudinal stays are actual meshes.
    p = Print('#ec6530')
    ink, gold = '#7f2220','#ffcb69'
    rng = Random(97)
    for y in (44,468):
        p.edge(y,gold)
    for row in range(6):
        for col in range(-1,9):
            x,y = col*64+32*(row%2), 98+62*row
            for r in (6,13,20,27):
                p.stroke([(x+r*cos(a*.05),y-12*sin(a*.05)*r/27) for a in range(64)],'#cd4629',1.8)
    p.spot(317,204,97,'#ffba55')
    p.spot(317,204,92,'#ffa444')
    p.spot(317,204,87,'#ffd678')
    def twig(x,y,angle,length,w,level):
        a,b = x+cos(angle)*length,y+sin(angle)*length
        p.stroke([(x,y),(a,b)],ink,w)
        p.stroke([(x,y-2),(a,b-2)],'#4f2524',w*.34)
        if not level:
            if 19<a<493 and 80<b<410:
                r = rng.uniform(5,12)
                color = rng.choice(['#fff0c5','#ffcf83','#b81e15'])
                for i in range(5):
                    phi = i*tau/5+angle
                    p.spot(a+cos(phi)*r,b+sin(phi)*r,r*.79,color)
                p.spot(a,b,r*.55,'#9d2720')
                for j in range(5):
                    phi = j*tau/5+angle
                    p.spot(a+cos(phi)*r*.55,b+sin(phi)*r*.55,r*.117,'#fff2be')
            return
        twig(a,b,angle+rng.uniform(-.31,.27),length*.79,w*.72,level-1)
        twig(a,b,angle+rng.choice([-.97,.83]),length*.62,w*.59,level-1)
    twig(64,446,-1.10,118,18,6)
    twig(455,442,-2.19,100,13,5)
    # Brush silhouette of two swifts above the sun.
    for x,y,s in [(331,203,1.), (384,159,.55)]:
        p.solid([(x+s*a,y+s*b) for a,b in [(-68,-17),(-35,-14),(-4,1),(9,-11),(46,-27),
            (25,-6),(13,4),(24,6),(11,8),(9,12),(-5,13),(-30,31),(-20,13),(-46,14),
            (-17,7),(-41,-4)]], '#56242a')
    return p.finish()


def river():
    p = Print('#efe8ce')
    rng = Random(6)
    for j,ink in enumerate(['#adc4cd','#7e9fb6','#477399','#214579']):
        points = []
        for x in range(0,513,4):
            y = 204+j*38+36*sin(tau*x/256+j*1.78)+20*sin(tau*x/128+j)+8*sin(tau*x/32)
            if x not in (0,512):
                y += rng.uniform(-7,7)
            points.append((x,y))
        p.solid([*points,(512,345),(0,345)],ink)
        for x,y in points:
            if y>320: continue
            p.stroke([(x,y+1),(x-4,y+rng.uniform(4,34))],'#d6ded6',.8)
    for i in range(86):
        x,y = rng.randrange(492),rng.randrange(349,432)
        p.stroke([(x,y),(x+rng.randrange(4,31),y)],rng.choice(['#6c9dbd','#a9c0bd','#2c507a']),rng.random()*1.7+.4)
    dark = '#133869'
    for x,y in [(90,259),(120,242),(281,294),(302,279),(478,300)]:
        for h in range(7):
            p.stroke([(x,y-7),(x,y-82)],dark,3)
            p.solid([(x-h*3,y-64+h*9),(x,y-85+h*9),(x+h*3,y-64+h*9),(x,y-68+h*9)],dark)
    for x,y in [(201,241),(405,294)]:
        p.solid([(x-11,y),(x+11,y),(x+7,y-70),(x-8,y-70)],dark)
        for i in range(4):
            w = 28-i*4
            a = y-16-i*17
            p.solid([(x-w,a-5),(x-w+6,a-2),(x,a-17),(x+w-6,a-2),(x+w,a-5),
                     (x+w-4,a+2),(x-w+4,a+2)],dark)
            p.stroke([(x-4,a+5),(x+4,a+5)],'#a5c5d7',2)
        p.stroke([(x,y-70),(x,y-96)],dark,2)
    for x,y in [(340,106),(391,123),(366,142)]:
        p.stroke([(x-17,y-6),(x-6,y-3),(x,y+4),(x+8,y-3),(x+20,y-5)],dark,2)
    for y in (40,472):
        p.edge(y,dark)
    return p.finish()


def clock():
    p = Print('#efe8cb')
    ink = '#172d3c'
    for r,c in [(255,ink),(247,'#d8b780'),(244,ink),(240,'#efe8cb'),(140,'#bba776'),(138,'#f9f1d6')]:
        p.spot(256,256,r,c)
    for i in range(60):
        a = tau*i/60
        def at(r):
            return (256+r*sin(a),256-r*cos(a))
        p.stroke([at(232),at(190 if i%5==0 else 216)],ink,11 if i%5==0 else 3)
        if i%5==0:
            p.spot(*at(165),9 if i%15==0 else 4,'#b23423' if i%15==0 else ink)
    for y,w in [(167,87),(171,99),(205,43)]:
        p.stroke([(256-w/2,y),(256+w/2,y)],ink,2.5)
    # Wing motif repeated on the station shoes.
    p.solid([(211,181),(252,188),(256,181),(260,188),(301,181),(256,201)],ink)
    return p.finish()


def brocade():
    # Two half-repeat weft rows. Embroider a river wave around a plum floret.
    p = Print('black')
    for x,y in [(256,256),(0,0),(0,512),(512,0),(512,512)]:
        for r,w,c in [(250,10,'#787878'),(225,6,'#dbdbdb'),(188,3,'#777777')]:
            arc = [(x+r*cos(t)*(.84+.16*cos(4*t)),y+r*sin(t)*(.84+.16*cos(4*t)))
                   for t in (tau*j/128 for j in range(129))]
            p.stroke(arc,c,w)
        for j in range(5):
            a = tau*j/5.
            p.stroke([(x+cos(a)*(63+41*cos(t))-sin(a)*29*sin(t),
                       y+sin(a)*(63+41*cos(t))+cos(a)*29*sin(t))
                      for t in (tau*k/32 for k in range(33))],'#cfcfcf',8)
            p.spot(x+52*cos(a),y+52*sin(a),9,'#9c9c9c')
        p.spot(x,y,14,'#ffffff')
    return p.finish()
