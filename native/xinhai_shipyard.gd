extends Node
## Owned by the southern terminal. Only materialise meshes while the source
## cell is in the streamed grid. Never modify the shared station cache.
const Prop = preload("res://native/street_prop.gd")
const Front = preload("res://native/xinhai_shipyard_front.gd")
const Fit = preload("res://native/xinhai_shipyard_fit.gd")
const Steel = preload("res://native/xinhai_shipyard_steel.gd")
const CELL := Vector2i(120,3)
# Own generated buffers for one Xinhai visit. Streamed nodes and their
# texture bindings can disappear without rebuilding trusses on a return.
var lift_frame: MeshInstance3D
var bundle: MeshInstance3D
var meshes := {}
var tools: Array[Node3D] = []
var rain_source: ParticleProcessMaterial
var sheltered: ParticleProcessMaterial
var city
var cell_id := 0
var weather := -1
var finish: ShaderMaterial
var lights: Array[OmniLight3D] = []

const Surface = preload("res://native/morozov_surface_detail.gd")
const ART := "res://assets/shipyard/"
var panel: MeshInstance3D
var close_mesh: Mesh
var distant_mesh: Mesh

func install_console(at: Vector3):
	# Only load the selected platform mesh. The imported glass has its own
	# transparent pass, no shadows and no representation in the far model.
	var path := "hx07.glb" if city.Visual.mobile() else "hx07_pc.glb"
	var asset: Node = load(ART+path).instantiate()
	close_mesh = asset.find_child("HX07",true,false).mesh
	panel = Steel.place(get_parent(),close_mesh,"Pendant",58.)
	panel.position = at
	var lens := Steel.place(panel,asset.find_child("GaugeGlass",true,false).mesh,"Lens",9.)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.56,.76,.82,.105)
	glass.roughness = .115
	glass.metallic_specular = .56
	lens.material_override = glass
	lens.visibility_range_end_margin = 1.
	asset.free()
	var far_asset: Node = load(ART+"hx07_mobile_far.glb").instantiate()
	distant_mesh = far_asset.find_child("HX07",true,false).mesh
	var silhouette := Steel.place(panel,Steel.new().console_shadow(),"CabinetShadow",17.)
	silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	far_asset.free()

# Stream ownership is synchronous. Several physics ticks (including
# contact queries and rewind) can run between two rendered frames.
func sync_cell():
	var cell = city.tiles.get(CELL)
	if not cell:
		if cell_id:
			cell_id = 0
			get_parent().machine.get_node("TravellingCrane").material_override = null
			panel.material_override = null
			finish = null
			lights.clear()
			lift_frame = null
			bundle = null
			tools.clear()
		return
	if cell_id!=cell.get_instance_id():
		cell_id = cell.get_instance_id()
		_mount(cell)
		weather = -1

func _process(_dt: float):
	var cell = city.tiles.get(CELL)
	_shelter(cell)
	if not cell: return
	var eye: Vector3 = city.scene.player.global_position
	var distance := eye.distance_squared_to(panel.global_position)
	if distance>16.*16. and panel.mesh!=distant_mesh: panel.mesh = distant_mesh
	elif distance<12.*12. and panel.mesh!=close_mesh: panel.mesh = close_mesh
	for item in tools:
		var d := eye.distance_squared_to(item.global_position)
		if d<16.*16. and not item.visible: Prop.resident(item,true)
		elif d>25.*25. and item.visible: Prop.resident(item,false)
	if weather!=city.line.sky.mode:
		weather = city.line.sky.mode
		finish.set_shader_parameter("night",weather==1)
		finish.set_shader_parameter("wet",weather==3)
		for key in ["horizon","zenith"]:
			finish.set_shader_parameter(key,city.line.view.trim.get_shader_parameter(key))
		for lamp in lights: lamp.visible = weather==1 or weather==0

func _lamp(parent: Node3D, at: Vector3, tint: Color):
	var lamp := OmniLight3D.new()
	lamp.omni_range = 7.
	lamp.light_color = tint
	lamp.light_energy = 2.65
	lamp.position = at
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24.
	lamp.distance_fade_length = 7.
	parent.add_child(lamp)
	lights.append(lamp)

func _skin(node: MeshInstance3D):
	node.material_override = finish
	if city.Visual.mobile(): node.lod_bias = .69

func _mount(cell):
	tools.clear()
	lights.clear()
	finish = ShaderMaterial.new()
	finish.shader = preload("res://native/xinhai_shipyard.gdshader")
	for suffix in ["","_n","_arm"]:
		finish.set_shader_parameter("steel"+suffix,city.basic.get_shader_parameter("metal"+suffix))
	# Release both plates with the industrial cell, not at city exit.
	finish.set_shader_parameter("deck",Surface.vram_plate("res://assets/two_city_v5/deck.png"))
	finish.set_shader_parameter("deck_n",Surface.vram_plate("res://assets/two_city_v5/deck_n.jpg",true))
	preload("res://native/street_finish.gd").bind(finish,"slab","concrete_slab_wall_02")
	_retain_street(cell)
	var yard = get_parent()
	_skin(yard.machine.get_node("TravellingCrane"))
	var controls := ShaderMaterial.new()
	controls.shader = preload("res://native/xinhai_hx07.gdshader")
	var mobile: bool = city.Visual.mobile()
	controls.set_shader_parameter("legends",Surface.vram_plate(ART+("hx07_masks.png" if mobile else "hx07_masks_pc.png")))
	for suffix in ["","_n","_arm"]:
		var map: String = {"":"diff","_n":"nor_gl","_arm":"arm"}[suffix]
		var paint := finish.get_shader_parameter("steel"+suffix) as Texture2D
		if not mobile: paint = Surface.vram_plate(ART+"blue_metal_plate_"+map+"_2k.jpg",suffix=="_n")
		controls.set_shader_parameter("steel"+suffix,paint)
		var mill: Texture2D = Surface.vram_plate(ART+"metal_plate_02_"+map+"_1k.jpg",suffix=="_n")
		controls.set_shader_parameter("mill"+suffix,mill)
		finish.set_shader_parameter("mill"+suffix,mill)
	panel.material_override = controls
	yard.sync_panel(controls)
	if city.Visual.mobile(): panel.lod_bias = .75
	var quay := cell.get_node("GantryWalk") as MeshInstance3D
	var shop = preload("res://native/xinhai_shipyard_shop.gd")
	if meshes.is_empty():
		meshes["apron"] = shop.new().apron()
		meshes["shed"] = shop.new().shed()
		meshes["shade"] = shop.new().shade()
		meshes["load_bay"] = shop.new().reserve()
		meshes["bench"] = Fit.new().workbench()
		meshes["truck"] = Fit.new().forklift()
		meshes["forks"] = Fit.new().lift_frame()
		meshes["bundle"] = Fit.new().bundle()
		meshes["rack"] = shop.new().freight()
		meshes["rack_shadow"] = shop.new().rack_shadow()
		meshes["office"] = Front.new().build(true)
		meshes["fabrication"] = Front.new().build(false)
		meshes["crane"] = preload("res://native/xinhai_shipyard_crane.gd").new().build()
	# Bind only the four terminal podiums. Leave shared tower
	# modules, columns, roof plans, streaming and all other lots intact.
	for part in cell.get_meta("outside"):
		if not part is MeshInstance3D: continue
		if not is_equal_approx(absf(part.position.x),26.): continue
		if not is_equal_approx(absf(part.position.z),16.): continue
		if not is_equal_approx(part.position.y,-.09): continue
		part.mesh = meshes.office if part.position.z*part.position.x>0. else meshes.fabrication
		_skin(part)
	var crane := cell.get_node("DockCrane") as MeshInstance3D
	crane.mesh = meshes.crane
	_skin(crane)
	quay.mesh = meshes.apron
	_skin(quay)
	for s: float in [-1.,1.]:
		var shed := Steel.place(quay,meshes.shed,"LoadingBay",91.,meshes.shade)
		shed.transform = Transform3D(Basis(Vector3.UP,PI if s>0. else 0.),Vector3(-20,0,7*s))
		_skin(shed)
		_cover(shed)
		preload("res://native/streetside/quay.gd").bay(shed,s<0.)
		# One bay for machinery, the opposite bay remains cargo.
		var bench := Steel.place(shed,meshes.bench,"FittingBench",68.)
		bench.position.x = 3.
		_skin(bench)
		tools.append(Prop.mount(bench,"bench_vice_01",Vector3(-1.61,.9,1.18),14.,1.16,.18,false))
		tools.append(Prop.mount(bench,"metal_toolbox",Vector3(.34,.9,.98),14.,1.07,-.13,false))
		if s>0.:
			var truck := Steel.place(shed,meshes.truck,"ElectricForklift",68.)
			truck.position.x = -3.
			_skin(truck)
			lift_frame = Steel.place(truck,meshes.forks,"ForkCarriage",68.)
			bundle = Steel.place(truck,meshes.bundle,"Pallet",68.)
			_skin(lift_frame)
			_skin(bundle)
			var contact := preload("res://native/transport/carriage.gd")
			var body := contact._body(bundle,"BundleVolume")
			contact._box(body,Vector3(1.63,.336,0),Vector3(1.31,.79,2.52))
			sync_forks(yard.clock)
		else:
			var bin := Steel.place(shed,meshes.load_bay,"Reserve",68.)
			bin.position.x = -3.
			_skin(bin)
		_lamp(shed,Vector3(-3. if s>0. else 3.,3.94,1.74),Color("ffdaa9"))
		var stack := Steel.place(quay,meshes.rack,"SteelBins",77.,meshes.rack_shadow)
		stack.transform = Transform3D(Basis(Vector3.UP,PI if s>0. else 0.),Vector3(32,0,s*6.))
		_skin(stack)

# The shop has its own columns, beams and detailed loads. Keep the original
# far-ring buffer and every physics owner. Only replace a complete match.
func _retain_street(cell: Node3D):
	var mm: MultiMesh = cell.get_node("CanalStreet").multimesh
	var raw: PackedFloat32Array = cell.get_meta("distant_street").duplicate()
	var retained := PackedFloat32Array()
	for i in range(0,raw.size(),20):
		raw[i+11] -= 300.
		var x := raw[i+3]
		if x>=-32. and x<=-8. and is_equal_approx(absf(raw[i+11]),7.):
			var size := Vector3(raw[i],raw[i+5],raw[i+10])
			if size.is_equal_approx(Vector3(1.25,12.2,1.25)): continue
			if size.is_equal_approx(Vector3(1.3,1.1,16.)): continue
			if size.is_equal_approx(Vector3(32.,.8,1.4)): continue
			if size.is_equal_approx(Vector3(4.8,2.18,3.)): continue
		retained.append_array(raw.slice(i,i+20))
	if retained.size()==(mm.instance_count-22)*20:
		mm.instance_count = retained.size()/20
		mm.buffer = retained

# Only the particle emitter uses this mask. Restore its original resource
# before leaving the cell so no other district inherits a collision mode.
func _cover(parent: Node3D):
	if RenderingServer.get_current_rendering_method()=="gl_compatibility": return
	var mask := GPUParticlesCollisionBox3D.new()
	mask.position = Vector3(0,6.86,0)
	mask.size = Vector3(27.1,.91,6.59)
	parent.add_child(mask)

func _shelter(cell):
	var sky = city.line.sky
	if not sky.rain or RenderingServer.get_current_rendering_method()=="gl_compatibility": return
	var near: bool = cell!=null and sky.mode==3 and city.center==CELL
	if near and not sheltered:
		rain_source = sky.rain.process_material
		sheltered = rain_source.duplicate()
		sheltered.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	if near and sky.rain.process_material==rain_source:
		sky.rain.process_material = sheltered
	elif not near and sheltered and sky.rain.process_material==sheltered:
		sky.rain.process_material = rain_source


# A local loading cycle keyed to the existing HX 07 clock. Stopping or
# retiring the cell preserves the phase without a second timer or tween.
func sync_forks(time: float):
	if not is_instance_valid(lift_frame): return
	var phase := fposmod(time,6.)
	var stroke := smoothstep(.46,2.04,phase)*(1.-smoothstep(3.33,5.36,phase))
	var y := .892*stroke
	lift_frame.position.y = y
	bundle.position.y = maxf(-.03,y-.0325)
