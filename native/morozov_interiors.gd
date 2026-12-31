extends Node3D
## Procedural interior and interactive infrastructure for the Morozov vertical slice.
## The state manager is authoritative: all interactions persist across sessions.
signal interaction_message(message: String)

var world: Node
var devices: Dictionary = {}
var visuals: Dictionary = {}
var door_colliders: Dictionary = {}
var pending_doors := {}
var powered := true
var suites := {}
var floor_finishes := {}
var resident_floors := {}
var plates := {}
const POWER:="morozov/north/demo/power/main"
var cabinet_door: MeshInstance3D
var cover_slide:Tween
var cover_open:=false
var lid_shape:CollisionShape3D
var close_models: Array[Node3D] = []
var models_resident := true
var tools_resident := false
const Lots = preload("res://native/morozov_winter/clearance.gd")
const Joinery = preload("res://native/morozov_joinery.gd")
const Kit = preload("res://native/architecture_mesh.gd")

func build(state_manager: Node) -> void:
	world = state_manager
	world.state_changed.connect(_state_changed)
	_make_room(Lots.SITES[0], "Flat 01", Color(0.49, 0.56, 0.59))
	_make_room(Lots.SITES[1], "Flat 02", Color(0.58, 0.52, 0.45))
	_make_room(Lots.SITES[2], "Shop", Color(0.45, 0.52, 0.47))
	_make_room(Lots.SITES[3], "Workshop", Color(0.52, 0.49, 0.56))
	preload("res://native/morozov_courtyard.gd").wings(self)
	_register_device("morozov/north/demo/power/main", "power", Vector3(-5, 1.2, 12), true)
	_register_device("morozov/north/demo/flat01/door", "door", Vector3(-15, 1.3, -0.5), false)
	_register_device("morozov/north/demo/flat02/door", "door", Vector3(-15, 1.3, 8.5), false)
	_register_device("morozov/north/demo/shop/door", "door", Vector3(15, 1.3, -0.5), false)
	_register_device("morozov/north/demo/workshop/door", "door", Vector3(15, 1.3, 8.5), false)
	_register_device("morozov/north/demo/shop/light", "light", Vector3(15, 2.7, -4), true)
	_register_device("morozov/north/demo/flat01/light", "light", Vector3(-15, 2.7, -4), true)
	_register_device("morozov/north/demo/flat02/light", "light", Vector3(-15, 2.7, 5), true)
	_register_device("morozov/north/demo/workshop/light", "light", Vector3(15, 2.7, 5), true)
	_update_power()
	for model in find_children("*","Node3D",true,false):
		if model.has_meta("street_asset"): close_models.append(model)

func _box(parent: Node3D, position: Vector3, size: Vector3, color: Color, shell: Kit = null) -> Node3D:
	var root := StaticBody3D.new()
	root.position = position
	if shell:
		shell.box(position,size,color,Kit.PAINT)
	else:
		# Interactive doors and the breaker move independently of the shell.
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		visual.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		visual.material_override = material
		root.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	root.add_child(collider)
	parent.add_child(root)
	return root

func _make_room(origin: Vector3, label: String, tint: Color) -> void:
	var room := Node3D.new()
	room.name = label.replace(" ", "_")
	room.position = origin
	add_child(room)
	var shell := Kit.new()
	_box(room, Vector3(0, -0.1, 0), Vector3(8, 0.25, 7), Color(0.33, 0.35, 0.37), shell)
	if label.begins_with("Flat"):
		preload("res://native/interior_world/winter_window.gd").opening(room,shell,tint)
	else:
		_box(room, Vector3(0, 3, -3.5), Vector3(8, 6, 0.25), tint, shell)
	_box(room, Vector3(-4, 3, 0), Vector3(0.25, 6, 7), tint, shell)
	_box(room, Vector3(4, 3, 0), Vector3(0.25, 6, 7), tint, shell)
	if label=="Shop":
		preload("res://native/interior_world/homes/bakery.gd").front(room,shell,tint)
	else:
		_box(room, Vector3(-2.5, 3, 3.5), Vector3(3, 6, 0.25), tint, shell)
	_box(room, Vector3(2.5, 3, 3.5), Vector3(3, 6, 0.25), tint, shell)
	_box(room, Vector3(0, 3.15, 0), Vector3(8, .16, 7), tint, shell)
	_box(room, Vector3(0, 4.3, 3.5), Vector3(2, 3.4, .25), tint, shell)
	# The movable 1.4 m slab now seals the existing two-metre opening.
	# The outer jambs leave a clear passage for the .76 m player capsule.
	for side in [-1.,1.]:
		_box(room,Vector3(side*.85,1.3,3.5),Vector3(.3,2.6,.232),Color("514338"),shell)
	shell.box(Vector3(0,2.555,3.5),Vector3(1.42,.11,.232),Color("514338"),Kit.ASH)
	var walls := Kit.place(room,shell.bake(),"RoomShell",0.)
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://native/severnaya/room.gdshader")
	var library = preload("res://assets/pbr_library/catalog.gd")
	var floor_id := "oak" if label.begins_with("Flat") else "marble"
	floor_finishes[label.to_lower().replace(" ","")] = [finish,floor_id]
	finish.set_shader_parameter("span",library.SETS[floor_id][1])
	finish.set_shader_parameter("shop",floor_id=="marble")
	var base := preload("res://native/architecture_trim.tres")
	for index in 3:
		finish.set_shader_parameter("wall_"+library.CHANNELS[index],
			base.get_shader_parameter(["plaster","plaster_n","plaster_arm"][index]))
	walls.material_override = finish
	preload("res://native/morozov_rooms.gd").new().build(room, label)
	var display_id := ["Flat 01","Flat 02","Shop","Workshop"].find(label)
	if display_id>=2:
		preload("res://native/living/bay.gd").fit(room,Vector3(0,.962,-3.357),[0,1,4,5][display_id],Vector3(.853,.874,.321))
	var key := label.to_lower().replace(" ","")
	suites[key] = room.get_node("Fittings")

func _register_device(id: String, kind: String, position: Vector3, initial_on: bool) -> void:
	var node := Node3D.new()
	node.name = id.get_file()
	node.position = position
	add_child(node)
	devices[id] = {"kind": kind, "node": node, "default": initial_on}
	if kind == "light":
		var lamp := OmniLight3D.new()
		lamp.light_energy = 1.1
		lamp.omni_range = 7.4
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 19.
		lamp.distance_fade_length = 9.
		lamp.light_color = Color("ffcc99")
		if "/workshop/" in id: lamp.light_color = Color("dbe8f1")
		if "/shop/" in id: lamp.light_color = Color("ffa957") # approx. 2700 K at the pendant
		if "/flat02/" in id: lamp.light_color = Color("ffbc80")
		node.add_child(lamp)
		visuals[id] = lamp
		# A raycast on this physical wall switch resolves to the existing
		# registered light. No additional save keys or interaction bindings.
		var plate := _box(node,Vector3(-1.31,-1.43,3.31),Vector3(.263,.31,.126),Color("e2d6b9"))
		plate.name = "Switch"
		var rocker := MeshInstance3D.new()
		var button := BoxMesh.new()
		button.size = Vector3(.15,.195,.047)
		rocker.mesh = button
		rocker.position.z = -.078
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = Color("354948")
		rocker.material_override = enamel
		rocker.name = "Rocker"
		plate.add_child(rocker)
		plates[id] = plate
	else:
		var shape_size := Vector3(1.4, 2.5, 0.18) if kind == "door" else Vector3(0.8, 1.0, 0.4)
		var block := _box(node, Vector3.ZERO, shape_size, Color(0.40, 0.29, 0.22) if kind == "door" else Color(0.24, 0.32, 0.36))
		visuals[id] = block
		if kind == "door":
			door_colliders[id] = block
			var door_skin := block.get_child(0) as MeshInstance3D
			door_skin.mesh = Joinery.slab(id.get_base_dir().get_file())
			door_skin.material_override = null
		else:
			block.get_child(0).hide()
			cabinet_door = preload("res://native/morozov_switchgear.gd").install(node)
			lid_shape=CollisionShape3D.new()
			var plate:=BoxShape3D.new()
			plate.size=Vector3(.60,.89,.036)
			lid_shape.shape=plate
			block.add_child(lid_shape)
			# Solid plinth and posts. The old body stopped at waist level.
			var base:=CollisionShape3D.new()
			var foot:=BoxShape3D.new()
			foot.size=Vector3(.76,.69,.4)
			base.shape=foot
			base.position=Vector3(0,-.845,-.035)
			block.add_child(base)
	world.register_object(id, node, 1.0)
	if not world.states[id].has("active"):
		world.states[id]["active"] = initial_on
	_update_device(id)

func _state_changed(id: String, _state: Dictionary) -> void:
	if devices.has(id):
		_update_device(id)
		if devices[id]["kind"] == "power":
			_update_power()

# World state (including sector rewind) commits immediately. Delay only
# the physical slab until the player capsule clears its destination.
func _occupied(door: StaticBody3D, destination: Vector3) -> bool:
	var player := get_parent().get_node_or_null("Player") as CharacterBody3D
	if not player: return false # Initial restore precedes player creation.
	var local: Vector3 = door.get_parent_node_3d().to_local(player.global_position) - destination
	# Slab half extents (.70,1.25,.09), player radius .38 and half height .90.
	return absf(local.x)<1.1 and absf(local.y)<2.17 and absf(local.z)<.49

func _physics_process(_delta: float):
	if pending_doors.is_empty(): return
	for id in pending_doors.keys():
		_update_device(id)

func _update_device(id: String) -> void:
	if not devices.has(id):
		return
	var on: bool = world.states[id].get("active", devices[id]["default"])
	var kind: String = devices[id]["kind"]
	if kind == "door":
		var door: StaticBody3D = door_colliders[id]
		var destination := Vector3(1.52,0,-.25) if on else Vector3.ZERO
		if door.position != destination and _occupied(door,destination):
			pending_doors[id] = true
			return
		pending_doors.erase(id)
		if door.position!=destination and door.is_inside_tree():
			var slab := door.get_child(0) as MeshInstance3D
			var earlier: Tween = slab.get_meta("slide") if slab.has_meta("slide") else null
			if earlier and earlier.is_valid(): earlier.kill()
			slab.position += door.position-destination
			var slide := slab.create_tween()
			slide.tween_property(slab,"position",Vector3.ZERO,.275).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			slab.set_meta("slide",slide)
		door.position = destination
		door.visible = true
		if on: _floor_resident(id.get_base_dir().get_file(),true)
	elif kind == "light":
		var light: OmniLight3D = visuals[id]
		light.visible = on and powered
		var suite: MeshInstance3D = suites[id.get_base_dir().get_file()]
		suite.material_override.set_shader_parameter("service_power",1. if light.visible else 0.)
		var plate: StaticBody3D = plates[id]
		plate.get_node("Rocker").rotation_degrees.x = -15. if on else 15.
	else:
		# Legacy saves implicitly opened the lid on loss of power.
		var opened:bool=world.states[id].get("cover_open",not on)
		if opened!=cover_open or not lid_shape.has_meta("ready"):
			if cover_slide and cover_slide.is_valid(): cover_slide.kill()
			cover_open=opened
			var angle:float=-109. if opened else 0.
			if lid_shape.has_meta("ready") and world.states[id].has("cover_open"):
				cover_slide=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
				cover_slide.tween_method(_swing,cabinet_door.rotation_degrees.y,angle,.31).set_trans(Tween.TRANS_SINE)
			else: _swing(angle)
			lid_shape.set_meta("ready",true)

func _swing(degrees:float):
	cabinet_door.rotation_degrees.y=degrees
	lid_shape.rotation.y=deg_to_rad(degrees)
	lid_shape.position=cabinet_door.get_parent_node_3d().transform*cabinet_door.position+lid_shape.basis*Vector3(.30,0,.01)

func toggle_cover() -> bool:
	if cover_slide and cover_slide.is_running(): return false
	var player=get_parent().get_node_or_null("Player")
	if player:
		var pos:Vector3=devices[POWER].node.to_local(player.global_position)
		if pos.z>-.23 and pos.z<1.20 and pos.x>-.90 and pos.x<.69:
			interaction_message.emit("Отступите на шаг от щита")
			return false
	var after:Dictionary=world.states[POWER].duplicate(true)
	after.cover_open=not cover_open
	return world.set_object_state(POWER,after)

func _update_power() -> void:
	var id := "morozov/north/demo/power/main"
	if not world.states.has(id):
		return
	powered = world.states[id].get("active", true)
	for device_id in devices:
		if devices[device_id]["kind"] == "light":
			_update_device(device_id)

func interact(id: String) -> bool:
	if not devices.has(id):
		return false
	var before: Dictionary = world.states[id].duplicate(true)
	var after: Dictionary = before.duplicate(true)
	after["active"] = not bool(before.get("active", devices[id]["default"]))
	world.set_object_state(id, after)
	var words:Dictionary={"power":["Питание выключено","Питание включено"],"light":["Свет выключен","Свет включён"],"door":["Дверь закрыта","Дверь открыта"]}
	interaction_message.emit(words[devices[id].kind][int(after.active)])
	return true

func get_device_ids() -> Array[String]:
	var result: Array[String] = []
	for id in devices:
		result.append(id)
	return result


# All walls and ceilings are solid. The only sightline into these interiors
# is the sliding doorway. Keep shadows and collisions on the shell at all times.
# A closed door occludes this face. Bind before sliding it aside, or
# while approaching the room. Share the oak and marble pairs through
# the library weak cache. Do not keep four room floors across transit.
func _floor_resident(key: String, active: bool):
	if resident_floors.has(key)==active: return
	var pair: Array = floor_finishes[key]
	preload("res://assets/pbr_library/catalog.gd").bind(pair[0],"floor",pair[1],active)
	if active: resident_floors[key] = true
	else: resident_floors.erase(key)

func _process(_delta: float):
	var camera := get_viewport().get_camera_3d()
	if camera==null: return
	var eye := to_local(camera.global_position)
	# The cabinet disappears at 38 m. Stream its maps before the camera
	# reaches the court and keep hysteresis on the approach to the boundary.
	var inside := eye.length_squared() < (112.*112. if models_resident else 82.*82.)
	if inside!=models_resident:
		models_resident = inside
		for model in close_models:
			if model.get_meta("street_asset")=="power_box_01":
				preload("res://native/street_prop.gd").resident(model,inside)
	for key in suites:
		var detail: MeshInstance3D = suites[key]
		var offset := eye-detail.get_parent_node_3d().position
		var near_room := absf(offset.x)<4.2 and offset.z> -3.72 and offset.z<3.76 and offset.y<3.25
		# A camera above the lintel can still see the floor through an
		# open doorway. Only reject views behind the opaque outer walls.
		var through_door := offset.z>=3.25 and offset.length_squared()<1100.
		var id := "morozov/north/demo/"+str(key)
		var open: bool = door_colliders[id+"/door"].position.x>1.
		var show_room := near_room or (open and through_door)
		var reach := 13. if resident_floors.has(key) else 9.
		_floor_resident(key,show_room or offset.length_squared()<reach*reach)
		if key=="workshop":
			# Preload on the approach, before entering the doorway. The
			# original distance limits on the two meshes still apply.
			var need := show_room or offset.length_squared()<(16.*16. if tools_resident else 10.*10.)
			if need!=tools_resident:
				tools_resident = need
				for model in close_models:
					if detail.is_ancestor_of(model):
						preload("res://native/street_prop.gd").resident(model,need)
		if detail.visible!=show_room:
			detail.visible = show_room
			plates[id+"/light"].get_child(0).visible = show_room
			plates[id+"/light"].get_node("Rocker").visible = show_room
