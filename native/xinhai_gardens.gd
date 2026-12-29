extends Node
## Only the north yard owns this cache. The generated pieces follow the cell
## through visibility changes and a return train need not rebake the roofs.
const Roof = preload("res://native/xinhai_garden_roofs.gd")
const Planting = preload("res://native/xinhai_garden_planting.gd")
const Tea = preload("res://native/xinhai_garden_tea.gd")
const Groups = preload("res://native/xinhai_lantern_hall.gd")
const CELL := Vector2i(120,-3)
var city
var current := 0
var weather := -1
var rain_source: ParticleProcessMaterial
var sheltered: ParticleProcessMaterial
var tower: ArrayMesh
var bamboo: ArrayMesh
var pavilion: ArrayMesh
var court: ArrayMesh
var nursery: ArrayMesh
var culms: ShaderMaterial
var finish := ShaderMaterial.new()
var lights: Array[OmniLight3D] = []

func _build():
	finish.shader = preload("res://native/xinhai_garden_finish.gdshader")
	var view = city.line.view
	for suffix in ["","_n","_arm"]:
		finish.set_shader_parameter("stone"+suffix,view.paving.get_shader_parameter("cement"+suffix))
		finish.set_shader_parameter("wood"+suffix,view.trim.get_shader_parameter("timber"+suffix))
	for id in ["soil","soil_n","soil_r"]:
		if view.paving.get_shader_parameter(id):
			finish.set_shader_parameter(id,view.paving.get_shader_parameter(id))
	var high: bool = not city.Visual.mobile() and city.Visual.selected()==preload("res://native/quality.gd").ULTRA
	finish.set_shader_parameter("filigree",view._mask("res://assets/xinhai/river_inlay_4k.png" if high else "res://assets/xinhai/river_inlay_1k.png"))
	finish.set_shader_parameter("ultra",high)
	# Keep the same wood maps and lighting without bending the adjacent joinery.
	culms = finish.duplicate()
	culms.set_shader_parameter("flexible",true)
	bamboo = Planting.new().culms()
	tower = Roof.new().pagoda()
	var tea := Tea.new()
	pavilion = tea.pavilion()
	court = preload("res://native/xinhai_garden_water.gd").new().court()
	nursery = preload("res://native/xinhai_garden_water.gd").new().nursery()
	for piece in [tower,pavilion,court,nursery]: piece.surface_set_material(0,finish)

# Remove just the legacy cube stems and crowns from the local street batch.
# Preserve the ten solid planters and leave the shared distant ring untouched.
func _thin(cell):
	var street: MultiMesh = cell.get_node("CanalStreet").multimesh
	var kept := PackedFloat32Array()
	var raw: PackedFloat32Array = cell.get_meta("distant_street").duplicate()
	for j in range(0,raw.size(),20):
		var x := raw[j+3]
		raw[j+11] += 300.
		var z := absf(raw[j+11])
		if x>=-33.45 and x<=-6.55:
			if is_equal_approx(z,7.) and is_equal_approx(raw[j],.15): continue
			if absf(z-7.)<.21 and is_equal_approx(raw[j],.69): continue
		kept.append_array(raw.slice(j,j+20))
	if kept.size()==(street.instance_count-100)*20:
		street.instance_count = kept.size()/20
		street.buffer = kept

func _objects(parent: Node3D):
	var lotus := (load("res://assets/xinhai/v4/lotus.glb") as PackedScene).instantiate()
	var cast: Mesh = lotus.find_children("*","MeshInstance3D",true,false)[0].mesh
	lotus.free()
	var ends: Array[Transform3D] = []
	for side: float in [-7.,7.]:
		for x: float in [-29.,-23.,-17.,-11.]:
			for dx: float in [-.79,.79]:
				for dz: float in [-1.534,1.534]:
					ends.append(Transform3D(Basis.IDENTITY,Vector3(x+dx,1.24,side+dz)))
	Groups.batch(parent,"LotusCaps",cast,null,ends,32.).lod_bias = .52
	var id := "chinese_screen_panels"
	var panels := Groups.Prop.finish_for(id)
	for leaf in ["a","b"]:
		var part := Groups.mesh_for(id,id+"_"+leaf)
		var poses: Array[Transform3D] = []
		for i in 3:
			var side := 1. if leaf=="a" else -1.
			var mat := Basis.from_scale(Vector3(1.11,1.54,1.32))*Basis(Vector3.UP,.14*side+(.524 if leaf=="b" else 0.))
			var center := Vector3(-20+(i-1)*1.49+.371*side,2.102,8.36)
			poses.append(Transform3D(mat,center-mat*part.get_aabb().get_center()))
		Groups.batch(parent,"Painting"+leaf,part,panels,poses,34.)
	id = "chinese_commode"
	var cabinet := Groups.mesh_for(id)
	var cabinets: Array[Transform3D] = []
	for dx: float in [-1.19,1.19]:
		var mat := Basis(Vector3.UP,PI)*Basis.from_scale(Vector3(2.376,.918,.59)/cabinet.get_aabb().size)
		cabinets.append(Transform3D(mat,Vector3(-20+dx,.371,5.54)-mat*cabinet.get_aabb().get_center()))
	Groups.batch(parent,"TeaDrawers",cabinet,Groups.Prop.finish_for(id),cabinets,30.)
	var source := (load("res://assets/environment/broadleaf_0_far.glb") as PackedScene).instantiate()
	var tree: Mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh.duplicate()
	source.free()
	preload("res://native/aurelia_venue.gd")._tree_materials(tree)
	var trees: Array[Transform3D] = []
	for s: float in [-1.,1.]:
		for dx: float in [-9.96,9.96]:
			var p := Vector3(-20+dx,.77,s*8.23)
			var axes := Basis(Vector3.UP,dx*s).scaled(Vector3(.58,.87+.088*signf(dx)*s,.59))
			trees.append(Transform3D(axes,p))
	Groups.batch(parent,"OldCanopies",tree,null,trees,93.)

func _mount(cell):
	if not tower: _build()
	var tea := cell.get_node("BambooWalk") as MeshInstance3D
	var pagoda := cell.get_node("CloudPagoda") as MeshInstance3D
	pagoda.mesh = tower
	# The gallery is always at least 11 m above the street. Keep the
	# folded roof silhouette while dropping subpixel fittings first.
	if city.Visual.mobile():
		pagoda.lod_bias = .46
		tea.lod_bias = .65
	tea.mesh = pavilion
	_thin(cell)
	_objects(tea)
	Planting.plant(tea,culms,bamboo)
	Roof.place(tea,court,"LilyBridges",71.)
	Roof.place(cell,nursery,"IrrigationBeds",74.)
	var shade := Roof.new()
	_cover(tea,Vector3(-20,5.12,0),Vector3(14.12,.84,14.61))
	shade.box(Vector3(-20,5.42,0),Vector3(13.84,.28,14.53),Color.BLACK)
	for s: float in [-1.,1.]:
		for dx: float in [-12.,12.]:
			_cover(tea,Vector3(-20+dx,3.94,7.*s),Vector3(6.02,.79,4.9))
			shade.box(Vector3(-20+dx,4.17,7.*s),Vector3(5.92,.2,4.48),Color.BLACK)
	var proxy := Roof.place(tea,shade.bake(true),"Shade",66.)
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	lights.clear()
	for s: float in [-1.,1.]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(-20+3.82*s,3.12,2.86*s)
		lamp.light_color = Color("ffb667")
		lamp.light_energy = 2.18
		lamp.omni_range = 7.32
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 23.
		lamp.distance_fade_length = 7.
		tea.add_child(lamp)
		lights.append(lamp)
	weather = -1

# Particle-only boxes, never physics shapes. Keep the original process
# material for every location outside the Gardens, including the train.
func _cover(parent: Node3D, at: Vector3, area: Vector3):
	if RenderingServer.get_current_rendering_method()=="gl_compatibility": return
	var mask := GPUParticlesCollisionBox3D.new()
	mask.position = at
	mask.size = area
	parent.add_child(mask)

func _rain(cell):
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

# Stream ownership is synchronous. Several physics ticks (including
# contact queries and rewind) can run between two rendered frames.
func sync_cell():
	var cell = city.tiles.get(CELL)
	if not cell: return
	if current!=cell.get_instance_id():
		current = cell.get_instance_id()
		_mount(cell)

func _process(_dt: float):
	var cell = city.tiles.get(CELL)
	_rain(cell)
	if not cell: return
	if weather!=city.line.sky.mode:
		weather = city.line.sky.mode
		finish.set_shader_parameter("night",weather==1)
		culms.set_shader_parameter("night",weather==1)
		finish.set_shader_parameter("wet",weather==3)
		culms.set_shader_parameter("wet",weather==3)
		for key in ["horizon","zenith"]:
			var tint = city.line.view.trim.get_shader_parameter(key)
			finish.set_shader_parameter(key,tint)
			culms.set_shader_parameter(key,tint)
		for lamp in lights: lamp.visible = weather==1 or weather==0
