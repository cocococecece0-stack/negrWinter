extends RefCounted
## Native imported branch meshes, instanced in spatial sectors with discrete
## near/far silhouettes. Groundcover is a solid mesh rather than a billboard.
const DIR := "res://assets/environment/"
const CELL := 64.
var city: Node3D
var tree_meshes := {}
var groups := {}
var grass_mesh: ArrayMesh
var grass_mat := StandardMaterial3D.new()
var grass_groups := {}
var ground: StandardMaterial3D
var tree_count := 0
var grass_count := 0
var prng := RandomNumberGenerator.new()


func setup(parent: Node3D) -> void:
	city = parent
	prng.seed = 223917
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load(DIR + "bark.jpg")
	bark.normal_enabled = true
	bark.normal_texture = load(DIR + "bark_normal.jpg")
	bark.roughness = .91
	bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for kind in ["broadleaf", "silver_fir"]:
		var green := StandardMaterial3D.new()
		green.albedo_texture = load(DIR + ("broadleaf_foliage.png" if kind == "broadleaf" else "fir_foliage.png"))
		green.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		green.alpha_scissor_threshold = .29 if kind == "silver_fir" else .40
		green.cull_mode = BaseMaterial3D.CULL_DISABLED
		green.roughness = .85
		green.vertex_color_use_as_albedo = true
		green.backlight_enabled = true
		green.backlight = Color(.15,.20,.09)
		green.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		for variant in 2:
			for level in ["near", "far"]:
				var key := "%s_%d_%s" % [kind, variant, level]
				var scene: PackedScene = load(DIR + key + ".glb")
				var tmp := scene.instantiate()
				var obj: MeshInstance3D = tmp if tmp is MeshInstance3D else tmp.find_children("*","MeshInstance3D",true,false)[0]
				var mesh := obj.mesh as ArrayMesh
				mesh.surface_set_material(0,bark)
				mesh.surface_set_material(1,green)
				tree_meshes[key] = mesh
				tmp.free()
	grass_mat.albedo_color = Color("6d7040")
	grass_mat.roughness = .93
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.backlight_enabled = true
	grass_mat.backlight = Color(.19,.19,.07)
	var maker := SurfaceTool.new()
	maker.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 19:
		var base := Vector3(prng.randf_range(-.35,.35),0.,prng.randf_range(-.35,.35))
		var angle := prng.randf()*TAU
		var across := Vector3(cos(angle),0.,sin(angle))
		var bend := Vector3(sin(angle),0.,-cos(angle))
		var h := prng.randf_range(.16,.42)
		var thickness := prng.randf_range(.014,.029)
		var mid := base + Vector3.UP*h*.6 + bend*h*.18
		var tip := base + Vector3.UP*h + bend*h*.44
		var verts := [base-across*thickness,base+across*thickness,mid+across*thickness*.7,mid-across*thickness*.7,tip]
		for k in [0,1,2,0,2,3,3,2,4]:
			maker.set_normal(Vector3.UP.lerp(bend,.43).normalized())
			maker.set_color(Color(.62,.66,.51) if k<2 else Color(.94,.98,.82))
			maker.add_vertex(verts[k])
	grass_mesh = maker.commit()
	grass_mesh.surface_set_material(0,grass_mat)
	ground = StandardMaterial3D.new()
	ground.albedo_texture = load(DIR + "forest_ground.jpg")
	ground.normal_texture = load(DIR + "forest_ground_normal.jpg")
	ground.normal_enabled = true
	ground.roughness_texture = load(DIR + "forest_ground_rough.jpg")
	ground.roughness = .96
	ground.uv1_world_triplanar = true
	ground.uv1_triplanar = true
	ground.uv1_scale = Vector3.ONE * .58
	ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func tree(p: Vector3, height: float, broad: bool, frost := false, autumn := false) -> void:
	var kind := "broadleaf" if broad else "silver_fir"
	var key := "%s_%d" % [kind, prng.randi_range(0,1)]
	var cell := Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	var sk := "%s_%d_%d" % [key,cell.x,cell.y]
	if not groups.has(sk):
		groups[sk] = [key,[]]
	var scale := height/10.
	var basis := Basis(Vector3.UP,prng.randf()*TAU).scaled_local(Vector3(scale*prng.randf_range(.83,1.2), scale, scale*prng.randf_range(.89,1.15)))
	var tone := prng.randf_range(.78,1.)
	var tint := Color(tone,tone,.80*tone)
	if frost:
		tint = Color(1.0,1.0,1.0)
	elif autumn:
		tint = Color(1.0,.72,.40)
	groups[sk][1].append([Transform3D(basis,p),tint])
	tree_count += 1


func grass(p: Vector3, count: int, radius: float, frost := false) -> void:
	var cell := Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	if not grass_groups.has(cell):
		grass_groups[cell] = []
	for n in count:
		var r := sqrt(prng.randf())*radius
		var a := prng.randf()*TAU
		var pt := p + Vector3(cos(a)*r,0.,sin(a)*r)
		var s := prng.randf_range(.46,1.5)
		var tint := Color(.72,.81,.65) if frost else Color(.8,prng.randf_range(.8,1.),.63)
		grass_groups[cell].append([Transform3D(Basis(Vector3.UP,prng.randf()*TAU).scaled_local(Vector3(s,s,s)),pt),tint])
		grass_count += 1


func _batch(mesh: Mesh, transforms: Array, near: float, far: float, shadows: bool) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i,transforms[i][0])
		multi.set_instance_color(i,transforms[i][1])
	var obj := MultiMeshInstance3D.new()
	obj.multimesh = multi
	obj.visibility_range_begin = near
	obj.visibility_range_end = far
	obj.visibility_range_begin_margin = 8.
	obj.visibility_range_end_margin = 8.
	if not shadows:
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(obj)
	return obj


func finish() -> void:
	for g in groups.values():
		_batch(tree_meshes[g[0]+"_near"],g[1],0.,116.,true)
		_batch(tree_meshes[g[0]+"_far"],g[1],116.,745.,false)
	for cluster in grass_groups.values():
		_batch(grass_mesh,cluster,0.,70.,false)
	groups.clear()
	grass_groups.clear()
