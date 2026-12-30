extends Node3D
## Five parked cars sharing one baked model, with color variants and simple
## collision proxies. No runtime vehicle simulation or local car lights.
var paint := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()
var rubber := StandardMaterial3D.new()
var metal := StandardMaterial3D.new()
var light_material := StandardMaterial3D.new()
var tail_material := StandardMaterial3D.new()
var snow := StandardMaterial3D.new()
var shared_mesh: ArrayMesh
var distant_mesh: ArrayMesh
var shadow_mesh: ArrayMesh
var paint_surface := -1
var cars: Array[StaticBody3D] = []
var triangles_per_car := 0
var finishes: Array[ShaderMaterial] = []

func material(m: StandardMaterial3D, tint: Color, roughness: float, metallic: float) -> void:
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic

func mesh_piece(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = pos
	return instance

func box_piece(pos: Vector3, size: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_piece(mesh, mat, pos, parent)

func bake_model(with_snow := true, axle: Node3D = null) -> void:
	material(paint, Color("52616c"), .42, .48)
	material(glass, Color("293a47"), .18, .05)
	material(rubber, Color("1d2328"), .9, .0)
	material(metal, Color("929da7"), .4, .65)
	if with_snow:
		material(light_material, Color("899498"), .17, .67)
		material(tail_material, Color("922335"), .20, .32)
	else:
		material(light_material, Color("c0cbd0"), .32, .16)
		material(tail_material, Color("762c33"), .36, .1)
	material(snow, Color("cbd9e0"), .88, .0)
	var wheel: Mesh
	if with_snow and not axle:
		var model: Node = load("res://assets/morozov_winter/wheel.glb").instantiate()
		var mesh_node := model as MeshInstance3D
		if not mesh_node: mesh_node = model.find_children("*","MeshInstance3D",true,false)[0]
		wheel = mesh_node.mesh
		model.free()
	if wheel:
		var model := preload("res://native/morozov_winter/body.gd").new()
		model.assemble(self,wheel,true)
		_bake()
		distant_mesh = shared_mesh
		triangles_per_car = 0
		model.assemble(self,wheel)
	else:
		preload("res://native/coupe_model.gd").new().build_parked(self,axle,wheel)
	if not with_snow:
		for child in get_children():
			if child is MeshInstance3D and child.material_override == snow:
				child.free()
		light_material.emission_enabled = true
		light_material.emission = Color("fff0bf")
		tail_material.emission_enabled = true
		tail_material.emission = Color("eb3131")
	_bake()

func _ready() -> void:
	bake_model()
	shadow_mesh = _shadow_shell()
	for i in shared_mesh.get_surface_count():
		var panel := [paint,glass,rubber,snow].find(shared_mesh.surface_get_material(i))
		if panel>=0: shared_mesh.surface_set_material(i,_finish(panel))
		distant_mesh.surface_set_material(i,shared_mesh.surface_get_material(i))
	var colors := [Color("516272"), Color("334542"), Color("643c35"), Color("999589"), Color("202b3d")]
	for i in 5:
		var side := -1.0 if i % 2 == 0 else 1.0
		# The central building spans x ±2.4 to the rear of the stair landing.
		# Move the two bays intersecting its footprint onto open kerb.
		var z:float=[-16.,-9.5,-25.,22.5,16.][i]
		var pos := Vector3(side * 3.0, -.08,z)
		# Face each curb's traffic direction, without changing road clearance.
		_spawn(pos, PI if side == 1.0 else 0.0, colors[i])

func _finish(panel: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://native/morozov_winter/parked.gdshader")
	material.set_shader_parameter("panel",panel)
	finishes.append(material)
	return material

# Weather is created after WinterStreet. Use the same city boundary as
# the ground and facades so the parked fleet cannot retain their atlas.
func set_winter(active: bool, mode: int):
	var library = load("res://native/north/street.gd")
	var town = library._plate("res://assets/morozov/facades/reflection.svg") if active else null
	var coating = preload("res://native/architecture_trim.tres")
	var spots = library._plate("res://assets/north/water_spots.jpg") if active else null
	for finish in finishes:
		finish.set_shader_parameter("town",town)
		finish.set_shader_parameter("deposits",spots)
		var panel: int = finish.get_shader_parameter("panel")
		if panel==1:
			preload("res://assets/pbr_library/catalog.gd").bind(finish,"pane","window",active)
		if panel==2:
			finish.set_shader_parameter("pressure_atlas",library._plate("res://assets/ground/winter_press.png") if active else null)
		if panel==0:
			for key in ["metal","metal_n","metal_arm"]:
				finish.set_shader_parameter(key,coating.get_shader_parameter(key) if active else null)
		preload("res://assets/pbr_library/catalog.gd").bind(finish,"snow","snow",active)
		if not active: continue
		finish.set_shader_parameter("night",float(mode==1))
		finish.set_shader_parameter("frost",[.36,.53,.94][mode])

func _shadow_shell() -> ArrayMesh:
	# Sample the same body and glass curves once for the five parked cars.
	# Neither wheel spokes, snow caps nor mirrors enter a shadow cascade.
	var m := preload("res://native/architecture_mesh.gd").new()
	var model := preload("res://native/morozov_winter/body.gd").new()
	for sample in [model.body_point,model.canopy_point]:
		for i in 12:
			for j in 10:
				var a: Vector3 = sample.call(i/12.,j/10.)
				var b: Vector3 = sample.call((i+1)/12.,j/10.)
				var c: Vector3 = sample.call((i+1)/12.,(j+1)/10.)
				var d: Vector3 = sample.call(i/12.,(j+1)/10.)
				m.face(a,b,c,d,Color.WHITE,0)
	for x in [-model.TRACK,model.TRACK]:
		for z in model.WHEEL_Z:
			m.box(Vector3(x,.44,z),Vector3(.30,.81,.69),Color.WHITE)
	return m.bake(true)

func _bake() -> void:
	var groups := {}
	for child in get_children():
		if child is MeshInstance3D:
			var mat: Material = child.material_override
			if not groups.has(mat):
				groups[mat] = []
			groups[mat].append(child)
	shared_mesh = ArrayMesh.new()
	# Stable order across both LOD meshes, independent of glTF node order.
	for mat in groups:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for child in groups[mat]:
			for index in child.mesh.get_surface_count():
				surface.append_from(child.mesh, index, child.transform)
		surface.set_material(mat)
		if mat == paint:
			paint_surface = shared_mesh.get_surface_count()
		surface.commit(shared_mesh)
		for child in groups[mat]:
			remove_child(child)
			child.free()
	for i in shared_mesh.get_surface_count():
		var indices := shared_mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array
		triangles_per_car += indices.size() / 3 if not indices.is_empty() else shared_mesh.surface_get_array_len(i) / 3

func _spawn(pos: Vector3, yaw: float, tint: Color) -> void:
	var body := StaticBody3D.new()
	body.name = "ParkedCar_%02d" % (cars.size() + 1)
	body.position = pos
	body.rotation.y = yaw
	add_child(body)
	var instance := MeshInstance3D.new()
	instance.name = "SculptedCar"
	instance.mesh = shared_mesh
	instance.scale = Vector3.ONE * .88
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var proxy := MeshInstance3D.new()
	proxy.name = "BodyShadow"
	proxy.mesh = shadow_mesh
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# Keep the independent shadow proxy active through the LOD switch.
	instance.visibility_range_end = 32.
	instance.visibility_range_end_margin = 2.
	var distant := MeshInstance3D.new()
	distant.mesh = distant_mesh
	distant.name = "FarBody"
	distant.scale = instance.scale
	distant.visibility_range_begin = 32.
	distant.visibility_range_begin_margin = 2.
	distant.visibility_range_end = 115.
	distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.add_child(proxy)
	var color_variant := _finish(0)
	color_variant.set_shader_parameter("lacquer",tint)
	instance.set_surface_override_material(paint_surface, color_variant)
	body.add_child(instance)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var bounds:=instance.transform*shared_mesh.get_aabb()
	box.size = Vector3(maxf(1.92,bounds.size.x),maxf(1.32,bounds.end.y),maxf(3.91,bounds.size.z))
	collision.shape = box
	collision.position = Vector3(bounds.get_center().x,box.size.y*.5,bounds.get_center().z)
	body.add_child(collision)
	distant.set_surface_override_material(paint_surface, color_variant)
	body.add_child(distant)
	cars.append(body)
