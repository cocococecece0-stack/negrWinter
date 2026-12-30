extends "res://tools/urban_art/walk.gd"
## Live geometry and visibility audit at both ends of every district.
## --headless --fixed-fps 60 -s tools/urban_final/live.gd -- --all --touch
const Geo = preload("res://native/country/geo.gd")
const Orders = preload("res://native/urban_art/streetworks.gd")
var used := {}
var seen := {}
var points := 0

func _view(view):
	await super._view(view)
	var nodes := get_nodes_in_group("architecture_orders")
	assert(nodes.size()==1)
	var kit = nodes.front()
	if not seen.has(kit.library):
		for key in kit.meshes:
			if key.ends_with("Far"): continue
			var near: Mesh = kit.meshes[key]
			var far: Mesh = kit.meshes[key+"Far"]
			assert(near.get_surface_count()==1 and far.get_surface_count()==1)
			assert(near.surface_get_array_index_len(0)>far.surface_get_array_index_len(0))
			assert(near.get_aabb().intersects(far.get_aabb()))
			for mesh: Mesh in [near,far]:
				for channel in [Mesh.ARRAY_FORMAT_TEX_UV,Mesh.ARRAY_FORMAT_TEX_UV2,Mesh.ARRAY_FORMAT_NORMAL,Mesh.ARRAY_FORMAT_TANGENT]:
					assert(mesh.surface_get_format(0)&channel)
				var arrays := mesh.surface_get_arrays(0)
				for uv in arrays[Mesh.ARRAY_TEX_UV2]:
					assert(uv.x>0. and uv.x<1. and uv.y>.41 and uv.y<=1.01,key)
		seen[kit.library] = true
	var expected := {}
	for key in city.tiles:
		var tile = city.tiles[key]
		if view[1]==10: continue # persistent three courts, separate from terrain
		var within := Geo.inside(Geo.xz(Geo.address(tile.position,view[1])))==Geo.chart(view[1])
		assert(within==kit.owners.has(tile.get_instance_id()),str(view[0],key))
		if within: expected[tile.get_instance_id()] = tile
	if view[1]==10: assert(kit.owners.size()==3)
	else: assert(expected.size()==kit.owners.size())
	var orders := 0
	for id in kit.owners:
		var owner = instance_from_id(id)
		assert(owner and owner.is_inside_tree())
		for part in kit.owners[id]:
			if not part[0].begins_with(Orders.PREFIX[kit.library]): continue
			orders += 1
			var pose: Transform3D = part[1]
			assert(pose.basis.determinant()>0. and pose.is_finite())
			var box: AABB = pose*kit.meshes[part[0]].get_aabb()
			assert(box.position.y>2.63,str(part[0],box))
			used[part[0]] = 1+used.get(part[0],0)
	assert(orders>0)
	var camera: Camera3D = demo.player.camera
	var start := camera.global_transform
	var visible := 0
	for i in 4:
		camera.global_basis = Basis(Vector3.UP,i*PI*.5)*start.basis
		kit._process(0.)
		var counts := {}
		for id in kit.owners:
			for rec in kit.owners[id]:
				if rec[5]!="": counts[rec[5]] = counts.get(rec[5],0)+1
		for key in kit.batches:
			var n: int = kit.batches[key].visible_instance_count
			assert(n==counts.get(key,0))
			if key.begins_with(Orders.PREFIX[kit.library]): visible += n
	camera.global_transform = start
	print("LIVE ",view[0]," owners=",kit.owners.size()," installed=",orders," four_yaws=",visible)
	points += 1

func _run():
	await super._run()
	assert(points==36 and seen.size()==4 and used.size()==9,str(points,seen,used))
	print("URBAN_LIVE_PASS ",points," ",used)
