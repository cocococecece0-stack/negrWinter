extends SceneTree
## Survey live materials after the local lock/yard replacements have mounted.
## One row per physical lot. A crown and its balconies are parts of the same
## facade, not two more buildings. The streamed buffer has its own scope.
const HUB := Vector2i(120,0)
const EYE := Vector3(12000,1,0)
var seen := {}
var rows := PackedStringArray(["scope,x,z,lot,plan,body,podium,balcony,crown,distant,station,gate,landing"])
var counts := {}
var failed := false

func _initialize():
	call_deferred("_run")

func material(part: GeometryInstance3D) -> String:
	if part==null: return "-"
	var active := part.material_override
	if part is MeshInstance3D: active = part.get_active_material(0)
	if active is ShaderMaterial and active.shader:
		return active.shader.resource_path.get_file().get_basename()
	return "unknown"

func record(tile: StaticBody3D, cell: Vector2i, far: String):
	if seen.has(cell): return
	seen[cell] = true
	var playable := absi(cell.x)<=2 and absi(cell.y)<=3
	var scope := "city" if playable else "buffer"
	var tower := tile.get_node("CanalTowers") as MultiMeshInstance3D
	var stair := material(tile.get_node_or_null("WingStation"))
	var gate := material(tile.get_node_or_null("MoonGates"))
	var hall := tile.get_node_or_null("Port")
	var landing := material(hall.get_node("FerryScreens")) if hall else "-"
	var lots := [{},{},{},{}]
	for part in tile.get_children():
		if not part is MeshInstance3D: continue
		var p: Vector3 = part.position
		if not is_equal_approx(absf(p.x),26.): continue
		var lot := int(p.x>0)+2*int(p.z>0)
		if part.has_meta("plan"):
			lots[lot].plan = int(part.get_meta("plan"))
			lots[lot].crown = material(part)
			if tile.has_meta("bund"):
				lots[lot].podium = material(part)
				lots[lot].balcony = material(part)
		elif is_equal_approx(p.y,-.09):
			lots[lot].podium = material(part)
		elif is_equal_approx(p.y,12.51):
			lots[lot].balcony = material(part)
	var found := 0
	# The headless dummy renderer cannot read a MultiMesh transform back.
	# The HLOD upload contains the same dimensions at offsets 0/5/10.
	var buffer: PackedFloat32Array = tile.get_meta("distant_towers")
	for i in range(0,buffer.size(),16):
		if is_equal_approx(buffer[i],26.) and is_equal_approx(buffer[i+10],20.): found += 1
	if found!=4 or buffer.size()!=16*tower.multimesh.instance_count:
		push_error("Unexpected tower batch in "+str(cell))
		failed = true
	for i in 4:
		var lot: Dictionary = lots[i]
		if lot.size()!=4:
			push_error("Incomplete facade in "+str(cell)+" lot "+str(i)+": "+str(lot))
			failed = true
			continue
		var body: String = lot.podium if tile.has_meta("bund") else material(tower)
		# List the single station / gate pair / landing once per cell.
		rows.append("%s,%d,%d,%d,%d,%s,%s,%s,%s,%s,%s,%s,%s" % [
			scope,cell.x,cell.y,i,lot.plan,body,lot.podium,lot.balcony,lot.crown,far,
			stair if i==0 else "-",gate if i==0 else "-",landing if i==0 else "-"])
		var key: String = scope+" "+body+" / "+lot.podium
		counts[key] = counts.get(key,0)+1

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	if not city.travel(9):
		quit(2)
		return
	demo.player.set_physics_process(false)
	for z in range(-3,4):
		for x in range(-2,3):
			demo.player.position = EYE+Vector3(x*100,0,z*100)
			city.stream(demo.player.position)
			await process_frame
			await process_frame
			var distant := material(city.line.view.skyline)
			for key in city.tiles:
				var cell: Vector2i = key-HUB
				if absi(cell.x)<=2 and absi(cell.y)<=3 and city.center!=key: continue
				record(city.tiles[key],cell,distant)
	print("FACADE_AUDIT cells=",seen.size()," lots=",rows.size()-1," ",counts)
	var target := OS.get_environment("FACADE_CSV")
	if target:
		var file := FileAccess.open(target,FileAccess.WRITE)
		if not file:
			quit(3)
			return
		file.store_string("\n".join(rows)+"\n")
		file.close()
	quit(1 if failed or seen.size()!=99 or rows.size()!=397 else 0)
