extends RefCounted
## Local space on the existing animated coach. No second clock or ride controller.
const Fit = preload("res://native/interior_world/profiles.gd")
const Surfaces = preload("res://native/morozov_surface_detail.gd")
const Walker = preload("res://native/aurelia_walker.gd")
const Kit = preload("res://native/architecture_mesh.gd")

static func install(unit: Node3D, model: String, label: String, limit: float) -> MeshInstance3D:
	var lining := Kit.place(unit,Fit.geometry(model,false),label,limit)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://native/interior_world/surfaces.gdshader")
	for map in ["diff","nor_gl","arm"]:
		shader.set_shader_parameter(map,Surfaces.vram_plate("res://assets/interior_world/"+map+".jpg",map=="nor_gl"))
	shader.set_shader_parameter("light_level",.69)
	lining.material_override = shader
	return lining

static func _body(parent: Node3D,label: String) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = label
	body.sync_to_physics = false
	parent.add_child(body)
	return body

static func _box(body: Node3D, center: Vector3, extent: Vector3):
	var part := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	part.shape = box
	part.position = center
	body.add_child(part)

static func seal(door: Node3D):
	_box(_body(door,"Leaf"),Vector3(0,-.213,0),Vector3(.05,2.31,.9))

static func cabin(unit: Node3D):
	var body := _body(unit,"PassengerShell")
	_box(body,Vector3(0,-1.39,0),Vector3(3.82,.06,9.9))
	_box(body,Vector3(0,1.436,0),Vector3(3.6,.12,9.9))
	_box(body,Vector3(1.877,0,0),Vector3(.11,2.8,9.9))
	for s: float in [-1.,1.]:
		_box(body,Vector3(0,0,s*4.961),Vector3(3.75,2.8,.1))
		_box(body,Vector3(-1.877,0,s*2.932),Vector3(.11,2.8,4.036))
		# Fixed seats away from the gate. Local +X bank faces towards -X.
		var rider := Walker.new()
		rider.name = "Commuter"+("A" if s<0. else "B")
		rider.seated = true
		rider.setup(Color("5b8088") if s>0. else Color("974e43"),3 if s>0. else 8,"Office")
		rider.position = Vector3(s*1.337,-.887-.454*rider.scale.y,s*2.94)
		rider.rotation.y = s*PI*.5
		unit.add_child(rider)
