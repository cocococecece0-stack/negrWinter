extends SceneTree
## In a clean checkout run with -- --reference to print the baseline.
## Quantize to millimetres before comparing static body transforms and sizes.
func _initialize():
	call_deferred("_run")

func _mm(p: Vector3) -> Vector3i:
	return Vector3i((p*1000.).round())

func _snapshot(night: Node3D, legacy := false) -> String:
	var rows := PackedStringArray()
	for col: CollisionShape3D in night.find_children("*","CollisionShape3D",true,false):
		var box := col.shape as BoxShape3D
		assert(box and col.global_basis.is_equal_approx(Basis.IDENTITY))
		if legacy and night.tower.is_ancestor_of(col):
			if col.get_parent().name in ["Grille","Cage"]: continue
			if _mm(box.size)==Vector3i(135,1800,1080): continue
		rows.append(str(_mm(night.to_local(col.global_position)),_mm(box.size),col.disabled,col.get_parent().collision_layer))
	if legacy:
		# Reconstruct only the two former west walls. Verify every other
		# collision against the original fingerprint as well as the new one.
		for level in [0.,32.]:
			var at: Vector3 = night.to_local(night.tower.to_global(Vector3(-2.,level+.8,0)))
			rows.append(str(_mm(at),Vector3i(150,1800,4000),false,1))
	rows.sort()
	return "%d/%s" % [rows.size(),"\n".join(rows).sha256_text()]

func _run():
	# This test reads renderer buffers. The paired profile draws the full scene.
	root.disable_3d = true
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	var reference := OS.get_cmdline_user_args().has("--reference")
	for state in [0,1,2]:
		if state>0:
			demo.world.progress.merge({"noctis_seals":4,"noctis_belfry":7,"noctis_streets":7,"noctis_imprint":state+1},true)
		assert(demo.districts.travel(10))
		var night = demo.districts.night_city
		if state>0: night.visit(1)
		var snapshot := _snapshot(night)
		print("Noctis collision ",state," ",snapshot)
		if not reference:
			if state>0:
				assert(_snapshot(night,true)==BOXES[1])
				assert(night.tower.gates.leaves.size()==4)
				assert(night.tower.lift.get_node("Cage").get_child_count()==5)
				assert(snapshot=="362/f1b75f6d6ad8ad04b3776a272594f33265c6b919fd5d8f988cd6960d0265cff1")
			else:
				assert(snapshot==BOXES[0])
			if not _verify(night,state):
				quit(1)
				return
		assert(demo.districts.travel(0))
		assert(not is_equal_approx(demo.weather_environment.environment.fog_density,.0063))
		await process_frame
	print("PASS: Noctis geometry, collision layout, districts and game state")
	quit()

const BOXES := [
	"256/9ba77c2c05985707c37cc918ee80d4ab1f19524ec06ee56c1e1d15c3c6aac6a6",
	"351/1ac58d824f93ae4c9309ec6ae12fd263a9caabc330e32243049ae35702805b18",
]

func _verify(night, state: int):
	var street = night.streets
	assert(street.actors.size()==6 and street.lanterns.visible==(state==2))
	var count := 0
	var shared: Mesh
	for batch: MultiMeshInstance3D in street.lanterns.get_children():
		if not shared: shared = batch.multimesh.mesh
		assert(shared==batch.multimesh.mesh)
		for j in batch.multimesh.instance_count:
			# Dummy does not retain MultiMesh transforms. Exercise the
			# actual GPU buffer on both display-backed CI jobs.
			if DisplayServer.get_name()!="headless":
				var at := batch.multimesh.get_instance_transform(j).origin
				var target := Vector3((count>>1)*5.,4.8+.85*cos((count>>1)*PI*.25),70.+(-2.65 if count%2 else 2.65))
				assert(at.is_equal_approx(target))
			count += 1
	assert(count==82)
	assert(night.find_children("*","OmniLight3D",true,false).size()==night.spill.slots.size())
	for bridge in night.bridges+street.bridges:
		assert(bridge.get_node("Suspension").is_visible_in_tree()==(state>0))
		assert(bridge.collision_layer==int(state>0))
	for group in ["DistantGuild","DistantCloister"]:
		var shells = night.find_children(group,"MeshInstance3D",true,false)
		assert(shells.size()==3)
		for node in shells:
			assert(node.visibility_range_begin>50. and node.mesh.get_surface_count()==1)
			var total := 0
			var parts := 0
			for other in node.get_parent().get_children():
				if not other is GeometryInstance3D or other.visibility_parent.is_empty(): continue
				if other.get_node(other.visibility_parent)!=node: continue
				parts += 1
				if other is MeshInstance3D: total += other.mesh.surface_get_array_index_len(0)
				if other is MultiMeshInstance3D:
					assert(other.multimesh.instance_count==6)
					total += 6*other.multimesh.mesh.surface_get_array_index_len(0)
			assert(parts==(3 if group=="DistantGuild" else 2))
			assert(node.mesh.surface_get_array_index_len(0)*3<total)
	for room in street.workshops:
		var at := Vector3(room.center_x,1.65,86.)
		room.update_view(at,Vector3.BACK)
		assert(room.interior_visible and not room.exterior_visible)
		room.update_view(at,Vector3.FORWARD)
		assert(room.interior_visible and room.exterior_visible)
		room.update_view(at+Vector3.UP*32.,Vector3.DOWN)
		assert(not room.interior_visible and room.exterior_visible)
		room.update_view(at-Vector3.BACK*10.,Vector3.BACK)
		assert(room.interior_visible and room.exterior_visible)
	if state==0: return true
	for j in 6:
		var actor = street.actors[j]
		night.city.scene.player.position = night.HUB+actor.position+Vector3.UP
		assert(street.use(night.city.scene.player) and street.speaker==j)
		assert(street.speech==street.DIRECTIONS[street.delivery])
	var tower = night.tower
	var size: int = night.find_children("*","Node",true,false).size()
	for j in 24:
		night.visit(j%3)
		assert(night.tower==tower and night.tower.visible==(j%3==1))
	assert(night.find_children("*","Node",true,false).size()==size)
	return true
