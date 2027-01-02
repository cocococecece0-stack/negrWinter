extends RefCounted
## Runs only when the scene has finished constructing its own camera / UI.
## No autoload, second menu or cross-scene Node reference.
const Entry = preload("entry.gd")
const Session = preload("res://native/interface/session.gd")

static func return_to_atlas(game:Node)->Error:
	var tree:=game.get_tree()
	if not game.has_meta("stream_arrival"):
		return tree.change_scene_to_file("res://native/main.tscn")
	# Release the whole district before linking Atlas. Only the shell that
	# actually mounts the new scene may set Session.returning (Hub.boot).
	var shell=load("res://native/core/boot/BootShell.tscn").instantiate()
	shell.return_slot=Session.active
	var paused:=tree.paused
	tree.paused=false
	var result:=tree.change_scene_to_node(shell)
	if result!=OK:
		tree.paused=paused
		shell.free()
	return result

static func mount(game:Node):
	if not game.is_inside_tree() or game.is_queued_for_deletion(): return
	if game.has_node("CutsceneDirector"): return
	var field := game.has_node("Campaign")
	if not field and (game.smoke or not game.ready_to_play): return
	if field and (game.sandbox_run or game.replay): return
	if field and game.has_meta("stream_arrival"):
		var trail=preload("startup.gd")
		trail.mark("field_attached")
		_field_frame(game,trail.sequence)
	var guard:=preload("res://native/core/perf/runtime.gd").new()
	guard.name="MediaBudget"
	guard.mobile=OS.get_name()=="iOS" or OS.get_cmdline_user_args().has("--touch")
	game.add_child(guard)
	var script := load("res://native/cinematics_v2/cutscene_director.gd")
	if not script or not script.can_instantiate(): return
	var film = script.new()
	film.fallback = false
	game.add_child(film)
	film.ports.attach_scene(film,game)
	preload("res://native/interface/options.gd").apply_mix(game)
	guard.pressure_changed.connect(film.audio.memory_pressure)
	var at:Vector3 = game.player.global_position if field else game.hero.global_position
	film.world_ready(film.selected,at,film.generation)
	var probe := game.get_node_or_null("/root/BootProbe")
	if probe: probe.mark("audio_bound",{"voices":film.audio.pool.size(),"slot":film.selected})
	if not field and game.has_meta("boot_stamp"):
		game.ui.hub.screen_changed.connect(_page.bind(game))

static func _field_frame(game:Node,sequence:int):
	var trail=preload("startup.gd")
	var tree:=game.get_tree()
	var headless:=DisplayServer.get_name()=="headless"
	if headless:await tree.physics_frame
	else:await RenderingServer.frame_post_draw
	if sequence==trail.sequence and is_instance_valid(game) and tree.current_scene==game:
		trail.mark("field_tick" if headless else "field_draw")
		await tree.physics_frame
		if sequence!=trail.sequence or not is_instance_valid(game) or tree.current_scene!=game:return
		trail.mark("field_physics")
		while not game.districts.outer_arrival.is_empty():
			await tree.process_frame
			if sequence!=trail.sequence or not is_instance_valid(game) or tree.current_scene!=game:return
		trail.mark("field_stream_ready",OK,true)

static func _page(page:String, game:Node):
	if page!="title" and game.has_meta("boot_stamp"): game.remove_meta("boot_stamp")

# Only the first unchanged title is eligible. Settings, expedition, new game,
# another slot and any change on disk retain the stock selection / reload path.
static func accept(hub,id:int,fresh:bool) -> bool:
	var game=hub.game
	var header:=Entry.slot_header(id)
	if header.error!=OK or (fresh and header.state!="empty"):
		hub.foot.text="Проверьте слот. Данные не изменены."
		return true
	if game.has_meta("pack_access"):
		var access=game.get_meta("pack_access")
		if not access.request(header,"slot").allowed:
			hub.foot.text="Нужны файлы региона. Выберите доступный маршрут."
			return true
	if hub.field or fresh or hub.page!="title" or id!=Session.active: return false
	if not game.has_meta("boot_stamp") or game.get_tree().current_scene!=game: return false
	var stamp=game.get_meta("boot_stamp")
	game.remove_meta("boot_stamp")
	if stamp.get("state","")!="ok" or stamp.get("world",true) or stamp!=Entry.active_header(): return false
	if not game.ready_to_play or game.city.solids.is_empty() or game.get_viewport().get_camera_3d()!=game.cam: return false
	hub.close()
	return true
