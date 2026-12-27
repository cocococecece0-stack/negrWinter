extends SceneTree
## Headless integration test: scene instantiation, registered rooms and structural collapse.
const Demo = preload("res://native/morozov_destructible_demo.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Ensure the test cannot pass or fail due to a previous run's saved world.
	var save_path := "user://worlds/scene_test/morozov_north_004.json"
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(save_path + ".bak")
	var demo = Demo.instantiate()
	demo.save_slot = "scene_test"
	root.add_child(demo)
	await physics_frame
	await physics_frame
	var interiors = demo.interiors
	for key in ["flat01","flat02","shop","workshop"]:
		var prefix := "morozov/north/demo/"+str(key)
		var fittings: MeshInstance3D = interiors.suites[key]
		var at: Vector3 = fittings.get_parent_node_3d().position
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3(0,1.6,1.),at+Vector3(-1.31,1.27,3.5))
		var hit := fittings.get_world_3d().direct_space_state.intersect_ray(ray)
		assert(hit.collider==interiors.plates[prefix+"/light"])
		assert(fittings.mesh.get_surface_count()==1)
		assert(fittings.mesh.surface_get_array_index_len(0)<19500)
		assert(fittings.material_override.get_shader_parameter("ash").get_width()==1024)
		assert(interiors.interact(prefix+"/light"))
		assert(fittings.material_override.get_shader_parameter("service_power")==0.)
		assert(demo.world.rewind_object(prefix+"/light"))
		assert(fittings.material_override.get_shader_parameter("service_power")==1.)
		assert(interiors.interact(prefix+"/door"))
		assert(interiors.door_colliders[prefix+"/door"].position.x>1.)
		assert(demo.world.rewind_object(prefix+"/door"))
		assert(interiors.door_colliders[prefix+"/door"].position.x==0.)
	assert(demo.structure.sections.size() == 15)
	assert(demo.interiors.devices.size() == 9)
	var workshop = interiors.suites.workshop
	var props = workshop.find_children("*","MeshInstance3D",true,false)
	assert(props.size()==2)
	var before_workshop: Vector3 = demo.player.position
	demo.player.position = Vector3(0,1,19)
	interiors._process(.016)
	for prop in props: assert(prop.material_override==null)
	demo.player.position = Vector3(15,1,7)
	interiors._process(.016)
	assert(interiors.tools_resident)
	for prop in props:
		assert(prop.mesh.get_surface_count()==1 and prop.mesh.surface_get_array_index_len(0)<=10500)
		assert(prop.material_override is ORMMaterial3D)
		assert(prop.material_override.orm_texture.get_width()==1024)
		assert(prop.material_override.normal_texture and prop.material_override.normal_enabled)
		assert(prop.visibility_range_end<=16. and prop.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	demo.player.position = before_workshop
	var hinge = interiors.cabinet_door
	assert(is_zero_approx(hinge.rotation.y))
	assert(interiors.interact(demo.mission.POWER_ID))
	assert(hinge.rotation_degrees.y< -100.)
	var start: Vector3 = demo.player.position
	demo.player.position = Vector3(155.,1.,0.)
	interiors._process(.016)
	assert(not interiors.tools_resident)
	for prop in props: assert(prop.material_override==null)
	assert(hinge.material_override==null and not interiors.models_resident)
	demo.player.position = start
	interiors._process(.016)
	assert(hinge.material_override is ORMMaterial3D and hinge.rotation_degrees.y< -100.)
	assert(demo.world.rewind_object(demo.mission.POWER_ID))
	assert(is_zero_approx(hinge.rotation.y))
	assert(demo.player is CharacterBody3D)
	var weather = demo.get_node("Weather")
	weather.set_weather(1)
	assert(weather.sun.light_energy < 0.3)
	weather.set_weather(2)
	assert(weather.environment.fog_density > 0.05)
	weather.set_weather(0)
	assert(demo.get_node("StreetDressing").batch_count >= 7)
	assert(demo.get_node("TouchControls").player == demo.player)
	demo.player.touch_move = Vector2(0, -1)
	assert(demo.player.touch_move.y == -1.0)
	demo.player.touch_move = Vector2.ZERO
	assert(demo.player.floor_snap_length > 0.0)
	assert(demo.get_node("MissionHUD") != null)
	assert(demo.get_node("ExtractionBeacon") != null)
	assert(demo.get_node("ExtractionBeacon").position.distance_to(Vector3(0, 0.12, 19)) < 0.01)
	assert(demo.get_node("ObjectiveMarker") != null)
	assert(demo.get_node("ObjectiveMarker").mission == demo.mission)
	assert(demo.get_node("MissionHUD").crosshair.text == "+")
	assert(demo.get_node("Stairwell").step_count == 72)
	assert(demo.get_node("Stairwell").ramp_count == 8)
	assert(demo.structure.effects.size() == 15)
	for effect in demo.structure.effects.values():
		assert(not effect.dust.visible)
		assert(effect.dust.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(demo.facades.modules.size() == 15)
	var shell = demo.structure.kit.detail
	var intact: int = shell.visible_count
	assert(shell.batches.size()==1 and intact==14*12+10)
	var detail = demo.facades.detail
	var full: int = detail.visible_count
	assert(detail.batches.size()==6 and full>200)
	assert(demo.get_node("Stairwell").detail.batches.size()==2)
	var shadow = demo.get_node("Stairwell/StairEnclosure/Silhouette")
	assert(shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert(shadow.mesh.surface_get_array_index_len(0)<=360)
	for path in ["Stairwell/StairEnclosure","Interiors/WinterFronts"]:
		var shell_detail := demo.get_node(path) as MeshInstance3D
		assert(shell_detail.mesh.get_surface_count()==1)
		assert(shell_detail.visibility_range_end>0 and shell_detail.visibility_range_end<120)
		assert(shell_detail.mesh.surface_get_array_index_len(0)>1000)
	assert(demo.mission.stage == 0)
	demo.player.global_position = Vector3(0, 1, -7)
	demo.mission._process(0.016)
	assert(demo.mission.stage == 1)
	# Leaving the entry zone alone must not skip the power objective.
	demo.player.global_position = Vector3(0, 1, 19)
	demo.mission._process(0.016)
	assert(demo.mission.stage == 1)
	var power_id := "morozov/north/demo/power/main"
	if demo.world.states[power_id].get("active", true):
		assert(demo.interiors.interact(power_id))
	demo.mission._process(0.016)
	assert(demo.mission.stage == 2)
	demo.mission._process(0.016)
	assert(demo.mission.stage == 2)
	# Real openings: a structural bay now has multiple colliders rather
	# than one filled 3.6 x 2.7 x 2.2 m box.
	var entrance_section: StaticBody3D = demo.structure.nodes[demo.structure.sections[1]]
	var collision_count := 0
	for child in entrance_section.get_children():
		if child is CollisionShape3D:
			collision_count += 1
	assert(collision_count >= 8)
	assert(demo.get_node("Entrance") != null)
	var section: String = demo.structure.sections[0]
	demo.structure.damage_section(section, 100.0)
	assert(demo.world.states[section]["destroyed"])
	demo.mission._process(0.016)
	assert(demo.mission.stage == 3)
	demo.player.global_position = Vector3(0, 1, 19)
	demo.mission._process(0.016)
	assert(demo.mission.completed)
	assert(demo.mission.objective.contains("ЗАДАНИЕ ВЫПОЛНЕНО"))
	assert(not demo.facades.modules[section].visible)
	assert(not demo.structure.nodes[section].visible)
	assert(demo.structure.effects[section].is_visible_in_tree())
	assert(shell.visible_count==intact-5*12)
	var expected := 0
	for group in detail.groups.values():
		for piece in group:
			if piece[0].visible: expected += 1
	assert(expected<full and expected==detail.visible_count)
	assert(demo.structure.effects[section].fragments.size() == 12)
	assert(demo.structure.effects[section].dust.visible)
	var above: String = demo.structure.sections[3]
	assert(demo.world.states[above]["destroyed"])
	demo.structure.rewind_all()
	assert(not demo.world.states[section]["destroyed"])
	assert(demo.facades.modules[section].visible)
	assert(shell.visible_count==intact and demo.structure.nodes[section].visible)
	assert(detail.visible_count==full)
	assert(demo.structure.effects[section].fragments.is_empty())
	assert(not demo.structure.effects[section].dust.visible)
	assert(not demo.world.states[above]["destroyed"])
	var device_id: String = demo.device_ids[0]
	var initial: bool = demo.world.states[device_id].get("active", demo.interiors.devices[device_id]["default"])
	assert(demo.interiors.interact(device_id))
	assert(demo.world.states[device_id]["active"] != initial)
	assert(demo.world.rewind_object(device_id))
	assert(demo.world.states[device_id].get("active", demo.interiors.devices[device_id]["default"]) == initial)
	DirAccess.remove_absolute(demo.world._save_path())
	DirAccess.remove_absolute(demo.world._save_path() + ".bak")
	print("PASS: Morozov scene, structural cascade, sector rewind, powered interactables")
	quit(0)

