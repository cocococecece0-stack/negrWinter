extends SceneTree
## Disposable Linux entry audit. Deliberately no game preloads or save seeding.
var mark := 0
var last := 0
var steps: Array[int] = []
var peak_nodes := 0
var peak_resources := 0
var started := 0
var city
var mats := {}
var shaders := {}
var textures := {}
var meshes := {}
var instances := 0
var peak_materials := 0
var peak_textures := 0
var peak_meshes := 0
var census_only := "--inventory" in OS.get_cmdline_user_args()

func _initialize():
	started = Time.get_ticks_usec()
	mark = started
	last = started
	call_deferred("go")

func tick():
	var now := Time.get_ticks_usec()
	if now>last: steps.append(now-last)
	last = now
	peak_nodes = maxi(peak_nodes,get_node_count())
	peak_resources = maxi(peak_resources,int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))

func report(label: String):
	tick()
	steps.sort()
	var row := {"stage":label, "ms":(last-mark)/1000, "since_ms":(last-started)/1000,
		"p95_us":steps[int((steps.size()-1)*.95)],"max_us":steps.back(),
		"frames":steps.size(),"nodes":get_node_count(),"peak_nodes":peak_nodes,
		"peak_resources":peak_resources,"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"static":OS.get_static_memory_usage(),"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)}
	if FileAccess.file_exists("/proc/self/status"):
		var f := FileAccess.open("/proc/self/status",FileAccess.READ)
		for i in 80:
			var s := f.get_line()
			if s.begins_with("VmHWM") or s.begins_with("VmRSS"):
				row[s.get_slice(":",0)+"_KiB"] = s.to_int()
			if s.begins_with("VmSwap"): break
	if city:
		row.horizon = city.horizon.report()
		row.terrain = city.country.cells.size()
		row.tiles = city.tiles.size()
		row.city_nodes = [is_instance_valid(city.chapter),is_instance_valid(city.line),is_instance_valid(city.night_city)]
	print("ENTRY ",JSON.stringify(row))
	if census_only: census(label,current_scene)
	steps.clear()
	mark = Time.get_ticks_usec()
	last = mark

func until(test: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline:
		if test.call(): return true
		OS.delay_msec(1)
		await process_frame
		tick()
	return false

func mat(m: Material):
	if not m or mats.has(m): return
	mats[m] = true
	if m is BaseMaterial3D:
		for i in BaseMaterial3D.TEXTURE_MAX:
			var t := (m as BaseMaterial3D).get_texture(i)
			if t: textures[t] = true
	elif m is ShaderMaterial and m.shader:
		if not shaders.has(m.shader): shaders[m.shader] = m.shader.get_shader_uniform_list()
		for field in shaders[m.shader]:
			if field.type != TYPE_OBJECT: continue
			var t = m.get_shader_parameter(field.name)
			if t is Texture: textures[t] = true
	mat(m.next_pass)

func inventory(node: Node):
	var mesh: Mesh
	if node is GeometryInstance3D:
		mat(node.material_override)
		mat(node.material_overlay)
	if node is MeshInstance3D and node.mesh:
		mesh = node.mesh
		instances += 1
		for i in node.get_surface_override_material_count(): mat(node.get_surface_override_material(i))
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
		instances += node.multimesh.instance_count
	if mesh and not meshes.has(mesh):
		meshes[mesh] = true
		for i in mesh.get_surface_count(): mat(mesh.surface_get_material(i))
	for child in node.get_children(): inventory(child)

func census(label: String, node: Node):
	inventory(node)
	var families := {}
	for t in textures:
		var path: String = t.resource_path
		var family := path.get_slice("/",3) if path.begins_with("res://assets/") else "runtime"
		families[family] = families.get(family,0)+1
	peak_materials = maxi(peak_materials,mats.size())
	peak_textures = maxi(peak_textures,textures.size())
	peak_meshes = maxi(peak_meshes,meshes.size())
	print("GEOMETRY ",label," meshes=",meshes.size()," instances=",instances," materials=",mats.size(),
		" textures=",textures.size()," groups=",JSON.stringify(families))
	mats.clear()
	textures.clear()
	shaders.clear()
	meshes.clear()
	instances = 0

func go():
	if not "--title-menu" in OS.get_cmdline_user_args() or not "--disposable" in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").get_file().begins_with("campaign-qa-"):
		quit(2)
		return
	root.disable_3d = DisplayServer.get_name()=="headless"
	seed(1902)
	assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
	assert(await until(func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU))
	report("BootShell")
	var front = current_scene.front
	assert(front.active_record.state=="empty")
	front.choose("new")
	front.choose("confirm")
	assert(await until(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu==""))
	report("new")
	current_scene.music.stop()
	current_scene.command(KEY_M)
	assert(current_scene.ui.menu=="map")
	current_scene.command(KEY_8)
	assert(await until(func():return current_scene and current_scene.has_node("Mission") and is_instance_valid(current_scene.player) and is_instance_valid(current_scene.districts)))
	city = current_scene.districts
	report("Field")
	for i in 210:
		await process_frame
		tick()
		if i in [9,59]: report("frame%d"%(i+1))
	report("settled")
	census("horizon",city.horizon)
	census("field",current_scene)
	print("SAMPLED_MAX meshes=",peak_meshes," materials=",peak_materials," textures=",peak_textures)
	assert(city.horizon.family==0 and city.tiles.size()==25 and city.horizon.pending.is_empty())
	assert(not city.line and not city.chapter and not city.night_city)
	assert(city.country.cells.is_empty() and not city.country.jobs and not city.country.land)
	assert(current_scene.player.is_on_floor())
	print("ENTRY_PASS ",current_scene.player.position," on_floor=",current_scene.player.is_on_floor()," family=",city.horizon.family)
	city = null
	current_scene.queue_free()
	for i in 6: await process_frame
	quit()
