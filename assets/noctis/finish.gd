extends RefCounted
## Cache only while a Noctis mesh is alive. Never mutate another district's material.
const Surface = preload("res://native/morozov_surface_detail.gd")
const Registry = preload("res://assets/pbr_library/catalog.gd")
const ROOT := "res://assets/noctis/"
static var resident: WeakRef

static func material() -> ShaderMaterial:
	if resident:
		var active = resident.get_ref()
		if active: return active
	var shared := ShaderMaterial.new()
	shared.shader = preload("res://assets/noctis/night.gdshader")
	shared.set_shader_parameter("irradiance",preload("res://assets/noctis/irradiance.png"))
	var plates := {"wall":"castle_wall_slates","court":"cobblestone_floor_07",
		"paving":"monastery_stone_floor","trim":"guild"}
	for key in plates:
		for channel in ["diff","nor_gl","arm"]:
			var id: String = plates[key]+"_"+channel+(".jpg" if key=="trim" else "_1k.jpg")
			var path := ROOT+id
			# The cobble drainage pass samples wall_arm. Keep that original
			# photograph and the wall's 2.5 m coordinate frame unchanged.
			if key=="wall" and channel!="arm":
				path = "res://assets/pbr_refinement/ashlar_"+channel+"_1k.jpg"
			shared.set_shader_parameter(key+"_"+channel,Surface.vram_plate(path,channel=="nor_gl"))
	Registry.bind(shared,"oak","oak")
	resident = weakref(shared)
	return shared

# Original box colliders are maintained by _block and _stone independently.
# Replace only the renderer for the unlit structural batches and moving parts.
static func batch(city, parent: Node3D, items: Array, structure := false):
	if items.is_empty(): return
	city._batch(parent,items,city.basic,structure)
	var group := parent.get_child(-1) as MultiMeshInstance3D
	group.material_override = material()
	for i in items.size():
		var p: Vector3 = items[i][0]
		var size: Vector3 = items[i][1]
		var kind := 1 if items[i].size()>3 and items[i][3]==3 else 0
		if size.y<=2.01 and size.x>=3.5 and size.z>=3.5:
			kind = 13 if p.y<0. and size.x>16. and size.z>15. else 14
		elif size.y<1. and size.x>1. and size.z>1.:
			kind = 14
		elif size.y<3. and size.x>=2.8 and size.z>=1. and p.y>0.:
			kind = 7
		group.multimesh.set_instance_custom_data(i,Color(kind/16.,0.,1.,1.))

static func stock(family := "cargo") -> ShaderMaterial:
	var owner := material()
	if owner.has_meta(family): return owner.get_meta(family)
	var shared := ShaderMaterial.new()
	shared.shader = preload("res://assets/noctis/cargo.gdshader")
	shared.set_shader_parameter("irradiance",owner.get_shader_parameter("irradiance"))
	shared.set_shader_parameter("guilds",owner.get_shader_parameter("guilds"))
	for channel in ["diff","nor_gl","arm"]:
		shared.set_shader_parameter(channel,Surface.vram_plate(ROOT+family+"_"+channel+".jpg",channel=="nor_gl"))
	owner.set_meta(family,shared)
	return shared
