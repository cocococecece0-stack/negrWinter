extends CanvasLayer
var scene
var panel := PanelContainer.new()
var entries: Array[Label] = []
var opened := false
var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var resume: Label
var title: Label
var local_row := HBoxContainer.new()
var local_stops: Array[Label] = []

func configure(game):
	scene = game
	layer = 12
	add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("201f20f2")
	style.set_corner_radius_all(16)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	panel.add_child(column)
	title = Label.new()
	title.text = "Морозов   /   Записи Лики"
	title.add_theme_font_size_override("font_size",25)
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	column.add_child(grid)
	entries.resize(11)
	for i in [1,0,2,3,4,5,6,7]:
		entries[i] = _choice(grid,Vector2(204,99))
	entries[8] = _choice(column,Vector2(820,66))
	var routes := HBoxContainer.new()
	column.add_child(routes)
	for i in [9,10]:
		entries[i] = _choice(routes,Vector2(400,48))
		entries[i].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(local_row)
	local_row.add_theme_constant_override("separation",8)
	for i in 6:
		var item := _choice(local_row,Vector2(134,64))
		item.add_theme_font_size_override("font_size",15)
		local_stops.append(item)
	local_row.hide()
	resume = _choice(column,Vector2(820,64))
	resume.text = "Вернуться"
	panel.hide()

func _choice(parent: Control, minimum: Vector2) -> Label:
	var label := Label.new()
	label.custom_minimum_size = minimum
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color("393737ef")
	style.set_border_width_all(1)
	style.border_color = Color("f1e5cc38")
	style.set_corner_radius_all(8)
	label.add_theme_stylebox_override("normal",style)
	parent.add_child(label)
	return label

func toggle():
	if scene.districts.country.driving() or scene.districts.country.rail.riding: return
	if scene.districts.canal.riding or scene.districts.bus.riding: return
	var night = scene.districts.night_city
	if night and night.tower and night.tower.riding: return
	if scene.districts.aurelia and scene.districts.chapter.direction != 0: return
	opened = not opened
	panel.visible = opened
	var touch = scene.get_node("TouchControls")
	touch.reset_touches()
	if not touch.enabled:
		if opened:
			previous_mouse_mode = Input.mouse_mode
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = previous_mouse_mode
	var frozen: bool = opened or (scene.mission.completed and not scene.districts.active)
	scene.player.set_physics_process(not frozen)
	scene.player.set_process_unhandled_input(not frozen)
	touch.finished = frozen
	if touch.overlay: touch.overlay.queue_redraw()
	if not opened: return
	var city = scene.districts
	local_row.visible = city.aurelia or city.xinhai or night!=null
	for i in local_stops.size():
		local_stops[i].visible = true
		if city.xinhai and i==4:
			local_stops[i].text = "Погода · F6\n"+city.line.sky.NAMES[(city.line.sky.mode+1)%4]
		if night:
			local_stops[i].visible = i<=mini(night.progress,2)
			if i<=2: local_stops[i].text = "F%d\n%s" % [i+1,night.TITLES[i]]
		if city.xinhai and i==5: local_stops[i].text = "Экспресс\nКанал"
		if city.xinhai and i<4:
			local_stops[i].text = city.canal.Port.NAMES[i]+"\n"+("Работает" if city.canal.enabled(i) else "Ожидание")
	title.text = "Аурелия   /   Районы и маршруты в Морозов" if city.aurelia else "Морозов   /   Записи Лики"
	if city.aurelia:
		for i in 4:
			local_stops[i].text = city.chapter.NAMES[i]+"\n"+city.chapter.Venue.NAMES[i]
		local_stops[4].text = "День" if city.chapter.night else ("Закат" if city.chapter.daytime else "Ночь")
		local_stops[5].text = "Без дождя" if city.chapter.raining else "Дождь"
	if city.bus.nearby(): title.text="Автобус · "+city.NAMES[city.district]+" · Выберите остановку"
	for i in 8:
		var collected: bool = (city.signals & (1<<i)) != 0
		entries[i].text = "%d   %s\n%s" % [i+1,city.NAMES[i],"Получено" if collected else "Найти запись"]
		if city.bus.nearby():
			var action: String="Вызвать" if i!=city.district else "Здесь"
			if city.bus.waiting and i==city.bus.destination: action="Отменить рейс"
			entries[i].text="%d   %s\n%s" % [i+1,city.NAMES[i],action]
		entries[i].modulate = Color("d8b46c") if collected else Color.WHITE
	entries[8].text = "9   Аурелия · Архив над городом" if city.signals == 255 else "Аурелия · Собрано %d из 8 записей" % String.num_uint64(city.signals,2).count("1")
	if city.xinhai: title.text = "Синьхай   /   Междугородние маршруты"
	if city.night_city: title.text = "Ноктис   /   Междугородние маршруты"
	entries[10].visible = city.noctis_open()
	entries[10].text = "N   Ноктис · Разлом"
	entries[9].get_parent().visible = city.canal_open()
	entries[9].visible = city.canal_open()
	entries[9].text = "0   Синьхай · Канал"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_MINSIZE)

func choose(i: int):
	if scene.districts.bus.request(i):
		toggle()
		return
	if not scene.districts.travel(i): return
	scene.get_node("MissionHUD").explore()
	toggle()

func handle(pos: Vector2):
	if local_row.visible:
		for i in local_stops.size():
			if local_stops[i].visible and local_stops[i].get_global_rect().has_point(pos):
				if scene.districts.night_city:
					scene.districts.night_city.visit(i)
					toggle()
					return
				if scene.districts.xinhai:
					_local(i)
					toggle()
					return
				var chapter = scene.districts.chapter
				if i == 4: chapter.cycle_time()
				elif i == 5: chapter.set_rain(not chapter.raining)
				else: chapter.visit(i)
				toggle()
				return
	if resume.get_global_rect().has_point(pos):
		toggle()
		return
	for i in entries.size():
		if entries[i].is_visible_in_tree() and entries[i].get_global_rect().has_point(pos):
			choose(i)
			return

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M and scene.mission.completed:
			toggle()
		elif opened:
			if scene.districts.night_city and event.keycode in [KEY_F1,KEY_F2,KEY_F3]:
				scene.districts.night_city.visit(event.keycode-KEY_F1)
				toggle()
			elif scene.districts.xinhai and event.keycode==KEY_F6:
				_local(4)
				toggle()
			elif scene.districts.xinhai and event.keycode==KEY_T:
				_local(5)
				toggle()
			elif scene.districts.xinhai and event.keycode in [KEY_F1,KEY_F2,KEY_F3,KEY_F4]:
				_local(event.keycode-KEY_F1)
				toggle()
			elif scene.districts.aurelia and event.keycode in [KEY_F1,KEY_F2,KEY_F3,KEY_F4]:
				scene.districts.chapter.visit(event.keycode-KEY_F1)
				toggle()
			elif event.keycode == KEY_N: choose(10)
			elif event.keycode == KEY_0: choose(9)
			elif event.keycode == KEY_ESCAPE: toggle()
			elif event.keycode >= KEY_1 and event.keycode <= KEY_9: choose(event.keycode-KEY_1)
		else: return
		get_viewport().set_input_as_handled()
	elif opened and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle(event.position)
		get_viewport().set_input_as_handled()

func _local(i: int):
	var city = scene.districts
	if i==4:
		city.line.cycle_time()
		return
	if i!=5:
		city.canal.visit(city,i)
		return
	var dest: Vector3 = city.line.global_position+Vector3(8,1,35)
	city.stream(dest)
	scene.player.position = dest
	scene.player.velocity = Vector3.ZERO
	scene.player.rotation = Vector3.ZERO
	scene.player.camera.rotation = Vector3.ZERO
