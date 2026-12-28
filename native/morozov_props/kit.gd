extends RefCounted
## Text meshes compiled from the exact three Blender exports. No resources
## belonging to other cities or imported scans are mutated.
const Visual = preload("res://native/morozov_visual_profile.gd")
const ROOT := "res://assets/morozov_props/"
const ENAMELS := ["417478","28544e","ac552d","266080","628777","405878","be6334","bb4736"]
const BOARD := "res://assets/streetscape/outdoor_table_chair_set_01/textures/outdoor_table_chair_set_01_table_"
enum Library { COLUMN, YARD, STOP, ROOM, WORKS, FREIGHT, COACH, ESTATE }
static var finishes := {}

static func mesh(model: String, far := false) -> ArrayMesh:
	var profile := "mobile_far" if far else "mobile" if Visual.mobile() else "pc"
	return load(ROOT+profile+"/"+model+".obj") as ArrayMesh

static func finish(district: int, library := Library.COLUMN) -> ShaderMaterial:
	var key := Vector2i(district,library)
	# Hold only weak references between visits. Instances keep their own
	# material alive for the lifetime of the tile or lamp batch.
	if finishes.has(key):
		var cached: ShaderMaterial = finishes[key].get_ref()
		if cached: return cached
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/morozov_props/surface.gdshader")
	mat.set_shader_parameter("per_container",library==Library.FREIGHT)
	mat.set_shader_parameter("enamel",Color(ENAMELS[district]))
	mat.set_shader_parameter("plate",preload("res://assets/blue_metal_plate_diff_1k.jpg"))
	mat.set_shader_parameter("plate_normal",preload("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	mat.set_shader_parameter("plate_arm",preload("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	if library in [Library.STOP,Library.WORKS]:
		mat.set_shader_parameter("cement",load("res://assets/cracked_concrete_wall_diff_1k.jpg"))
		mat.set_shader_parameter("cement_normal",load("res://assets/cracked_concrete_wall_nor_gl_1k.jpg"))
		mat.set_shader_parameter("cement_arm",load("res://assets/architecture/grey_plaster_arm_1k.jpg"))
	if library in [Library.STOP,Library.ROOM,Library.COACH,Library.ESTATE]:
		var spots = load("res://native/north/street.gd")._plate("res://assets/north/water_spots.jpg")
		mat.set_shader_parameter("spots",spots)
	if library==Library.ESTATE:
		mat.set_shader_parameter("enamel",Color(["506571","823b31","3d5854","596178","7a795c","435069","754730","395855"][district]))
		mat.set_shader_parameter("estate",true)
	if library==Library.COACH:
		mat.set_shader_parameter("coach",true)
		mat.set_shader_parameter("die_gl",load("res://assets/morozov_v4/louvres_gl.png"))
		mat.set_shader_parameter("die_orm",load("res://assets/morozov_v4/louvres_orm.png"))
	if library==Library.STOP:
		var town = load("res://native/north/street.gd")._plate("res://assets/morozov/facades/reflection.svg")
		mat.set_shader_parameter("town",town)
	if library!=Library.COLUMN:
		mat.set_shader_parameter("timber",load(BOARD+"diff_1k.jpg"))
		mat.set_shader_parameter("timber_normal",load(BOARD+"nor_gl_1k.jpg"))
		mat.set_shader_parameter("timber_arm",load(BOARD+"arm_1k.jpg"))
		if library!=Library.ROOM:
			# Share the three already imported and mipmapped Snow 02 scans.
			# The northern street holds a weak cache of software-decoded BC7.
			var north = load("res://native/north/street.gd")
			for suffix in ["diff","nor_gl","arm"]:
				var map: Texture2D = north._plate("res://assets/north/snow_02_"+suffix+".jpg")
				mat.set_shader_parameter("cover_"+suffix,map)
	if district==0 and library==Library.STOP:
		# The M10 frame, receiver and diagram do not have wood UVs.
		# Their bench has its own YARD binding. Share its three sampler
		# positions with the joinery atlas, staying at fourteen samplers.
		var catalog = preload("res://assets/pbr_library/catalog.gd")
		var plates = preload("res://native/north/street.gd")
		mat.set_shader_parameter("m10",true)
		for i in 3:
			var suffix: String = ["","_normal","_arm"][i]
			mat.set_shader_parameter("timber"+suffix,plates._plate(catalog.path("window",i)))
			mat.set_shader_parameter("cement"+suffix,plates._plate(catalog.path("slab",i)))
	finishes[key] = weakref(mat)
	return mat

static func batch(parent: Node3D, model: String, district: int, far: bool, library := Library.COLUMN) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = library==Library.FREIGHT
	mm.mesh = mesh(model,far)
	var node := MultiMeshInstance3D.new()
	node.name = "%s_%d_%s" % [model,district,"Far" if far else "Near"]
	node.multimesh = mm
	node.material_override = finish(district,library)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func fill(node: MultiMeshInstance3D, poses: Array) -> void:
	var mm := node.multimesh
	if mm.instance_count<poses.size():
		mm.instance_count = poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
	mm.visible_instance_count = poses.size()
	node.visible = not poses.is_empty()


# Give the low model exactly the same visibility centre. Different bounds
# at a shared threshold otherwise yield a ring of missing or doubled props.
static func group(parent: Node3D, model: String, district: int, poses: Array, split: float, end: float, library := Library.YARD):
	var near := batch(parent,model,district,false,library)
	var far := batch(parent,model,district,true,library)
	var bounds := near.multimesh.mesh.get_aabb().merge(far.multimesh.mesh.get_aabb())
	var box: AABB = poses[0]*bounds
	for pose: Transform3D in poses: box = box.merge(pose*bounds)
	for node in [near,far]:
		fill(node,poses)
		node.custom_aabb = box
	near.visibility_range_end = split
	far.visibility_range_begin = split
	far.visibility_range_end = end
	far.visibility_range_end_margin = 3.

# For a single fixture, two MeshInstances avoid two one-entry instance
# buffers. The children also follow an articulated or streamed parent.
static func fixture(parent: Node3D, label: String, model: String, district: int, pose: Transform3D, split: float, end: float, library := Library.STOP) -> MeshInstance3D:
	var near := MeshInstance3D.new()
	var far := MeshInstance3D.new()
	near.name = label
	far.name = "Distant"
	near.mesh = mesh(model)
	far.mesh = mesh(model,true)
	var box := near.mesh.get_aabb().merge(far.mesh.get_aabb())
	for node in [near,far]:
		node.material_override = finish(district,library)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = box
	near.transform = pose
	near.visibility_range_end = split
	far.visibility_range_begin = split
	far.visibility_range_end = end
	if end>0.: far.visibility_range_end_margin = 3.
	near.add_child(far)
	parent.add_child(near)
	return near
