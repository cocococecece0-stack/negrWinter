extends Node3D
## Shared cast-iron lamp from the existing CC0 streetscape. A small baked
## fixture is available when the optional asset is not present.
const LAMP_PATH := "res://assets/streetscape/street_lamp_01/street_lamp_01.gltf"
var lamp_asset_used := false
var lamp_mesh: Mesh
var bulbs := StandardMaterial3D.new()
var lights: Array[OmniLight3D] = []
var fixture_count := 0

func _ready() -> void:
	bulbs.albedo_color = Color("efcc98")
	bulbs.emission_enabled = true
	bulbs.emission = Color("ffc17c")
	bulbs.emission_energy_multiplier = 1.4
	bulbs.roughness = .28
	lamp_mesh = _import_mesh()
	if lamp_mesh == null:
		lamp_mesh = _fallback_mesh()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = lamp_mesh
	instances.instance_count = 14
	for side in [-1, 1]:
		for index in 7:
			var pos := Vector3(side * 8.8, .02, -18.0 + index * 6.0)
			var pose := Transform3D(Basis(Vector3.UP, 0.0 if side < 0 else PI), pos)
			instances.set_instance_transform(fixture_count, pose)
			fixture_count += 1
			var light := OmniLight3D.new()
			light.position = pos + Vector3.UP * 3.54
			light.light_energy = .85
			light.omni_range = 6.0
			light.light_color = Color("ffca92")
			light.omni_attenuation = 1.45
			light.shadow_enabled = false
			light.distance_fade_enabled = true
			light.distance_fade_begin = 23. if preload("res://native/morozov_visual_profile.gd").mobile() else 42.
			light.distance_fade_length = 9.
			add_child(light)
			lights.append(light)
	var batch := MultiMeshInstance3D.new()
	batch.name = "StreetFixtures"
	batch.multimesh = instances
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

func _import_mesh() -> Mesh:
	if not ResourceLoader.exists(LAMP_PATH):
		return null
	var packed := load(LAMP_PATH) as PackedScene
	if packed == null:
		return null
	var fixture := packed.instantiate()
	var model := fixture as MeshInstance3D
	if model == null:
		var parts := fixture.find_children("*", "MeshInstance3D", true, false)
		if not parts.is_empty():
			model = parts[0] as MeshInstance3D
	var mesh: Mesh
	if model != null and model.mesh != null:
		# Never mutate the main city's imported shared material.
		mesh = model.mesh.duplicate() as Mesh
		for i in mesh.get_surface_count():
			var surface := mesh.surface_get_material(i)
			if surface != null and surface.resource_name.to_lower().contains("bulb"):
				mesh.surface_set_material(i, bulbs)
		lamp_asset_used = true
	fixture.free()
	return mesh

func _fallback_mesh() -> ArrayMesh:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("30383e")
	iron.metallic = .55
	iron.roughness = .62
	var mesh := ArrayMesh.new()
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in [[.32, .13, .22, .12], [.16, .09, .72, .58], [.074, .048, 2.59, 2.08],
			[.20, .12, .15, 3.43], [.25, .05, .23, 3.89]]:
		var cylinder := CylinderMesh.new()
		cylinder.bottom_radius = part[0]
		cylinder.top_radius = part[1]
		cylinder.height = part[2]
		cylinder.radial_segments = 12
		cylinder.rings = 1
		steel.append_from(cylinder, 0, Transform3D(Basis.IDENTITY, Vector3(0, part[3], 0)))
	for x in [-1, 1]:
		for z in [-1, 1]:
			var strut := BoxMesh.new()
			strut.size = Vector3(.035, .31, .035)
			steel.append_from(strut, 0, Transform3D(Basis.IDENTITY, Vector3(x * .12, 3.65, z * .12)))
	steel.set_material(iron)
	steel.commit(mesh)
	var luminous := SurfaceTool.new()
	luminous.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := BoxMesh.new()
	glass.size = Vector3(.23, .29, .23)
	luminous.append_from(glass, 0, Transform3D(Basis.IDENTITY, Vector3(0, 3.65, 0)))
	luminous.set_material(bulbs)
	luminous.commit(mesh)
	return mesh

func set_weather(mode: int) -> void:
	var energy := [.85, 1.8, .95][posmod(mode, 3)] as float
	bulbs.emission_energy_multiplier = [.9, 2.3, 1.5][posmod(mode, 3)]
	for light in lights:
		light.light_energy = energy
