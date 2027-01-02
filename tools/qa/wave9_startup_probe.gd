extends SceneTree
## QA only, Godot 4.7.2. Run from an already-imported Linux checkout:
## profile=$(mktemp -d -t wave9-startup-XXXXXX)
## timeout 210s /usr/bin/time -v env XDG_DATA_HOME="$profile" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" godot --headless --path . --audio-driver Dummy --script res://tools/qa/wave9_startup_probe.gd -- --title-menu --touch --wave9-startup-probe
## Repeat with a fresh profile on the candidate and with the same renderer/args.
## Read the phase timestamps, monitored static memory and Linux time -v maximum
## resident set size separately; none proves iPhone RSS, GPU usage or Jetsam.

const FIELD := "res://native/morozov_destructible_demo.tscn"
const MARKERS := ["WorldState", "WinterStreet", "StreetDressing", "StructuralBuilding",
		"FacadeSystem", "Interiors", "Player", "Mission", "Districts", "Transit", "Campaign", "RenderV4"]
var start_usec: int
var expedition_usec := -1

func _initialize() -> void:
	_run.call_deferred()

func _mark(phase: String, extra := {}) -> void:
	var now := Time.get_ticks_usec()
	var row := {
		"phase": phase,
		"elapsed_ms": float(now - start_usec) / 1000.0,
		"entry_ms": null if expedition_usec < 0 else float(now - expedition_usec) / 1000.0,
		"static_bytes": OS.get_static_memory_usage(),
		"static_peak_bytes": OS.get_static_memory_peak_usage(),
		"nodes": get_node_count(),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
	}
	row.merge(extra, true)
	print("WAVE9_STARTUP ", JSON.stringify(row))

func _wait(check: Callable, milliseconds: int) -> bool:
	var deadline := Time.get_ticks_msec() + milliseconds
	while Time.get_ticks_msec() < deadline:
		if check.call():
			return true
		await process_frame
	return false

func _fail(phase: String) -> void:
	_mark(phase)
	quit(1)

func _observe(n: Node) -> void:
	if expedition_usec < 0:
		return
	if n.scene_file_path == FIELD:
		_mark("morozov_root_added")
		return
	var parent := n.get_parent()
	if is_instance_valid(parent) and parent.scene_file_path == FIELD and str(n.name) in MARKERS:
		_mark("node_added_" + str(n.name))

func _run() -> void:
	start_usec = Time.get_ticks_usec()
	var profile := OS.get_environment("XDG_DATA_HOME")
	if OS.get_name() != "Linux" or not OS.get_cmdline_user_args().has("--wave9-startup-probe") \
			or not profile.get_file().begins_with("wave9-startup-") \
			or not ProjectSettings.globalize_path("user://").begins_with(profile + "/"):
		_fail("refused_non_disposable_profile")
		return
	node_added.connect(_observe)
	_mark("start", {"method": RenderingServer.get_current_rendering_method(), "display": DisplayServer.get_name()})
	if change_scene_to_file("res://native/core/boot/BootShell.tscn") != OK:
		_fail("boot_scene_error")
		return
	if not await _wait(func(): return current_scene and current_scene.name == "BootShell" and is_instance_valid(current_scene.front), 30000):
		_fail("title_timeout")
		return
	var front = current_scene.front
	if front.active_record.state != "empty":
		_fail("refused_nonempty_slot")
		return
	_mark("title_ready")
	front.choose("new")
	front.choose("confirm")
	if not await _wait(func(): return current_scene and current_scene.has_method("enter_morozov") and current_scene.get("ready_to_play") == true, 90000):
		_fail("base_world_timeout")
		return
	for frame in 3:
		await process_frame
	var game = current_scene
	var pad = game.ui.touch
	if not is_instance_valid(pad):
		_fail("touch_missing")
		return
	pad.press(KEY_M)
	if game.ui.menu != "map":
		_fail("atlas_open_failed")
		return
	expedition_usec = Time.get_ticks_usec()
	_mark("atlas_enter_requested")
	pad.press(KEY_8)
	if not await _wait(func(): return current_scene and current_scene.scene_file_path == FIELD and current_scene.is_node_ready(), 75000):
		_fail("morozov_timeout")
		return
	var field := current_scene
	var districts := field.get_node_or_null("Districts")
	if not (field.has_node("Mission") and field.has_node("Player") and is_instance_valid(districts)):
		_fail("morozov_incomplete")
		return
	_mark("morozov_scene_ready", {"initial_tiles": districts.get("tiles").size()})
	var largest_frame_usec := 0
	var previous := Time.get_ticks_usec()
	for frame in 12:
		await process_frame
		var now := Time.get_ticks_usec()
		largest_frame_usec = maxi(largest_frame_usec, now - previous)
		previous = now
	_mark("morozov_12_ticks", {"max_tick_gap_ms": float(largest_frame_usec) / 1000.0})
	field.queue_free()
	for frame in 3:
		await process_frame
	_mark("field_unloaded")
	quit(0)
