extends RefCounted
## Single metric frame for the atlas, landscape, crossings and saved addresses.
## Legacy game logic and physics remain in the currently occupied city chart.
const SHIFT := [Vector3.ZERO,Vector3(-10600,-32,8100),Vector3(-8500,-32,7550),Vector3(-10000,68,3000)]
const CITY := [Rect2(-3050,-2050,8100,8100),Rect2(-3650,7050,2100,2100),Rect2(3250,7200,500,700),Rect2(5950,2900,350,250)]
const WORLD := Rect2(-4950,-2650,12000,12000)
const SEA := -32.68
const SIZE := 200
const LANDMARKS := ["Солёный мост","Волчий Клык","Протока","Змеиный перевал","Восточная дамба","Врата","Маяк","Старый разъезд","РЛС","Затон","Тропа каменотёсов","Приморская","Верхняя"]
static var data: Resource
static var ecology: PackedByteArray
static var heights: PackedByteArray
static var tracks: Array[PackedVector3Array]=[]
static var bridges: Array[PackedByteArray]=[]
static var widths: PackedFloat32Array
static var bins: Dictionary={}

static func key(q: Vector2) -> Vector2i: return Vector2i(((q+Vector2.ONE*50.)/SIZE).floor())
static func origin(k: Vector2i) -> Vector2: return Vector2(k)*SIZE-Vector2.ONE*50.
static func xz(p: Vector3) -> Vector2: return Vector2(p.x,p.z)
static func chart(index: int) -> int: return maxi(0,index-7)
static func address(p: Vector3, index: int) -> Vector3: return p+SHIFT[chart(index)]
static func inside(q: Vector2) -> int:
	for i in 4:
		if CITY[i].has_point(q): return i
	return -1

static func margin(q: Vector2,i: int) -> float:
	var delta: Vector2 = (q-CITY[i].get_center()).abs()-CITY[i].size*.5
	return maxf(delta.x,delta.y)

static func prepare():
	if data: return
	data=load("res://native/country/basin.res")
	heights=data.get_meta("heights")
	ecology=data.get_meta("habitat")
	for line in data.get_meta("network"):
		var path:=PackedVector3Array()
		var span:=PackedByteArray()
		var idx:=tracks.size()
		for point in line[2]:
			var v:=Vector3(point[0],point[1],point[2])
			if path.size():
				var k:=key(xz((path[-1]+v)*.5))
				if not bins.has(k): bins[k]=[]
				bins[k].append(Vector2i(idx,path.size()-1))
			path.append(v)
			span.append(int(point[3]))
		tracks.append(path)
		widths.append(line[1])
		bridges.append(span)
	_verges()

static func sample(x:int,z:int) -> float:
	var ix:=clampi((x+4950)/5,0,2400)
	var iz:=clampi((z+2650)/5,0,2400)
	return heights.decode_u16(2*(iz*2401+ix))*.025-256.

static func height(q: Vector2) -> float:
	var x:=floori(q.x/5.)*5
	var z:=floori(q.y/5.)*5
	var t:=(q-Vector2(x,z))*.2
	return lerpf(lerpf(sample(x,z),sample(x+5,z),t.x),lerpf(sample(x,z+5),sample(x+5,z+5),t.x),t.y)

static func surface(p: Vector2) -> float:
	var k:=key(p)
	var y:=height(p)
	for i in range(-1,2):
		for j in range(-1,2):
			for e:Vector2i in bins.get(k+Vector2i(i,j),[]):
				var u:=tracks[e.x][e.y]
				var v:=tracks[e.x][e.y+1]
				var a:=xz(u)
				var b:=xz(v)
				var c:=Geometry2D.get_closest_point_to_segment(p,a,b)
				if c.distance_to(p)<widths[e.x]*.5:
					y=maxf(y,lerpf(u.y,v.y,a.distance_to(c)/maxf(.001,a.distance_to(b))))
	return y


# Powder retention, soil moisture, stand potential and concavity. The same
# sample is used on either side of a stream seam, on the map and for roots.
static func field(x:int,z:int) -> Color:
	var k:=4*(clampi((x+4950)/10,0,1200)+1201*clampi((z+2650)/10,0,1200))
	return Color(ecology[k]/252.,ecology[k+1]/252.,ecology[k+2]/252.,ecology[k+3]/252.)

static func habitat(x:int,z:int) -> Color:
	var a:=field(x,z)
	if x%10: a=a.lerp(field(x+5,z),.5)
	if z%10==0: return a
	var b:=field(x,z+5)
	if x%10: b=b.lerp(field(x+5,z+5),.5)
	return a.lerp(b,.5)

# Match join()'s anti-diagonal instead of bilinear interpolation. A stem
# lands on the visible triangle even on a folded talus fan.
static func floor_at(q:Vector2,lod:=5) -> float:
	var a:=(q/float(lod)).floor()*lod
	var s:=(q-a)/lod
	var x:=int(a.x)
	var z:=int(a.y)
	var b:=sample(x+lod,z)
	var c:=sample(x,z+lod)
	if s.x+s.y<=1.: return sample(x,z)*(1.-s.x-s.y)+b*s.x+c*s.y
	return sample(x+lod,z+lod)*(s.x+s.y-1.)+b*(1.-s.y)+c*(1.-s.x)

# Small road stencil instead of a nearest-neighbour search over 9 sectors
# for every stem. Values are immutable before the first worker starts.
static var easement:Dictionary={}
static func _verges():
	for id in tracks.size():
		for i in range(tracks[id].size()-1):
			var a:=xz(tracks[id][i])
			var b:=xz(tracks[id][i+1])
			var key0:=Vector2i(((a+b)/40.).floor())
			for dz in range(-2,3):
				for dx in range(-2,3):
					var bucket:=key0+Vector2i(dx,dz)
					var p:=(Vector2(bucket)+Vector2(.5,.5))*20.
					if p.distance_squared_to(a)>47.*47.: continue
					if not easement.has(bucket): easement[bucket]=PackedVector4Array()
					easement[bucket].append(Vector4(a.x,a.y,widths[id]*.5,tracks[id][i].y))

static func shoulder(q:Vector2,h:float) -> float:
	var near:=26.
	for d:Vector4 in easement.get(Vector2i((q/20.).floor()),[]):
		if h<d.w-29.: continue
		var r:=Vector2(d.x,d.y).distance_to(q)-d.z
		if r<near: near=r
	return near

# Clearance includes the rear window, front steps and interaction pad.
const Compounds=preload("compounds.gd")
const YARDS=[Vector2(-1234,6232),Vector2(-1209,6228),Vector2(-1187,6244),Vector2(-1202,6274),Vector2(-1231,6270),
	Vector2(1059,8180),Vector2(1032,8197),Vector2(5990,4090),Vector2(5967,4075),Vector2(5746,2636),
	Vector2(148,7180),Vector2(144,7158),Vector2(214,7164),Vector2(222,7194),Vector2(131,7217)]
static func pad(q:Vector2) -> float:
	var dist:=1600.
	for centre:Vector2 in YARDS: dist=minf(dist,centre.distance_squared_to(q))
	return minf(sqrt(dist),Compounds.clearance(q))
