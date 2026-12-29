extends SceneTree
## Count records produced by the real sector builder. A recipe is counted
## only if a transform for this exact centre exists in the matching batch.
const H = preload("res://native/horizon/stream.gd")
const P = preload("res://native/horizon/parcel.gd")
const C = preload("res://native/noctis_architecture.gd")
var ids := {}
var records := {}
var variants := {}
var masts := 0
var glazed := 0
var galleries := 0
var freight := 0

func _initialize():
	call_deferred("_run")

func _at(cell: H.Sector, slot: int, p: Vector3) -> bool:
	if not cell.boxes.has(slot): return false
	var a: PackedFloat32Array = cell.boxes[slot]
	assert(a.size()%12==0)
	for j in range(0,a.size(),12):
		var q := Vector3(a[j+3],a[j+7],a[j+11])
		if q.distance_to(p)<.006: return true
	return false

func _mark(r: P.Lot, zone: int, installed: bool, profile: bool, signature: int):
	assert(not ids.has(r.id))
	ids[r.id] = true
	var row: Array = records[zone]
	row[0] += 1
	row[1+r.frontage] += 1
	row[5] += int(installed)
	row[6] += int(profile)
	variants[zone][signature] = true
	if r.kind==P.Use.GALLERY: galleries += 1
	if r.kind==P.Use.FERRY: freight += 1

func _check(k: Vector2i):
	var cell := H.Sector.new()
	cell.make(k,null)
	var other := P.survey(k)
	for r in cell.lots:
		if not r.built(): continue
		var p := r.position()
		if cell.area<8 and not Rect2(-3000,-2000,8000,8000).has_point(Vector2(p.x,p.z)): continue
		if cell.area==8 and not Rect2(7000,-1000,2000,2000).has_point(Vector2(p.x,p.z)): continue
		var twin := other[r.id.z]
		assert(twin.id==r.id and twin.seed==r.seed and twin.bearing==r.bearing)
		assert(twin.frontage==r.frontage and twin.extent==r.extent and twin.style==r.style)
		if cell.area==9:
			var zone := H.Bund.zone(k.y)
			var rib := _at(cell,H.FOLDED+24+zone,p+Vector3.UP*12.51)
			var cap := _at(cell,H.BANK+zone*2+r.frontage%2,p+Vector3.UP*(r.extent.y-.09))
			assert(rib==(r.frontage!=0))
			assert(cap==(k!=P.CENTERS[9]))
			_mark(r,zone+12,rib,cap,r.style*4+r.frontage)
			continue
		var zone := cell.area if cell.area<8 else 8+P.zone(k)
		var offset := 3.15 if zone<8 else 6.3
		var skip := zone==0 and k.x==0 and k.y in [0,1]
		var key := (H.EDGE if r.frontage==0 else H.RETURN)+zone
		if r.frontage>1: key = H.FOLDED+zone*2+r.frontage-2
		var on_wall := _at(cell,key,p+Vector3.UP*(offset-.09))
		assert(on_wall!=skip)
		var cap := false
		if zone<8:
			var roof := p+Vector3.UP*(r.extent.y+.16+(7.84 if zone==5 else 0.))
			cap = _at(cell,H.ATTIC+zone,roof)
			if zone!=1: assert(cap==(r.frontage==3 and not skip))
			if zone==5:
				var lift := .87+.046*((r.seed>>2)%7)
				var group := H.Streets.head(r.seed)
				assert(_at(cell,H.MOUNT+group,roof+Vector3.UP*(2.71*lift)))
				masts += int(group==0)
		else:
			var q := p+Vector3(signf(r.base.x)*.55*r.style,r.extent.y+r.style*3.15+3.057,signf(r.base.z)*.46*r.style)
			cap = _at(cell,H.CREST+zone-8,q)
			var landmark: bool = k==P.Business.ANCHORS[zone-8] and r.id.z==2
			assert(cap==(r.frontage in [0,3] and not landmark))
		if r.frontage>=2 and on_wall: glazed += 1
		_mark(r,zone,on_wall and r.frontage>=2,cap,key if on_wall else -1)

func _court(court: int):
	var body := Node3D.new()
	C.court(body,court)
	var v: PackedVector3Array = body.get_node("CourtArcades").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side in [-1,1]:
		for j in 4:
			var r := P.pier(court,side,j)
			var root_y := r.extent.y+.62
			var crest := 0.
			for a in v:
				if absf(a.z-r.base.z)<1.99 and absf(a.x-r.base.x)<1.43:
					crest = maxf(crest,a.y-root_y)
			assert(crest>6. and crest<8.2)
			_mark(r,15+court,true,true,roundi(crest*100.))
	body.free()

func _run():
	for area in 18:
		records[area] = [0,0,0,0,0,0,0]
		variants[area] = {}
	for rect in [Rect2i(-30,-20,81,81),Rect2i(70,-10,21,21),Rect2i(118,-3,5,7)]:
		for x in range(rect.position.x,rect.end.x):
			for z in range(rect.position.y,rect.end.y):
				_check(Vector2i(x,z))
	for i in 3: _court(i)
	assert(ids.size()==23950 and galleries==137 and freight==4)
	print("COUNTS total / frontage 0 1 2 3 / new upper order / new silhouette / profiles")
	for area in 18:
		var n: int = variants[area].size()
		print("COVER ",area," ",records[area]," ",n)
		assert(n>=(4 if area<15 else 3))
		assert(records[area][5]>0 and records[area][6]>0)
	print("COVERAGE_PASS unique=",ids.size()," M+A folded=",glazed," broadcast=",masts," galleries=",galleries," ferries=",freight)
	quit()
