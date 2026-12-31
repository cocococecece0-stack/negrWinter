extends Resource
## Data only. The authority selects a front. No RNG and no clock here.
const GROUPS={"*":"MOROZOV AURELIA XINHAI NOCTIS CORRIDORS ATLAS","north":"MOROZOV CORRIDORS","sea":"AURELIA CORRIDORS XINHAI","high":"NOCTIS ATLAS","canal":"XINHAI CORRIDORS"}
const FIELDS=["id","area","seconds","degrees","ice","cloud","density","range","speed","bearing","gust","rain","snow","hail","warm","energy","lamp","event"]
@export var records:Array=[]
var table:Dictionary={}

func validate()->bool:
	table.clear()
	for row in records:
		if row.size()!=FIELDS.size() or not GROUPS.has(row[1]) or table.has(row[0]): return false
		var p:Dictionary={}
		for i in FIELDS.size():
			var value=row[i]
			if i>=2 and i<=16:
				if not is_finite(float(value)): return false
				value=float(value)
				var bounds:Vector2={2:Vector2(30,180),3:Vector2(-60,55),8:Vector2(0,35),9:Vector2(0,360)}.get(i,Vector2(0,1))
				if value<bounds.x or value>bounds.y: return false
			p[FIELDS[i]]=value
		p.wind=Vector2.from_angle(deg_to_rad(p.bearing))*p.speed
		p.air=Vector4(p.cloud,p.rain,p.snow,1.-p.range)
		p.coupling=clampf((p.rain+p.snow+p.hail)*p.gust,0.,1.)
		p.sound=Vector3(p.speed/35.,p.rain,p.hail)
		table[p.id]=p
	return table.size()>=20

func weight(id:String,zone:String,winter:float,night:float)->float:
	if not table.has(id): return 0.
	var p:Dictionary=table[id]
	if not zone in GROUPS[p.area].split(" "): return 0.
	var hour:=1.
	if p.event in ["moon","milky","shooting","aurora","fireflies"]: hour=night
	if p.event in ["rainbow","eclipse"]: hour=1.-night
	var season:=1.
	if p.degrees<0: season=.14+.86*winter
	elif p.degrees>13: season=1.-.83*winter
	return clampf(hour*season,0.,1.)
