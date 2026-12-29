extends SceneTree
## Independent check against the pre-merge seed order and the municipal bounds.
const Plan = preload("res://native/horizon/parcel.gd")
const Registry = preload("res://native/morozov_districts.gd")
var ids := {}
var totals := {}
var venues := 0
var galleries := 0

func _initialize():
	call_deferred("_run")

func _run():
	for territory in [Rect2i(-30,-20,81,81),Rect2i(70,-10,21,21),Rect2i(118,-3,5,7)]:
		var before := ids.size()
		for x in range(territory.position.x,territory.end.x):
			for z in range(territory.position.y,territory.end.y):
				_cell(Vector2i(x,z))
		var count := ids.size()-before
		print("SURVEY ",territory," buildings ",count)
		if territory.position.x==-30: assert(count==22381)
		if territory.position.x==118: assert(count==140)
	for court in 3:
		for side in [-1,1]:
			for i in 4: _record(Plan.pier(court,side,i),15+court)
	print("DISTRICTS ",totals," galleries ",galleries," venues ",venues)
	assert(galleries==137 and venues==4)
	print("SURVEY_PASS")
	quit()

func _record(lot: Plan.Lot, district: int):
	assert(not ids.has(lot.id))
	ids[lot.id] = true
	assert(lot.bounds.has_point(lot.position()+Vector3.UP*lot.extent.y))
	assert(lot.bearing.determinant()>.999)
	totals[district] = totals.get(district,0)+1

func _cell(k: Vector2i):
	var lots := Plan.survey(k)
	assert(lots.size()==4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8831 + k.x*997 + k.y*7919
	for j in 4:
		var lot := lots[j]
		var sx := -1 if j<2 else 1
		var sz := -1 if j%2==0 else 1
		var area := lot.district
		assert(lot.id==Vector3i(k.x,k.y,j))
		if area<8:
			var w := rng.randf_range(17.,24.)
			var d := rng.randf_range(15.,24.)
			var h := 3.15*(int(Registry.HEIGHTS[area])+rng.randi_range(0,3))
			assert(lot.tone==Color(Registry.COLORS[area]).lightened(rng.randf_range(0.,.23)))
			assert(lot.extent==Vector3(w,h,d))
			assert(lot.base==Vector3(sx,0,sz)*(35. if k==Vector2i.ZERO else 29.))
			assert(lot.built()==(not ((area==3 and sz<0) or (area==7 and sx>0))))
		elif area==8:
			var zone := Plan.zone(k)
			var d := Plan.Business.lot(k,zone,sx,sz,rng)
			assert(lot.extent==Vector3(d.x,d.z,d.y))
			assert(lot.built()==(zone!=2 or sx!=sz))
			if lot.kind==Plan.Use.GALLERY and absf(lot.position().x-8000)<999. and absf(lot.position().z)<999.: galleries += 1
			venues += int(lot.kind==Plan.Use.VENUE)
			area += zone
		else:
			assert(is_equal_approx(lot.extent.y,rng.randi_range(8,26)*3.15))
			assert(lot.style==Plan.Canal.style(k-Vector2i(120,0),j))
			assert(lot.base==Vector3(sz*26.,0,sx*(35. if k.y==0 else 26.)))
			area = 12+int(k.y<=-2)+2*int(k.y>=2)
		# Same centre-in-bounds rule as the historic renderer census.
		var pos := lot.position()
		if lot.district<8 and not Rect2(-3000,-2000,8000,8000).has_point(Vector2(pos.x,pos.z)): continue
		if lot.district==8 and not Rect2(7000,-1000,2000,2000).has_point(Vector2(pos.x,pos.z)): continue
		if lot.built(): _record(lot,area)
