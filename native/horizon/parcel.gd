extends RefCounted
## One lot survey, in metres. Never reseed the gameplay RNG or infer a floor
## from a decorative mesh. The last two kinds reserve land without a tower.
const Winter = preload("res://native/morozov_facades/library.gd")
const Business = preload("res://native/aurelia_skyline.gd")
const Canal = preload("res://native/xinhai_blocks.gd")
const CENTERS := [Vector2i(0,0),Vector2i(-20,0),Vector2i(20,0),Vector2i(40,0),Vector2i(-20,40),Vector2i(0,40),Vector2i(20,40),Vector2i(40,40),Vector2i(80,0),Vector2i(120,0),Vector2i(160,0)]
const HEIGHTS := [5,3,2,3,6,10,4,2,24]
const COLORS := ["88919b","a57961","805f53","557583","acaca0","6e8196","75756e","879996","4f7892"]
const PITCH := 3.15
enum Use { SOLID, ARCADE, VENUE, GALLERY, FERRY, CLOISTER, CARGO, RUNWAY, PERGOLA }

class Lot:
	var id: Vector3i # global 100 m cell + corner, invariant across every LOD
	var district: int
	var kind: int
	var style: int
	var base: Vector3 # local plan centre, Y=0
	var extent: Vector3 # width, full height to main cornice, depth
	var tone: Color
	var finish: Color # including original opaque facade ID
	var turn: int
	var seed: int
	var floors: int
	var rise: float
	var entrance: bool
	var bounds: AABB # conservative world-space envelope, including crown
	var bearing: Basis
	var street_bays: int
	var frontage: int # in-block order, shared by near works and sector outlines

	func built() -> bool:
		return kind<Use.CARGO

	func position() -> Vector3:
		return Vector3(id.x*100.,0.,id.y*100.)+base

	func datum() -> float:
		if kind==Use.FERRY: return 6.
		return 5. if kind in [Use.VENUE,Use.ARCADE,Use.GALLERY] else 0.

	func finalize():
		floors = roundi(extent.y/PITCH)
		# Rotate whole runs, then interleave the two frontages on each street.
		# No extra calls into the game's random generator.
		var street := hash(Vector2i(floori(id.x*.5),id.y))
		frontage = (street+id.x+3*id.z+district)&3
		bearing = Basis(Vector3.UP,turn*PI*.5)
		entrance = kind in [Use.VENUE,Use.GALLERY,Use.FERRY,Use.CLOISTER]
		var envelope := extent+Vector3(4.,rise+.25,4.)
		bounds = AABB(position()-Vector3(envelope.x*.5,.1,envelope.z*.5),envelope)

static func district(key: Vector2i) -> int:
	if key.x>140: return 10
	if key.x>105: return 9
	if key.x>65: return 8
	return [1,0,2,3,4,5,6,7][clampi(floori((key.x+30)*.05),0,3)+4*int(key.y>=20)]

static func zone(key: Vector2i) -> int:
	return int(key.x>=82)+2*int(key.y>=2)

static func survey(key: Vector2i) -> Array[Lot]:
	var out: Array[Lot] = []
	var area := district(key)
	if area==10: return out
	var rng := RandomNumberGenerator.new()
	rng.seed = 8831+key.x*997+key.y*7919
	# Preserve all FOUR draws, even for an empty cargo apron or runway.
	for index in 4:
		var x := 1 if index&2 else -1
		var z := 1 if index&1 else -1
		if area==9: # The canal is authored in bank-major order.
			x = 1 if index&1 else -1
			z = 1 if index&2 else -1
		var r := Lot.new()
		r.id = Vector3i(key.x,key.y,index)
		r.turn = (0 if x<0 else 3) if z<0 else (1 if x<0 else 2)
		r.seed = hash(Vector3i(key.x,key.y,r.turn))
		r.district = area
		r.base = Vector3(x,0,z)*(35. if key==Vector2i.ZERO else 29.)
		if area<8: _winter(r,key,x,z,rng)
		elif area==8: _business(r,key,x,z,rng)
		else: _canal(r,key,x,z,rng)
		r.finalize()
		out.append(r)
	return out

static func _winter(r: Lot, key: Vector2i, x: int, z: int, rng: RandomNumberGenerator):
	var w := rng.randf_range(17,24)
	var d := rng.randf_range(15,24)
	var a := r.district
	r.extent = Vector3(w,PITCH*(HEIGHTS[a]+rng.randi_range(0,3)),d)
	r.tone = Color(COLORS[a]).lightened(rng.randf_range(0.,.23))
	if a==7 and x>0: r.kind = Use.RUNWAY
	if a==3 and z<0: r.kind = Use.CARGO
	r.style = Winter.scheme(key,r.base)
	r.finish = Winter.finish(key,r.base,a,r.tone,Winter.North.side_at(Vector3(key.x*100.,0,key.y*100.),r.base) if a==0 else -1,r.seed%2)
	r.street_bays = 6
	var scale := .87+.046*((r.seed>>2)%7)
	r.rise = [4.84,4.4,3.94,3.7,3.7,12.2,8.56,5.25][a]*scale+(7.84 if a==5 else 0.)+.25

static func _business(r: Lot, key: Vector2i, x: int, z: int, rng: RandomNumberGenerator):
	var a := zone(key)
	var dim := Business.lot(key,a,x,z,rng)
	r.extent = Vector3(dim.x,dim.z,dim.y)
	r.tone = Business.TONES[a].lightened(dim.w)
	r.finish = r.tone
	r.style = Business.style(key,x,z)
	r.street_bays = preload("res://native/aurelia_art/envelope.gd").divisions(a,r.style)
	if x==-1 and z==1 and key==Business.ANCHORS[a]: r.kind = Use.VENUE
	elif a==2 and x==z: r.kind = Use.PERGOLA
	elif x==1 and z==(-1 if a==2 else 1) and posmod(key.x+key.y,3)==0: r.kind = Use.GALLERY
	elif a==1 or (a==0 and x==z): r.kind = Use.ARCADE
	r.rise = 38. if key==Business.ANCHORS[a] and x==1 and z==-1 else (r.style+1)*PITCH+6.

static func _canal(r: Lot, key: Vector2i, x: int, z: int, rng: RandomNumberGenerator):
	var cell := key-Vector2i(120,0)
	r.base = Vector3(x*26.,0,z*(35. if cell.y==0 else 26.))
	r.extent = Vector3(26.,rng.randi_range(8,26)*PITCH,20.)
	r.style = Canal.style(cell,r.id.z)
	r.tone = Canal.TONES[r.style]
	r.finish = r.tone
	r.finish.a = float(r.style+1)/8.
	r.rise = Canal.rise(r.style)+3.
	r.street_bays = 6
	r.turn = 2 if z>0 else 0
	var port := cell.x+1
	if cell.y==0 and x==1 and port>=0 and port<4 and z==(1 if port%2==1 else -1): r.kind = Use.FERRY

static func pier(court: int, side: int, j: int) -> Lot:
	var r := Lot.new()
	r.id = Vector3i(160+court,0,j+4*int(side>0))
	r.district = 10
	r.kind = Use.CLOISTER
	r.base = Vector3(17.*side,0,5.+11.*j)
	r.extent = Vector3(3.,12.+(j+court*2)%4*5.,4.)
	r.style = court
	r.tone = Color("282637")
	r.finish = r.tone
	r.street_bays = 2
	r.turn = -side
	r.rise = 8.8
	r.finalize()
	return r
