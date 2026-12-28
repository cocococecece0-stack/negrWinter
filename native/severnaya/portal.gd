extends RefCounted

const Catalog = preload("res://assets/pbr_library/catalog.gd")
const North = preload("res://native/north/street.gd")
const Profile = preload("res://native/morozov_visual_profile.gd")
const ROOT := "res://assets/severnaya/"

static func assemble(parent: Node3D):
	var split := 37. if Profile.mobile() else 55.
	for distant in [false,true]:
		var tier := "mobile_far" if distant else ("mobile" if Profile.mobile() else "pc")
		var scene := load(ROOT+tier+".glb") as PackedScene
		var source := scene.instantiate()
		var part := source as MeshInstance3D
		if not part: part = source.find_children("*","MeshInstance3D",true,false)[0]
		var skin := MeshInstance3D.new()
		skin.name = "PortalFar" if distant else "Portal"
		skin.mesh = part.mesh
		source.free()
		# Both exports share one AABB centre for hysteresis at the switch.
		skin.custom_aabb = AABB(Vector3(-9.,-.1,-.1),Vector3(18.,13.8,18.2))
		skin.visibility_range_begin = split if distant else 0.
		skin.visibility_range_end = 108. if distant else split
		skin.visibility_range_begin_margin = 1. if distant else 0.
		skin.visibility_range_end_margin = 5. if distant else 1.
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = preload("res://native/severnaya/portal.gdshader")
		Catalog.bind(material,"masonry","precast")
		Catalog.bind(material,"cladding","enamel")
		Catalog.bind(material,"joinery","window")
		Catalog.bind(material,"snow","snow")
		material.set_shader_parameter("town",North._plate(Catalog.NORTH+"reflection.svg"))
		material.set_shader_parameter("stains",North._plate("res://assets/north/water_spots.jpg"))
		material.set_shader_parameter("contact",North._plate(ROOT+tier+"_ao.png"))
		skin.material_override = material
		parent.add_child(skin)

static func weather(stair: Node3D, mode: int):
	for node in ["Portal","PortalFar"]:
		var material: ShaderMaterial = stair.get_node(node).material_override
		material.set_shader_parameter("night",float(mode==1))
		material.set_shader_parameter("frost",[.36,.53,.94][mode])
