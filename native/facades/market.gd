extends RefCounted
## The six fronts use the same bay pitch, but a different sequence of doors.
## Repack just the shops near the active camera. No children on streamed lots.
const PARTS := ["TeaShelf","ScallopedShade","MarketLights"]
const DYES := [Color(.66,.24,.17,0),Color(.17,.42,.4,0),Color(.65,.5,.25,0),Color(.3,.36,.51,0)]
var batches := {}
var last := Vector2i(-999,-999)

func follow(library, line, eye: Vector3, changed: bool):
	var anchor := Vector2i(roundi(eye.x/3.),roundi(eye.z/3.))
	if not changed and last==anchor: return
	last = anchor
	var groups := [[],[],[],[],[],[]]
	var radius := 32. if library.mobile else 45.
	var near := 12. if library.mobile else 19.
	for tile in line.city.tiles.values():
		var centre: Vector3 = tile.global_position
		if absf(centre.x-eye.x)>radius+42. or absf(centre.z-eye.z)>radius+42.: continue
		for facade in tile.get_children():
			if not facade.has_meta("market_bay"): continue
			var plan: int = facade.get_meta("market_bay")
			var x := (posmod(-plan,6)-2.5)*4.3
			var frame: Transform3D = facade.global_transform
			var d := eye.distance_to(frame*Vector3(x,2.,1.))
			if d>radius: continue
			var tone: Color = DYES[posmod(roundi(centre.x*.01+centre.z*.03)+plan,4)]
			var offsets := [Vector3(x,.49+.075*(plan%3),.681),Vector3(x,3.43,1.056),Vector3(x,3.14,1.31)]
			for i in 3:
				if i==2 and plan%2==1: continue
				var pose := frame*Transform3D(Basis.from_scale(Vector3(.93,1.,1.)),offsets[i])
				groups[2*i+int(d>near)].append([line.to_local(pose.origin),pose.basis,tone])
	for k in groups.size():
		if not batches.has(k):
			if groups[k].is_empty(): continue
			var part: String = PARTS[k>>1]
			var item := MultiMeshInstance3D.new()
			item.name = part+str(k%2)
			item.multimesh = MultiMesh.new()
			item.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			item.multimesh.use_custom_data = true
			item.multimesh.mesh = library.mesh_for("market",part,bool(k%2))
			item.material_override = library.finish
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			line.add_child(item)
			batches[k] = item
		var mm: MultiMesh = batches[k].multimesh
		var count: int = groups[k].size()
		if count>mm.instance_count: mm.instance_count = maxi(4,count*2)
		mm.visible_instance_count = count
		for j in count:
			var data: Array = groups[k][j]
			mm.set_instance_transform(j,Transform3D(data[1],data[0]))
			mm.set_instance_custom_data(j,data[2])
