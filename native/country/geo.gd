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
