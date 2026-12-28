extends SceneTree
## Use a real rendering server with --disable-render-loop. The headless dummy
## cannot read back a MultiMesh's transforms or instance colours.
const Lib = preload("res://native/morozov_facades/library.gd")
const North = preload("res://native/north/street.gd")
const BOUNDS := Rect2(-3000.,-2000.,8000.,8000.)
var stats: Array[Dictionary] = []
var city
var demo

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("Coverage requires a real MultiMesh readback device")
		quit(2)
		return
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	city = demo.districts
	# A 100 m cell is centred, so both boundary rows contribute lots. Count
	# centres inside the map only. District assignment follows the generator
	# at the tile origin, even for a corner across the administrative line.
	for id in 8:
		stats.append({"district":id, "name":city.NAMES[id], "tiles":0, "buildings":0,
			"outer_faces":0, "north":0, "setbacks":0, "surfaces":{}, "forms":{}, "roofs":{}})
	for x in range(-30,51):
		for z in range(-20,61):
			var cell := Vector2i(x,z)
			if not city.tiles.has(cell): city._build(cell)
			var tile: StaticBody3D = city.tiles[cell]
			_measure(tile,cell,city.region(tile.position))
			city.tiles.erase(cell)
			tile.free()
		if x%10==0: print("Scanned tile column ",x)
	var total := 0
	for data in stats:
		assert(data.buildings>0 and data.outer_faces==data.buildings*4)
		assert(data.forms.size()>=16 and data.surfaces.size()>=3)
		assert(data.north==(3 if data.district==0 else 0))
		assert(data.setbacks==(data.buildings if data.district==5 else 0))
		total += data.buildings
		print("FACADE_DISTRICT ",JSON.stringify(data))
	var dest := OS.get_environment("FACADE_CENSUS")
	if not dest.is_empty():
		var file := FileAccess.open(dest,FileAccess.WRITE)
		assert(file!=null)
		file.store_string(JSON.stringify(stats,"\t")+"\n")
		file.close()
	demo.free()
	print("FACADE_COVERAGE_PASS ",total," buildings ",total*4," exterior faces")
	quit()

func _measure(tile: StaticBody3D, cell: Vector2i, id: int):
	var data := stats[id]
	var shell: MultiMesh
	var front := {}
	var service := {}
	var gables := {}
	var roofline := {}
	var material: ShaderMaterial = city.masonry if id in [1,2,3,6] else city.tower_material
	for node in tile.get_children():
		if node is MultiMeshInstance3D and node.material_override==material:
			shell = node.multimesh
		if node is MeshInstance3D:
			var key := Vector2i(roundi(node.position.x),roundi(node.position.z))
			if node.mesh in city.fronts.cache.values(): front[key] = node
			if node.mesh in city.fronts.winter.returns.values(): service[key] = node
			if node.mesh in city.fronts.roofs.values(): gables[key] = node
	if tile.has_node("Rooflines"):
		var mm: MultiMesh = tile.get_node("Rooflines").get_child(0).multimesh
		for j in mm.instance_count:
			var at := mm.get_instance_transform(j).origin
			roofline[Vector2i(roundi(at.x),roundi(at.z))] = true
	assert(shell and shell.use_colors and shell.instance_count>0)
	assert(material.get_shader_parameter("masonry_diffuse") is Texture2D)
	assert(material.get_shader_parameter("cladding_diffuse") is Texture2D)
	var occupied := false
	for i in shell.instance_count:
		var xf := shell.get_instance_transform(i)
		var p := xf.origin
		var world := tile.position+p
		if not BOUNDS.has_point(Vector2(world.x,world.z)): continue
		var size := xf.basis.get_scale()
		var code := roundi(shell.get_instance_color(i).a*255.)
		assert((code>>5)==id, str(cell))
		var substrate := (code>>2)&7
		var variant := Lib.scheme(cell,p)
		var orient := (0 if p.x<0. else 3) if p.z<0. else (1 if p.x<0. else 2)
		assert((code&1)==(hash(Vector3i(cell.x,cell.y,orient))&1),str(cell))
		assert((code&2)==(variant&2),str(cell))
		var omit := North.side(tile,p) if id==0 else -1
		var key := Vector2i(roundi(p.x),roundi(p.z))
		assert(front.has(key) and service.has(key),str(cell))
		if omit<0: assert(substrate==Lib.DISTRICTS[id][variant][0])
		if p.y-size.y*.5>1.:
			assert(id==5 and is_equal_approx(size.y,8.))
			data.setbacks += 1
			continue
		assert(size.x>=17. and size.z>=15.)
		var levels := roundi(size.y/3.15)
		assert(levels>=city.HEIGHTS[id] and levels<=city.HEIGHTS[id]+3)
		var roof := "pitched" if gables.has(key) else "flat" if id==1 else "crown"
		assert(id==1 or roofline.has(key))
		if omit>=0:
			var label := "Severny14" if cell.y==0 else "Severny16" if p.x<0 else "Severny17"
			assert(tile.has_node(label+"/Skin") and tile.has_node(label+"/SkinFar"))
			data.north += 1
		data.buildings += 1
		data.outer_faces += 4
		occupied = true
		_add(data.roofs,roof)
		_add(data.surfaces,Lib.SURFACES[substrate])
		_add(data.forms,"%dF-v%d" % [levels,variant])
	if occupied: data.tiles += 1

func _add(totals: Dictionary, key: String):
	totals[key] = totals.get(key,0)+1
