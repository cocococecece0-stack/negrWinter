extends Node3D
## Repeatable street dressing with batched meshes: mobile-friendly visual density.
var batch_count := 0
var real_tree_assets := false
var tree_count := 0
var foliage: ShaderMaterial
const Lots = preload("res://native/morozov_winter/clearance.gd")
var fir_plots: Array[Transform3D] = []
const TREE_PATH := "res://assets/environment/"

func _ready() -> void:
	var snow: Material = get_parent().get_node("WinterStreet").materials.snow
	var metal := _mat(Color(0.20, 0.25, 0.30), 0.47)
	var bark := _mat(Color(0.19, 0.16, 0.15), 0.96)
	var needles := _mat(Color(0.10, 0.23, 0.22), 0.91)
	var kerb = preload("res://native/severnaya/kerb.gd")
	var ice: Material = get_parent().get_node("WinterStreet").materials.ice
	# One MultiMesh draw per material and primitive type, no per-prop scripts.
	var drift := _windrow()
	_add_batch(drift, snow, _snow_drifts())
	get_child(-1).name = "CurbSnow"
	_add_batch(kerb.profile(),kerb.surface(),_curbs())
	get_child(-1).name = "Kerbstones"
	_batch_boxes(_bollards(), metal, Vector3.ONE)
	_add_batch(drift,ice,_icy_edges())
	get_child(-1).name = "CurbIce"
	if not _real_firs():
		_batch_cylinders(_tree_trunks(), bark, 0.13, 2.3)
		_batch_cones(_tree_canopies(), needles, 1.2, 3.1)
		_batch_cones(_snowy_tree_tips(), snow, 0.63, 1.0)
		tree_count = 16

# Two smooth rings. The lowest one is buried, with the same footprint
# and instance transforms as the old windrow. Ice shares the index buffer.
func _windrow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(.54,.47))
	st.add_vertex(Vector3(.04,.425,-.03))
	const N := 10
	for row in 2:
		for i in N:
			var a := i*TAU/N
			var v := Vector3(cos(a),0.,sin(a))
			var r := .475+.051*cos(3.*a)+.043*sin(4.*a)+.034*sin(6.*a+.9)
			var p: Vector3 = v*r*[.665,1.][row]
			p.y = [.244,-.28][row]+.065*sin(3.*a+.51*row)+.054*sin(5.*a)
			st.set_normal((Vector3.UP+v*[.59,1.23][row]).normalized())
			st.set_uv(Vector2(.5+p.x,.5+p.z))
			st.add_vertex(p)
	for i in N:
		var a := 1+i
		var b := 1+(i+1)%N
		for index in [0,a,b]: st.add_index(index)
		for index in [a,a+N,b,b,a+N,b+N]: st.add_index(index)
	st.generate_tangents()
	return st.commit()

func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _add_batch(mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	batch_count += 1

func _batch_boxes(items: Array[Transform3D], material: Material, _unused: Vector3) -> void:
	_add_batch(BoxMesh.new(), material, items)

func _batch_cylinders(items: Array[Transform3D], material: Material, radius: float, height: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.75
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	_add_batch(mesh, material, items)

func _batch_cones(items: Array[Transform3D], material: Material, radius: float, height: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	_add_batch(mesh, material, items)

func _transform(pos: Vector3, scale: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(scale), pos)

func _snow_drifts() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 20:
			var z := -19.0+i*2.0+.24*sin(i*7.7+side)
			var width := .97+.33*cos(i*2.1+side)+.17*sin(i*9.1)
			var yaw := .18*cos(i*3.8)
			items.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(1.6+width,.4+width*.4,3.25)),Vector3(side*9.2,.015,z)))
			items.append(Transform3D(Basis(Vector3.UP,-yaw).scaled_local(Vector3(width*1.32,.29+width*.32,3.42+.34*sin(i*3.47))),Vector3(side*5.01,-.047,z+.33)))
	return items

func _curbs() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 20:
			items.append(_transform(Vector3(side * 5.08, -0.04, -19.0 + i * 2.0), Vector3(0.18, 0.17, 1.95)))
	return items

func _bollards() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 12:
			items.append(_transform(Vector3(side * 6.1, 0.36, -18.0 + i * 3.3), Vector3(0.13, 0.72, 0.13)))
	return items

func _icy_edges() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for i in 17:
		var z := -18.0 + i * 2.3
		items.append(_transform(Vector3(-4.62, -0.082, z), Vector3(0.87, 0.017, 1.95)))
		items.append(_transform(Vector3(4.62, -0.082, z + 0.5), Vector3(1.12, 0.017, 1.34)))
	return items

func _tree_trunks() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 8:
			items.append(_transform(Lots.placement(side,i,2.4).origin+Vector3.UP*(1.2+.12), Vector3.ONE))
	return items

func _tree_canopies() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 8:
			items.append(_transform(Lots.placement(side,i,2.4).origin+Vector3.UP*(3.3+.12), Vector3.ONE))
	return items

func _snowy_tree_tips() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 8:
			items.append(_transform(Lots.placement(side,i,2.4).origin+Vector3.UP*(4.65+.12), Vector3.ONE))
	return items


# Use the existing game's two original fir models, photographic twig cards,
# and bark materials. Unlike the old cones, the silhouette has actual branches.
func _real_firs() -> bool:
	var bark_path := TREE_PATH + "bark.jpg"
	var normal_path := TREE_PATH + "bark_normal.jpg"
	var foliage_path := "res://assets/two_city_v5/fir.png"
	if not ResourceLoader.exists(bark_path) or not ResourceLoader.exists(normal_path) or not ResourceLoader.exists(foliage_path):
		return false
	var maps = preload("res://native/morozov_surface_detail.gd")
	var bark := preload("res://native/vegetation/wood.gd").bark(true)
	foliage = ShaderMaterial.new()
	foliage.shader = preload("res://native/morozov_fir.gdshader")
	foliage.set_shader_parameter("needles", maps.vram_plate(foliage_path))
	foliage.set_shader_parameter("needle_n",maps.vram_plate("res://assets/two_city_v5/fir_nor_gl.jpg",true))
	foliage.set_shader_parameter("needle_arm",maps.vram_plate("res://assets/two_city_v5/fir_arm.jpg"))
	preload("res://assets/pbr_library/catalog.gd").bind(foliage,"powder","snow")
	var meshes := {}
	for variant in 2:
		for level in ["near", "far"]:
			var key := "%d_%s" % [variant, level]
			var path := TREE_PATH + "silver_fir_" + key + ".glb"
			if not ResourceLoader.exists(path):
				return false
			var scene := load(path) as PackedScene
			var tree := scene.instantiate()
			var part := tree as MeshInstance3D
			if part == null:
				var children := tree.find_children("*", "MeshInstance3D", true, false)
				if not children.is_empty():
					part = children[0] as MeshInstance3D
			if part == null or part.mesh == null or part.mesh.get_surface_count() < 2:
				tree.free()
				return false
			var mesh := part.mesh.duplicate() as Mesh
			mesh.surface_set_material(0, bark)
			mesh.surface_set_material(1, foliage)
			meshes[key] = mesh
			tree.free()
	var radii := []
	for variant in 2:
		radii.append(Lots.canopy([meshes["%d_near"%variant],meshes["%d_far"%variant]]))
	# Batch each side and variant separately. Near/far ranges are evaluated
	# at the batch center; four small cells keep the transition predictable.
	for side in [-1, 1]:
		for cell in 2:
			for variant in 2:
				var transforms: Array[Transform3D] = []
				for j in 2:
					var i := cell * 4 + j * 2 + variant
					var pose := Lots.placement(side,i,radii[variant])
					transforms.append(pose)
					fir_plots.append(pose)
					tree_count += 1
				# Both levels must switch around the same centre, including
				# asymmetric boughs and the rotation of each individual tree.
				var bounds: AABB = meshes["%d_near"%variant].get_aabb().merge(meshes["%d_far"%variant].get_aabb())
				var box: AABB = transforms[0]*bounds
				box = box.merge(transforms[1]*bounds)
				for level in ["near", "far"]:
					var key := "%d_%s" % [variant, level]
					_add_batch(meshes[key], null, transforms)
					var batch := get_child(get_child_count() - 1) as MultiMeshInstance3D
					batch.custom_aabb = box.grow(Lots.GUARD)
					batch.name = "Fir_%d_%d_%s" % [side, cell, key]
					batch.visibility_range_begin = 0.0 if level == "near" else 27.0
					batch.visibility_range_end = 27.0 if level == "near" else 95.0
	# The same sixteen pivots drive the two mesh LODs and a single
	# permanent trunk body. No collision for needles or ghost canopy.
	var stems:=StaticBody3D.new()
	stems.name="FirTrunks"
	add_child(stems)
	var capsule:=CapsuleShape3D.new()
	capsule.height=2.65
	capsule.radius=.164
	for pivot in fir_plots:
		var trunk:=CollisionShape3D.new()
		trunk.shape=capsule
		trunk.position=pivot.origin+Vector3.UP*1.25
		stems.add_child(trunk)
	real_tree_assets = true
	return true
