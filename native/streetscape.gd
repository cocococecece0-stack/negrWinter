extends RefCounted
## Authentic CC0 imported street models, with independent lamp weather state.
const BASE := "res://assets/streetscape/"
var lamp_mesh: Mesh
var lamp_glow := StandardMaterial3D.new()
var cafe_parts := []
var facade_parts := {}
var light_sources: Array[OmniLight3D] = []
var facade_sections := 0
var cafe_count := 0
var lamp_count := 0


func _load_scene(id: String) -> Node3D:
	var path := BASE + id + "/" + id + ".gltf"
	var resource: PackedScene = load(path)
	return resource.instantiate()


func setup() -> void:
	var fixture := _load_scene("street_lamp_01")
	var model: MeshInstance3D = fixture if fixture is MeshInstance3D else fixture.find_children("*","MeshInstance3D",true,false)[0]
	lamp_mesh = model.mesh
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.66,.73,.70,.19)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = .18
	glass.metallic = 0.
	glass.metallic_specular = .62
	lamp_glow.albedo_color = Color("e5d9bf")
	lamp_glow.roughness = .28
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color("ffbc75")
	lamp_glow.emission_energy_multiplier = 2.4
	for j in lamp_mesh.get_surface_count():
		var surface := lamp_mesh.surface_get_material(j)
		if surface.resource_name.contains("bulb"):
			lamp_mesh.surface_set_material(j,lamp_glow)
		elif surface.resource_name.contains("glass"):
			lamp_mesh.surface_set_material(j,glass)
	fixture.free()
	var cafe := _load_scene("outdoor_table_chair_set_01")
	for node in cafe.find_children("*","MeshInstance3D",true,false):
		cafe_parts.append([node.mesh,node.transform])
	cafe.free()
	var stock := _load_scene("apartment_kit")
	for node in stock.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = node.mesh
		for j in mesh.get_surface_count():
			var material := mesh.surface_get_material(j)
			if material.resource_name.contains("glass"):
				var window := StandardMaterial3D.new()
				window.albedo_color = Color("435660")
				window.roughness = .16
				window.metallic_specular = .65
				mesh.surface_set_material(j,window)
		facade_parts[str(node.name)] = mesh
	stock.free()


func set_daylight(day: bool) -> void:
	lamp_glow.emission_energy_multiplier = 0.01 if day else 2.4
	lamp_glow.albedo_color = Color("b9b6a3") if day else Color("ffdec3")
	for l in light_sources:
		l.visible = not day


func lamp(parent: Node3D,p: Vector3, yaw: float) -> void:
	var fixture := MeshInstance3D.new()
	fixture.name = "CastIronLamp"
	fixture.mesh = lamp_mesh
	parent.add_child(fixture)
	fixture.position = p
	fixture.rotation.y = yaw
	fixture.scale = Vector3.ONE*1.08
	fixture.visibility_range_end = 230.
	fixture.visibility_range_end_margin = 12.
	lamp_count += 1
	if absf(p.z-16.) < 42.:
		var light := OmniLight3D.new()
		parent.add_child(light)
		light.position = p+Vector3.UP*3.54
		light.light_color = Color("ffc38b")
		light.light_energy = 2.65
		light.omni_range = 8.5
		light.omni_attenuation = 1.5
		light_sources.append(light)


func cafe(parent: Node3D,p: Vector3,yaw: float) -> void:
	var root := Node3D.new()
	root.name = "CafeTerrace"
	parent.add_child(root)
	root.position = p
	root.rotation.y = yaw
	root.scale = Vector3.ONE*1.10
	for part in cafe_parts:
		var item := MeshInstance3D.new()
		item.mesh = part[0]
		item.transform = part[1]
		item.visibility_range_end = 90.
		item.visibility_range_end_margin = 7.
		root.add_child(item)
	cafe_count += 1


func apartment(parent: Node3D,w: float,d: float,h: float,facing: float,serial: int) -> void:
	# Modules own their detailed openings, sills, frames, original facade
	# plaster and mouldings. Local source tile is 3m wide/3m tall, origin on
	# the right-hand edge, outward face +Z in glTF.
	var frontage := Node3D.new()
	frontage.name = "ApartmentStonework"
	parent.add_child(frontage)
	var floors := int(floor((h-5.36)/3.65))
	if floors < 1:
		return
	var parts := {}
	var count := 7
	var pitch := d/float(count)
	var rotation := Basis(Vector3.UP,facing*PI*.5)
	for row in floors:
		for bay in count:
			var suffix := "09" if posmod(bay+row+serial,3)==0 else "01"
			var z := -d*.5+(float(bay)+.5-facing*.5)*pitch
			var position := Vector3(facing*(w*.5+.47),5.37+row*3.65,z)
			var pose := Transform3D(rotation.scaled_local(Vector3(pitch/3.,3.65/3.,.94)),position)
			for key in ["door_window_small_"+suffix,"wall_door_window_small_"+suffix]:
				if not parts.has(key):
					parts[key]=[]
				parts[key].append(pose)
			# Full-width moulding across repeated module bays at roofline.
			if row == floors-1:
				var key := "cornice_standard_standard_01"
				if not parts.has(key):
					parts[key]=[]
				parts[key].append(Transform3D(rotation.scaled_local(Vector3(pitch/3.,.85,.94)),position+Vector3(0,3.36,0)))
	for key in parts:
		if not facade_parts.has(key):
			push_error("Missing authentic facade module "+key)
			continue
		var mesh: Mesh = facade_parts[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = parts[key].size()
		for j in mm.instance_count:
			mm.set_instance_transform(j,parts[key][j])
		var detail := MultiMeshInstance3D.new()
		detail.multimesh = mm
		detail.visibility_range_end = 220.
		detail.visibility_range_end_margin = 20.
		frontage.add_child(detail)
		facade_sections += mm.instance_count
