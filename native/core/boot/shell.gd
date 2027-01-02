extends Control
## Connect on SceneTree.node_added, before the first draw. Never owns a save.
signal progress(dto:Dictionary)
signal first_frame
signal interactive_ready(world: Node)
signal intro_requested(world: Node)
signal skip_requested

const Entry = preload("entry.gd")
const Trail=preload("startup.gd")
const Linker=preload("linker.gd")
var linker:=Linker.new()
const MAX_PENDING := 2
const TIMEOUT_MS := 60000
enum Phase { PAINT, HEADER, STREAM, SPAWN, ACTIVATE, LIVE, ERROR, MENU, LINK_TITLE, LINK_FIELD, ENTER_FIELD }
const Delivery=preload("../packs/delivery.gd")
var delivery:Delivery
var launcher:=preload("../packs/launcher.gd").new()
var access:=preload("res://native/core/packs/access.gd").new()
var phase := Phase.PAINT
var generation := 0
var suspended := false
var painted := false
var header := {}
var deadline := 0
var cursor := 0
var pending := {}
var loaded := {}
var main_script: Script
var world: Node
var skip := false
var opt_in := false
var probe: Node
var front:Control
var menu_intent:={}
var direct_entry:=false
var departure:=-1
# A return is not a cold launch or a Continue into the saved Field.
var return_slot:=-1
var field_scene:PackedScene
var back:Button
var fresh_entry:=false
var title_mode:=false

func show_title():
	return_slot=-1
	phase=Phase.LINK_TITLE
	linker.begin(Linker.Order.TITLE)
	Trail.mark("title_link")

func _title_step():
	var result:=linker.step()
	if result==ERR_BUSY:return
	if result!=OK:
		_fail(result)
		return
	phase=Phase.MENU
	$Graphite.hide()
	$Compass.hide()
	$Compass.texture=null
	$Message.hide()
	front=load("res://native/core/boot/title_front.gd").new()
	front.name="TitleFront"
	front.shell=self
	add_child(front)
	linker.clear()
	Trail.mark("title_ready",OK,true)
	_mark("scenic_title_ready")

func release_title():
	if is_instance_valid(front):
		if is_instance_valid(front.surface):front.surface.dispose()
		remove_child(front)
		front.queue_free()
		front=null
	$Graphite.show()
	$Message.show()
	# Preview is not retained during the real world load.
	_mark("scenic_title_released")

func enter_menu_slot(id:int, fresh:bool):
	if phase!=Phase.MENU or launcher.blocked():return
	var stamp:=Entry.slot_header(id)
	if stamp.error!=OK or (fresh and stamp.state!="empty") or (not fresh and stamp.state!="ok"):
		front.error("Слот недоступен. Данные не изменены.")
		return
	if not access.request(stamp,"title").allowed:
		front.error("Нужны ресурсы региона. Слот сохранён.")
		return
	var session=load("res://native/interface/session.gd")
	if not session.select(id):
		front.error("Ошибка выбора слота")
		return
	menu_intent=stamp
	direct_entry=true
	fresh_entry=fresh
	release_title()
	restart()

func enter_legacy_title():
	if phase!=Phase.MENU or launcher.blocked():return
	direct_entry=false
	menu_intent={}
	release_title()
	restart()

@onready var status: Label = $Message/Status
@onready var retry: Button = $Message/Retry

func _ready():
	if departure>=0 and Trail.start_us:
		Trail.mark("atlas_released")
	else:
		Trail.begin()
	# Do not pin the splash atlas through SceneTree's retained startup PackedScene.
	$Compass.texture = ResourceLoader.load("res://platform/ios_launch/compass-768.png")
	probe = get_node_or_null("/root/BootProbe")
	retry.pressed.connect(_retry)
	back=retry.duplicate(0)
	back.name="CancelJourney"
	back.text="Вернуться в меню"
	$Message.add_child(back)
	back.pressed.connect(_cancel_journey)
	_mark("shell_ready")
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		_mark("shell_tick")
	else:
		await RenderingServer.frame_post_draw
		_mark("shell_draw")
		first_frame.emit()
	# Optional media verification overlaps scene load. It never grants a city
	# capability or delays access to a fully bundled save.
	delivery=Delivery.new()
	delivery.name="Wave5Media"
	add_child(delivery)
	delivery.changed.connect(_media_progress)
	launcher.setup(delivery)
	var folder:=delivery.store.base
	# The transfer shell has no media consumers. Do not rescan a potentially
	# large optional archive while releasing Atlas and constructing Field.
	if return_slot<0 and departure<0 and (FileAccess.file_exists(folder+"/current") or FileAccess.file_exists(folder+"/previous")):
		delivery.open_installed()
	painted = true
	# Existing non-interactive diagnostics continue to exercise the original
	# load contract. A normal launch, including mobile, stops at the new title.
	var harness=OS.get_cmdline_args().has("--script") or OS.get_cmdline_args().has("-s")
	var flags=OS.get_cmdline_user_args()
	title_mode=(not harness and not flags.has("--smoke") and not flags.has("--motion-demo")) or flags.has("--title-menu")
	if not suspended:
		if title_mode and departure<0 and return_slot<0: show_title()
		else: restart()

func _cancel_journey():
	if suspended or phase not in [Phase.LINK_FIELD,Phase.ENTER_FIELD]:return
	_release_departure()
	_reset()
	direct_entry=false
	fresh_entry=false
	menu_intent={}
	Trail.mark("cancelled",OK,true)
	show_title()

func _unhandled_input(event:InputEvent):
	if back and back.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_journey()

func _retry():
	if title_mode and phase==Phase.ERROR:
		direct_entry=false
		fresh_entry=false
		menu_intent={}
		retry.hide()
		show_title()
	else: restart()

func _media_progress(dto:Dictionary):
	progress.emit(dto)
	if launcher.required and phase==Phase.MENU and is_instance_valid(front):
		front.update_download()
	if phase==Phase.ERROR and dto.state=="paused" and not dto.network_available:
		status.text="Нет сети. Доступны установленные данные. Загрузка на паузе."

func _mark(event: String, detail := {}):
	if probe: probe.mark(event, detail)

func request_intro():
	opt_in = true

func request_skip():
	if skip: return
	skip = true
	skip_requested.emit()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		suspended = true
		if painted and phase not in [Phase.LIVE,Phase.ERROR,Phase.MENU]:
			Trail.mark("suspended",OK,true)
			_reset()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		suspended = false
		if painted and phase == Phase.PAINT:
			if title_mode and not direct_entry and departure<0 and return_slot<0: show_title()
			else: restart()

func _reset():
	generation += 1
	if back:back.hide()
	access.cancel()
	linker.clear()
	phase = Phase.PAINT
	main_script = null
	field_scene=null
	loaded.clear()
	cursor = 0
	if is_instance_valid(world) and not world.is_inside_tree(): world.free()
	world = null

func restart():
	if phase == Phase.LIVE or not painted or suspended: return
	_reset()
	retry.hide()
	status.text = "Проверка сохранения"
	deadline = Time.get_ticks_msec() + TIMEOUT_MS
	phase = Phase.HEADER
	Trail.mark("read_header")

func _fail(code: int):
	_release_departure()
	_reset()
	phase = Phase.ERROR
	Trail.mark("load_error",code,true)
	status.text = "Ошибка загрузки. Сохранение не изменено."
	if code == ERR_FILE_UNRECOGNIZED:
		status.text = "Сохранение из более новой версии. Обновите игру."
	elif code == ERR_FILE_CORRUPT:
		status.text = "Сохранение повреждено. Файл оставлен на месте."
	elif code in [ERR_UNAVAILABLE,ERR_FILE_NOT_FOUND]:
		status.text = "Нет данных региона. Повторите после установки. Слот сохранён."
	elif code == ERR_TIMEOUT:
		status.text = "Загрузка заняла слишком много времени."
	retry.show()
	retry.grab_focus()
	_mark("blocked",{"error":code})

func _process(_dt):
	if suspended or not painted or phase in [Phase.LIVE,Phase.MENU]: return
	if phase==Phase.LINK_TITLE:
		_title_step()
		return
	# A superseded request still owns one loader token. Drain before reusing its path.
	var run:=generation
	if not pending.is_empty(): _poll()
	if generation!=run or suspended: return
	if phase == Phase.ERROR: return
	if Time.get_ticks_msec() > deadline:
		_fail(ERR_TIMEOUT)
		return
	match phase:
		Phase.HEADER:
			header = Entry.active_header()
			if header.error != OK:
				_fail(header.error)
				return
			if return_slot>=0 and header.slot!=return_slot:
				_fail(ERR_BUSY)
				return
			if direct_entry and header!=menu_intent:
				_fail(ERR_FILE_CORRUPT)
				return
			if launcher.blocked():
				_fail(ERR_UNAVAILABLE)
				return
			var dto:=access.request(header,"boot")
			progress.emit(dto)
			if phase!=Phase.HEADER or suspended or generation!=run: return
			if not dto.allowed:
				_fail(ERR_UNAVAILABLE)
				return
			_mark("save_header",{"source":header.source,"slot":header.slot,"region":dto.region})
			if departure>=0 or (direct_entry and header.world and not fresh_entry):
				if departure>=0 and header.slot!=departure:
					_fail(ERR_BUSY)
					return
				phase=Phase.LINK_FIELD
				back.visible=title_mode
				Trail.mark("field_link")
				linker.begin(Linker.Order.FIELD)
				status.text="Подготовка поездки"
				return
			for item in Entry.REQUIRED:
				if not ResourceLoader.exists(item):
					_fail(ERR_FILE_NOT_FOUND)
					return
			Trail.mark("atlas_resources")
			phase = Phase.STREAM
			status.text = "Загрузка мира"
		Phase.LINK_FIELD:
			var result:=linker.step()
			if result==ERR_BUSY:
				status.text="Подготовка поездки   %d / %d"%[linker.completed,linker.roots.size()]
				deadline=Time.get_ticks_msec()+TIMEOUT_MS
				return
			if result!=OK:
				_fail(result)
				return
			Trail.mark("field_scene")
			field_scene=ResourceLoader.load(Entry.DISTRICTS) as PackedScene
			linker.clear()
			if not field_scene or not field_scene.can_instantiate():
				_fail(ERR_CANT_CREATE)
				return
			phase=Phase.ENTER_FIELD
			status.text="Подготовка района"
		Phase.ENTER_FIELD:
			if Entry.active_header()!=header:
				_fail(ERR_BUSY)
				return
			back.hide()
			Trail.mark("field_instantiate")
			_release_departure()
			phase=Phase.LIVE
			var err=load("res://native/interface/session.gd").expedition(get_tree())
			if err!=OK:_fail(err)
		Phase.STREAM:
			while pending.size() < MAX_PENDING and cursor < Entry.REQUIRED.size():
				var path: String = Entry.REQUIRED[cursor]
				if pending.has(path): break
				if path == Entry.WORLD:
					if not pending.is_empty(): break
					# In 4.7.2 parsing the full GDScript graph on a worker left
					# 59 zero-ref ObjectDB entries in a fresh headless process.
					if linker.roots.is_empty():
						linker.begin(Linker.Order.ATLAS)
						_mark("link_start")
						Trail.mark("atlas_link")
					var result:=linker.step()
					if result==ERR_BUSY:
						status.text="Подготовка мира   %d / %d"%[linker.completed,linker.roots.size()]
						# No-progress deadline, independent of frame rate.
						deadline=Time.get_ticks_msec()+TIMEOUT_MS
						return
					if result!=OK:
						_fail(result)
						return
					main_script=linker.pins.back()
					linker.clear()
					if not main_script or not main_script.can_instantiate():
						_fail(ERR_CANT_CREATE)
						return
					_mark("link_end")
				var err := ResourceLoader.load_threaded_request(path)
				if err != OK:
					_fail(err)
					return
				pending[path] = generation
				cursor += 1
				_mark("request",{"path":path})
			if loaded.size() == Entry.REQUIRED.size():
				phase = Phase.SPAWN
				status.text = "Подготовка сцены"
		Phase.SPAWN:
			phase = Phase.ACTIVATE
			status.text = "Проверка точки входа"
		Phase.ACTIVATE:
			if Entry.active_header() != header:
				restart()
				return
			# The native root creates unparented child objects in _init. There
			# must be no suspension point between instantiate and add_child.
			Trail.mark("atlas_instantiate")
			_mark("instantiate_start")
			world = (loaded[Entry.WORLD] as PackedScene).instantiate()
			if not world:
				_fail(ERR_CANT_CREATE)
				return
			_mark("instantiate_end")
			_activate()

func _poll():
	for path in pending.keys():
		var result := ResourceLoader.load_threaded_get_status(path)
		if result == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var token: int = pending[path]
		pending.erase(path)
		if result != ResourceLoader.THREAD_LOAD_LOADED:
			if token == generation: _fail(ERR_CANT_OPEN)
			continue
		var item := ResourceLoader.load_threaded_get(path)
		if token != generation: continue
		if not item:
			_fail(ERR_CANT_OPEN)
			return
		loaded[path] = item
		progress.emit({"state":"preparing","loaded":loaded.size(),"total":Entry.REQUIRED.size(),"ready":false})
		# A progress subscriber can synchronously suspend and restart us.
		# Its new request owns the status label and the remaining loader tokens.
		if token!=generation or suspended or phase!=Phase.STREAM: return
		status.text = "Ресурсы   %d / %d" % [loaded.size(),Entry.REQUIRED.size()]
		_mark("resource_ready",{"path":path})

func _activate():
	phase = Phase.LIVE
	Trail.mark("atlas_generate")
	_mark("activation_start")
	var tree := get_tree()
	world.set_meta("boot_stamp",header)
	world.set_meta("staged_departure",true)
	if direct_entry or return_slot>=0:
		# Preserve hub.boot's established direct-entry/first-save lifecycle.
		var session=load("res://native/interface/session.gd")
		session.returning=true
		session.fresh=fresh_entry
	world.set_meta("pack_access",access)
	var resume_media:=delivery.is_processing()
	delivery.changed.disconnect(_media_progress)
	delivery.reparent(world)
	tree.root.add_child(world)
	if resume_media: delivery.run()
	tree.current_scene = world
	main_script = null
	loaded.clear()
	hide()
	$Compass.texture = null
	set_process(false)
	Trail.mark("atlas_built")
	_mark("activation_end")
	if not is_instance_valid(world) or tree.current_scene != world:
		queue_free()
		return
	if not world.ready_to_play or world.city.solids.is_empty() or tree.root.get_camera_3d() != world.cam:
		push_error("Entry contract failed after main._ready")
		queue_free()
		return
	_mark("collisions",{"solids":world.city.solids.size()})
	if DisplayServer.get_name() == "headless":
		await tree.physics_frame
		Trail.mark("atlas_tick",OK,true)
	else:
		await RenderingServer.frame_post_draw
		Trail.mark("atlas_draw",OK,true)
	if is_instance_valid(world) and tree.current_scene==world and world.ui.menu=="hub":
		_mark("title_ready")
		while is_instance_valid(world) and tree.current_scene==world and world.ui.menu=="hub" and world.ui.hub.page!="loading":
			await tree.process_frame
	if is_instance_valid(world) and tree.current_scene == world and world.is_physics_processing() and world.ui.menu == "" and not tree.paused:
		_mark("interactive_ready")
		progress.emit({"state":"active","ready":true})
		interactive_ready.emit(world)
		if opt_in and not skip: intro_requested.emit(world)
	queue_free()

func _release_departure():
	if departure>=0:
		load("res://native/interface/session.gd").release_departure(self)
		departure=-1

func _exit_tree():
	_release_departure()
	if phase != Phase.LIVE: _reset()
	for path in pending:
		preload("drain.gd").finish(get_tree(),path)
	pending.clear()
