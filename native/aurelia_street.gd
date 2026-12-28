extends RefCounted
## The street furniture and planted verges are culled per streamed tile.
const PROPS := ["painted_wooden_bench", "metal_trash_can", "fire_hydrant"]
var tables: Array[Transform3D] = []
var arcade: Array[Transform3D] = []
var meshes := {}
var finishes := {}
var lens_mesh := CylinderMesh.new()
var gardens := preload("res://native/aurelia_art/gardens.gd").new()
var branches := MultiMesh.new()
var trees := MultiMesh.new()
var planted: Array[Transform3D] = []

func _init():
	lens_mesh.top_radius = .136
	lens_mesh.bottom_radius = .136
	lens_mesh.height = .072
	lens_mesh.radial_segments = 12
	var mobile := preload("res://native/morozov_visual_profile.gd").mobile()
	for id in PROPS+["bistro"]:
		var file: String = "aurelia_art/bistro" if id=="bistro" else "scans/"+id
		var source: Node = load("res://assets/%s.glb" % file).instantiate()
		var model: MeshInstance3D = source if source is MeshInstance3D else source.find_children("*","MeshInstance3D",true,false)[0]
		meshes[id] = model.mesh
		source.free()
		# Reuse the resident campaign bench sheets. The other two street
		# scans only need 512px maps on mobile.
		var compact: bool = id=="bistro" or (mobile and id!="painted_wooden_bench")
		var path := "res://assets/aurelia_art/%s_"%id
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(path+"diff.png" if compact else "res://assets/%s_diff_1k.jpg"%id)
		mat.normal_enabled = true
		mat.normal_texture = load(path+"nor_gl.png" if compact else "res://assets/%s_nor_gl_1k.jpg"%id)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var orm: Texture2D = load(path+"arm.png")
		mat.ao_enabled = true
		mat.ao_texture = orm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness_texture = orm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.
		mat.metallic_texture = orm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		finishes[id] = mat
	_planters()

func _planters():
	# Reuse one copy of the lightweight Woodland crown and its bark and leaf
	# scans. A private mesh keeps the campaign materials untouched.
	var path := "res://assets/environment/"
	var source: Node = load(path+"broadleaf_0_far.glb").instantiate()
	var part := source as MeshInstance3D
	if not part: part = source.find_children("*","MeshInstance3D",true,false)[0]
	var tree := part.mesh.duplicate() as ArrayMesh
	source.free()
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load(path+"bark.jpg")
	bark.normal_enabled = true
	bark.normal_texture = load(path+"bark_normal.jpg")
	bark.roughness_texture = load("res://assets/pbr_library/bark_arm_1k.jpg")
	bark.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	bark.ao_enabled = true
	bark.ao_texture = bark.roughness_texture
	bark.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	tree.surface_set_material(0,bark)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://native/aurelia_canopy.gdshader")
	leaves.set_shader_parameter("foliage",load(path+"broadleaf_foliage.png"))
	tree.surface_set_material(1,leaves)
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = tree
	trees.instance_count = 4
	for i in 4:
		var scale_value := .43+.04*posmod(i*3,4)
		var basis := Basis(Vector3.UP,i*1.73).scaled_local(Vector3.ONE*scale_value)
		var p := Vector3(-11 if i<2 else 11,.81,-36 if i%2 else 36)
		planted.append(Transform3D(basis,p))
		trees.set_instance_transform(i,planted[i])

	source = load(path+"broadleaf_0_near.glb").instantiate()
	part = source as MeshInstance3D
	if not part: part = source.find_children("*","MeshInstance3D",true,false)[0]
	var high := part.mesh.duplicate() as ArrayMesh
	source.free()
	high.surface_set_material(0,bark)
	high.surface_set_material(1,leaves)
	branches.transform_format = MultiMesh.TRANSFORM_3D
	branches.mesh = high
	branches.instance_count = trees.instance_count
	for i in trees.instance_count: branches.set_instance_transform(i,planted[i])

func furnish(body: StaticBody3D, manager, station: bool):
	var foliage := MultiMeshInstance3D.new()
	foliage.name = "PlanterTrees"
	foliage.multimesh = trees
	foliage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foliage.visibility_range_begin = 51.
	foliage.visibility_range_begin_margin = 0.
	foliage.visibility_range_end = 126.
	foliage.visibility_range_end_margin = 8.
	foliage.hide()
	body.add_child(foliage)
	var close := MultiMeshInstance3D.new()
	close.name = "PlaneTrees"
	close.multimesh = branches
	close.visibility_range_end = 51.
	close.hide()
	body.add_child(close)
	var sources := {"canopy":planted}
	if not tables.is_empty():
		sources["bistro"] = tables.duplicate()
		tables.clear()
	body.set_meta("street_props",sources)
	gardens.finish(body)
	for id in PROPS:
		var placements: Array[Transform3D] = []
		if id=="painted_wooden_bench":
			placements.append_array(arcade)
			arcade.clear()
		for side in [-1,1]:
			for end in [-1,1]:
				var pos := Vector3(10.6*side,-.09,21.0*end)
				var size := Vector3(.5,.84,1.96)
				var stretch := 1.68
				if id == "metal_trash_can":
					if station and side == -1 and end == 1: continue
					pos.z = 23.4*end
					size = Vector3(.56,.91,.78)
					stretch = 1.
				elif id == "fire_hydrant":
					pos = Vector3(7.95*side,-.09,13.0*end)
					size = Vector3(.31,.8,.28)
					stretch = 1.
				var basis := Basis(Vector3.UP,-side*PI*.5) * Basis.from_scale(Vector3(stretch,1,1))
				placements.append(Transform3D(basis,pos))
				manager._solid(body,pos+Vector3.UP*size.y*.5,size)
		var batch := MultiMeshInstance3D.new()
		batch.name = id
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = meshes[id]
		batch.multimesh.instance_count = placements.size()
		for i in placements.size():
			batch.multimesh.set_instance_transform(i,placements[i])
		batch.material_override = finishes[id]
		batch.visibility_range_end = 115
		batch.visibility_range_end_margin = 8
		sources[id] = placements
		batch.hide()
		body.add_child(batch)


func crossing(body: StaticBody3D, road: Array, local: Vector3, flow, manager):
	var dark := Color("23353c")
	var paint := Color("e2dfcd")
	var closed: bool = flow.closed(local.x,local.z)
	var lenses := MultiMesh.new()
	if not closed:
		lenses.mesh = lens_mesh
		lenses.transform_format = MultiMesh.TRANSFORM_3D
		lenses.use_custom_data = true
		lenses.instance_count = 16
	for i in 4:
		var axis := Basis(Vector3.UP,i*PI*.5)
		if closed:
			# Keep the approach to the panoramic lift open on foot.
			for side in [-1,1]:
				manager._solid(body,axis*Vector3(side*3.6,.44,16),axis_scale(i,5.6,1.05,.2))
				for y in [.42,.83]:
					road.append([axis*Vector3(side*3.6,y,16),axis_scale(i,5.6,.25,.18),paint,0])
					for j in 4:
						road.append([axis*Vector3(side*(1.5+j*1.4),y,16.1),axis_scale(i,.64,.25,.04),Color("e8662a"),0])
				for x in [1.4,5.8]:
					road.append([axis*Vector3(side*x,.42,16),axis_scale(i,.15,1.,.15),dark,3])
			continue
		for stripe in 9:
			road.append([axis*Vector3(stripe*1.4-5.6,-.064,8.8),axis_scale(i,.7,.01,3.),paint,0])
		road.append([axis*Vector3(3.5,-.06,11.),axis_scale(i,6.6,.015,.32),paint,0])
		road.append([axis*Vector3(7.52,2.4,11.4),Vector3(.17,5,.17),dark,3])
		road.append([axis*Vector3(5.4,4.86,11.4),axis_scale(i,4.4,.16,.16),dark,3])
		road.append([axis*Vector3(3.35,4.24,11.4),axis_scale(i,.52,1.27,.32),dark,3])
		road.append([axis*Vector3(7.52,2.25,11.4),axis_scale(i,.45,.48,.35),dark,3])
		for j in 4:
			var point := Vector3(7.52,2.25,11.6) if j==3 else Vector3(3.35,3.86+j*.38,11.58)
			lenses.set_instance_transform(i*4+j,Transform3D(axis*Basis(Vector3.RIGHT,PI*.5),axis*point))
			lenses.set_instance_custom_data(i*4+j,Color(float(i%2),float(j)/3.,0,1))
	if closed: return
	var mount := Node3D.new()
	mount.name = "Crossing"
	body.add_child(mount)
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = lenses
	lights.material_override = flow.lights
	lights.visibility_range_end = 135.
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(lights)

static func axis_scale(i: int, x: float,y: float,z: float) -> Vector3:
	return Vector3(x,y,z) if i%2==0 else Vector3(z,y,x)
