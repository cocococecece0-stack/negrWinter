extends Node3D
## Standalone Morozov destruction prototype.
## TAB selects a structural section, D damages, R rewinds, G restores sector.
var districts
var transit
var replay := false
var sandbox_run := false
var leaving := false
var save_slot := "slot_01"
var world: Node
var causal
var structure: Node3D
var interiors: Node3D
var device_ids: Array[String] = []
var device_index := 0
var target_index := 0
var status: Label
var debug_panel: PanelContainer
var player: CharacterBody3D
var facades: Node3D
var mission: Node
var weather_environment: WorldEnvironment
var weather_sun: DirectionalLight3D

func _ready() -> void:
	ready.connect(preload("res://native/core/boot/live.gd").mount.bind(self), CONNECT_ONE_SHOT)
	var startup=preload("core/boot/startup.gd") if has_meta("stream_arrival") else null
	if startup:startup.mark("field_save")
	world = preload("res://native/world_state.gd").new()
	if get_tree().has_meta("morozov_replay"):
		replay = true
		get_tree().remove_meta("morozov_replay")
	world.transient = replay or sandbox_run
	if not world.transient and save_slot=="slot_01" and not has_meta("explicit_journey_slot"):
		save_slot = preload("res://native/campaign/slots.gd").current()
	world.save_slot = save_slot
	preload("res://native/campaign/slots.gd").protect(world)
	world.name = "WorldState"
	add_child(world)
	if startup:startup.mark("field_streets")
	_make_environment()
	var streets := preload("res://native/morozov_streets.gd").new()
	streets.name = "WinterStreet"
	add_child(streets)
	var dressing := preload("res://native/morozov_street_dressing.gd").new()
	dressing.name = "StreetDressing"
	add_child(dressing)
	var stairwell := preload("res://native/morozov_stairwell.gd").new()
	stairwell.name = "Stairwell"
	add_child(stairwell)
	var entrance := preload("res://native/morozov_entrance.gd").new()
	entrance.name = "Entrance"
	add_child(entrance)
	structure = preload("res://native/morozov_structure.gd").new()
	structure.name = "StructuralBuilding"
	add_child(structure)
	structure.build(world)
	facades = preload("res://native/morozov_facades.gd").new()
	facades.name = "FacadeSystem"
	add_child(facades)
	facades.build(world)
	if startup:startup.mark("field_interiors")
	interiors = preload("res://native/morozov_interiors.gd").new()
	interiors.name = "Interiors"
	add_child(interiors)
	interiors.build(world)
	device_ids = interiors.get_device_ids()
	if startup:startup.mark("field_player")
	player = preload("res://native/morozov_player.gd").new()
	player.name = "Player"
	player.position = Vector3(0, 2, 19)
	add_child(player)
	player.configure(structure, interiors, world)
	if not structure.cascades.is_empty():
		player.last_breach = structure.cascades.keys().back()
	var touch_controls := preload("res://native/morozov_touch_controls.gd").new()
	touch_controls.name = "TouchControls"
	add_child(touch_controls)
	touch_controls.configure(player)
	var extraction := preload("res://native/morozov_extraction.gd").new()
	extraction.name = "ExtractionBeacon"
	add_child(extraction)
	var snowfall := preload("res://native/morozov_snowfall.gd").new()
	snowfall.name = "Snowfall"
	add_child(snowfall)
	snowfall.follow_target = player
	var weather := preload("res://native/morozov_weather.gd").new()
	weather.name = "Weather"
	add_child(weather)
	weather.configure(weather_environment.environment, weather_sun, snowfall)
	weather.weather_changed.connect(streets.lighting.set_weather)
	var saved_weather = world.progress.get("weather", 0)
	if saved_weather is float or saved_weather is int:
		weather.set_weather(int(saved_weather))
	weather.weather_changed.connect(_save_weather)
	mission = preload("res://native/morozov_mission.gd").new()
	mission.name = "Mission"
	add_child(mission)
	mission.configure(player, world, structure.sections)
	var objective_marker := preload("res://native/morozov_objective_marker.gd").new()
	objective_marker.name = "ObjectiveMarker"
	add_child(objective_marker)
	objective_marker.configure(mission)
	mission.objective_changed.connect(_on_objective_changed)
	mission.mission_completed.connect(_on_mission_completed)
	world.state_changed.connect(_on_world_state_changed)
	_make_ui()
	var hud := preload("res://native/morozov_hud.gd").new()
	hud.name = "MissionHUD"
	add_child(hud)
	districts = preload("res://native/morozov_districts.gd").new()
	districts.name = "Districts"
	add_child(districts)
	if startup:startup.mark("field_sectors")
	districts.configure(self)
	if startup:startup.mark("field_systems")
	transit = preload("res://native/morozov_transit.gd").new()
	transit.name = "Transit"
	add_child(transit)
	transit.configure(self)
	var climate := preload("res://native/environment/climate.gd").new()
	climate.name = "Climate"
	add_child(climate)
	var wind := preload("res://native/vegetation/wind.gd").new()
	wind.name = "VegetationWind"
	add_child(wind)
	var campaign := preload("res://native/campaign/director.gd").new()
	campaign.name = "Campaign"
	add_child(campaign)
	causal=preload("core/causal_v4/runtime.gd").new()
	causal.install(self,false)
	var render_observer=preload("res://native/rendering/v4/director.gd").new()
	render_observer.name="RenderV4"
	add_child(render_observer)
	causal.bind_visuals($WorldDetail.facings,render_observer)
	hud.configure(player, mission, structure, interiors)
	preload("res://native/animation_v2/director.gd").mount(self,true)
	if touch_controls.overlay: world.state_changed.connect(touch_controls.overlay.chart.watch)
	_refresh_status()

func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]: return
	if not is_node_ready() or leaving or sandbox_run or replay: return
	var pad = get_node_or_null("TouchControls")
	if not pad or not pad.enabled: return
	pad.reset_touches()
	# Preserve map, dialogue and end-of-mission ownership across suspend.
	if not pad.finished and not transit.opened and pad.overlay.sheet=="" and not pad.overlay.hub.visible:
		pad.overlay.open("SYSTEM")
	if what==NOTIFICATION_APPLICATION_PAUSED: world.save_world()

func _make_environment() -> void:
	var ground := StaticBody3D.new()
	var ground_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(42, 0.5, 42)
	ground_mesh.mesh = box
	ground_mesh.visible = false
	ground.add_child(ground_mesh)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	collider.shape = shape
	ground.add_child(collider)
	ground.position.y = -0.34
	add_child(ground)
	var camera := Camera3D.new()
	camera.position = Vector3(19, 16, 25)
	camera.look_at_from_position(camera.position, Vector3(0, 7, 0))
	camera.current = false
	add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, -32, 0)
	add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.33, 0.42, 0.51)
	add_child(environment)
	weather_environment = environment
	weather_sun = light
	preload("res://native/morozov_visual_profile.gd").apply(self, environment, light)

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(18, 18)
	debug_panel.visible = false
	layer.add_child(debug_panel)
	status = Label.new()
	status.custom_minimum_size = Vector2(620, 0)
	debug_panel.add_child(status)

func _save_weather(mode: int) -> void:
	if districts != null and (districts.aurelia or districts.xinhai or districts.night_city):
		return
	world.progress["weather"] = mode
	world.save_world()

func _physics_process(_delta: float) -> void:
	if districts and districts.active and districts.country.G.margin(districts.country.G.xz(districts.country.current()),districts.country.frame)>0.: return
	if player.position.y < -4:
		if districts != null and districts.active:
			districts.travel(districts.district)
		else:
			player.position = mission.checkpoint()
		player.velocity = Vector3.ZERO

func _on_mission_completed() -> void:
	_refresh_status()

func _on_objective_changed(_stage: int, _objective: String) -> void:
	if status != null:
		_refresh_status()

func _on_world_state_changed(_id: String, _state: Dictionary) -> void:
	if status != null:
		_refresh_status()

func _refresh_status() -> void:
	var id: String = structure.sections[target_index]
	var state: Dictionary = world.states[id]
	status.text = "MOROZOV — FIRST PERSON QUARTER\nMISSION: %s\nWASD move | Shift sprint | Space jump | Mouse look | Esc mouse\nAim: E interact | F damage | R rewind | G rewind sector\nX camera | TAB select debug section | C checkpoint | V restore | F5 save\nSelected: %s | Health: %.0f | Destroyed: %s\nDebris: %d | Events: %d" % [mission.objective, id, float(state["health"]), str(state["destroyed"]), structure.bodies.size(), world.events.size()]

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F8:
			call_deferred("return_to_city")
		KEY_ENTER:
			call_deferred("start_replay")
		KEY_F7:
			debug_panel.visible = not debug_panel.visible
		KEY_TAB:
			target_index = (target_index + 1) % structure.sections.size()
		KEY_G:
			structure.rewind_all()
		KEY_Q:
			if not device_ids.is_empty():
				device_index = (device_index + 1) % device_ids.size()
		KEY_C:
			world.create_checkpoint()
		KEY_V:
			world.restore_checkpoint()
		KEY_F5:
			world.save_world()
	_refresh_status()


func start_replay() -> void:
	if leaving or not mission.completed or not world.save_world():
		return
	leaving = true
	var tree := get_tree()
	tree.set_meta("morozov_replay", true)
	var result := tree.change_scene_to_file("res://native/morozov_destructible_demo.tscn")
	if result != OK:
		tree.remove_meta("morozov_replay")
		leaving = false
		push_error(error_string(result))

func return_to_city() -> void:
	if leaving:
		return
	if not world.save_world():
		push_error("Не удалось сохранить квартал")
		return
	leaving = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var result := preload("res://native/core/boot/live.gd").return_to_atlas(self)
	if result != OK:
		leaving = false
		push_error(error_string(result))
