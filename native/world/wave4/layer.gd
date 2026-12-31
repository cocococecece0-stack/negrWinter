extends "appearance.gd"
const W=A.W
const G=A.G
var records:={}
var stamp:=Vector3.INF
var current_frame:=-1
var wanted:={}
var room:={}
var breaker:={}

func _busy(box:AABB)->bool:
	var game=get_parent().get_parent()
	var reach=game.districts.country
	if reach.tour and reach.tour.visible:
		var car:Vector3=reach.tour.position-G.SHIFT[reach.frame]
		if box.grow(2.91).has_point(car): return true
	# Only queried on additions and repairs, never per object per frame.
	var query:=PhysicsShapeQueryParameters3D.new()
	var area:=BoxShape3D.new()
	area.size=box.size
	query.shape=area
	query.transform=Transform3D(Basis.IDENTITY,box.get_center())
	for hit in get_world_3d().direct_space_state.intersect_shape(query,32):
		if hit.collider is CharacterBody3D or hit.collider is RigidBody3D or hit.collider is AnimatableBody3D:
			return true
	return false

func _collect(specs:Array,eye:Vector3,shift:Vector3):
	for spec:Dictionary in specs:
		var d:=eye.distance_to(spec.anchor.origin-shift)
		if d>(221. if zones.has(spec.zone_id) else 198.): continue
		var row:=spec.duplicate()
		row.anchor.origin-=shift
		row.work.origin-=shift
		if row.has("cargo"): row.cargo.origin-=shift
		wanted[row.zone_id]=row

func sync(city,eye:Vector3):
	var game=city.scene
	room=A.interior(game.player.interior_world)
	if game.interiors and is_instance_valid(game.interiors.cabinet_door):
		var door:Transform3D=game.interiors.cabinet_door.global_transform
		breaker={"source":game.interiors.POWER,"pivot":door,"handle":door*Vector3(.512,0,.056),
			"switch":Vector3(-5.,1.2,12.237),"approach":Vector3(-5.,1.,14.5)}
	else: breaker.clear()
	if frozen: return
	var reach=city.country
	var chart:int=reach.frame
	if chart!=current_frame or stamp.distance_squared_to(eye)>36.:
		stamp=eye
		current_frame=chart
		var keep:={}
		wanted.clear()
		var cell:=Vector2i(roundi(eye.x*.01),roundi(eye.z*.01))
		for dx in range(-2,3):
			for dz in range(-2,3):
				var key:=cell+Vector2i(dx,dz)
				if not W.CADASTRE[chart].has_point(key): continue
				if chart!=3 and (not city.tiles.has(key) or not city.tiles[key].has_meta("parcels")): continue
				var index:=Vector3i(key.x,key.y,chart)
				if not records.has(index): records[index]=A.urban(key)
				keep[index]=records[index]
				_collect(keep[index],eye,Vector3.ZERO)
		if chart==1: _collect(A.quay(),eye,Vector3.ZERO)
		var shift:Vector3=G.SHIFT[chart]
		var centre:=G.key(G.xz(eye+shift))
		if G.margin(G.xz(eye+shift),chart)>-280.:
			G.prepare()
			for dx in range(-1,2):
				for dz in range(-1,2):
					var key:=centre+Vector2i(dx,dz)
					var index:=Vector3i(key.x,key.y,4)
					if not records.has(index): records[index]=A.roads(key)
					keep[index]=records[index]
					_collect(keep[index],eye,shift)
		records=keep
	if not occupied.is_valid(): occupied=_busy
	reconcile(wanted,eye,chart)
