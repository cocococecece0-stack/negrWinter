extends Control
## Shared title, pause extension and controller lab. No writes to a quest or
## transport object. The story owner can supply read-only journal entries.
const O=preload("options.gd")
const S=preload("session.gd")
const Glass=preload("../mobile/skin.gd")
signal screen_changed(page:String)
signal tutorial_event(action:String)
signal objective_requested(id:String)
signal settings_applied(values:Dictionary)
var field:=false
var host
var game
var preview
var surface
var physical_phone
var phone_live:=false
var phone_resume_physical:=false
var safe:=Rect2()
var map_start:=Vector2.ZERO
var map_center:=Vector2.ZERO
var map_rect:=Rect2()
var map_range:=100.
var map_ppm:=1.
var regions:={}
var from_map:=""
var outcome:=-1
var before_map_mouse:=Input.MOUSE_MODE_VISIBLE
var before_map_pause:=false
var page:=""
var root_page:=""
var title:Label
var sub:Label
var foot:Label
var grid:GridContainer
var buttons:={}
var captured:={}
var before:={}
var trial:=0.
var notice:=""
var return_page:=""
var training:=0
var start:=Vector2.ZERO
var training_id:=-1
var feed:=preload("overlay.gd").new()

func publish(entries:Array,places:Array,closures:Array) -> bool:
	if not feed.publish(entries,places,closures): return false
	if field:
		host.chart.dirty=true
		host.chart.gps.closures=feed.closures.duplicate()
		var core=game.get_node_or_null("CausalWorld")
		if core: core.changed=true
		host.chart.gps.version+=1
		host.sync()
	else:
		if page=="journal": go("journal")
	return true

var slot_id:=-1
var background:ColorRect

func _ready():
	game=host.scene if field else host.game
	add_to_group("world_interface")
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	hide()
	O.load_once()
	O.Diagnostics.mark("field_ui" if field else "atlas_ui")
	if field: O.prepare_mobile(get_viewport())
	theme=preload("theme/graphite.gd").make(O.values.contrast,O.values.text_scale)
	background=ColorRect.new()
	background.color=Color("121417ee")
	background.mouse_filter=MOUSE_FILTER_IGNORE
	background.show_behind_parent=true
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	title=label(35,Glass.PEARL)
	sub=label(19,Glass.GOLD)
	foot=label(18,Color("c9dadc"))
	foot.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	grid=GridContainer.new()
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",12)
	add_child(grid)
	resized.connect(reflow)
	call_deferred("boot")

func label(px:int,color:Color) -> Label:
	var out:=Label.new()
	out.add_theme_font_size_override("font_size",px)
	out.add_theme_color_override("font_color",color)
	out.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	out.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(out)
	return out

func boot():
	if not is_instance_valid(game) or not is_inside_tree(): return
	if field:
		O.apply(game,true)
		host.chart.heading_up=bool(O.values.heading)
		if S.arrival>=0 and game==get_tree().current_scene:
			var destination:=S.arrival
			S.arrival=-1
			if game.mission.completed and not game.districts.active and not game.transit.opened:
				game.transit.toggle()
				if game.transit.opened:
					var road=game.world.progress.get("open_road_v1")
					game.transit.choose(destination)
					var reach=game.districts.country
					if reach.rail.KEY in game.world.progress:
						reach.rail.resume(reach,game.world.progress[reach.rail.KEY])
					else: reach.resume(road)
		return
	if game.smoke: return
	O.apply(game,false)
	if host.touch: host.touch.refresh()
	if S.returning:
		S.returning=false
		if S.fresh:
			S.fresh=false
			game.save_game()
			if S.error!="": open("slots")
		return
	# External test/benchmark scripts own the scene they instantiate.
	var harness:=OS.get_cmdline_args().has("--script") or OS.get_cmdline_args().has("-s")
	if get_tree().current_scene==game and (not harness or game.args.has("--interactive")) and not game.args.has("--photo") and host.menu=="": open("title")

func reflow():
	if not grid: return
	if preview: preview.dismiss()
	captured.clear()
	safe=Glass.bounds(size)
	var box:=safe.grow(-28)
	if box.size.x>1090: box=box.grow_individual((1090-box.size.x)*.5,0,(1090-box.size.x)*.5,0)
	var x:=box.position.x
	var y:=box.position.y
	var width:=box.size.x
	title.position=Vector2(x,y)
	title.size=Vector2(width,58)
	sub.position=Vector2(x,y+58)
	sub.size=Vector2(width,40)
	grid.position=Vector2(x,y+119)
	grid.size=Vector2(width,box.size.y-210)
	foot.position=Vector2(x,box.end.y-78)
	foot.size=Vector2(width,78)
	queue_redraw()

func open(next:String):
	if not visible:
		before_map_mouse=Input.mouse_mode
		before_map_pause=get_tree().paused
		if field:
			host.controller.reset_touches()
		else:
			if host.touch:
				host.touch.reset()
				host.touch.queue_redraw()
			host.menu="hub"
			host.panel.hide()
		phone_live=next=="phone" and not before_map_pause and preload("phone/physical_screen.gd").available(self)
		get_tree().paused=not phone_live
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		root_page=next
		show()
	notice=""
	# Suspending the game must not create and dispose a live map viewport
	# during one physics interval. The world atlas is a separate explicit action.
	go(next)

func show_physical_phone()->bool:
	if not surface or not phone_live: return false
	var Adapter=preload("phone/physical_screen.gd")
	if not Adapter.available(self): return false
	if not physical_phone:
		physical_phone=Adapter.new()
		add_child(physical_phone)
	return physical_phone.open(self,surface)

func phone_fallback(pause_for_lens:=false):
	if pause_for_lens: phone_resume_physical=physical_phone!=null and physical_phone.shown
	if physical_phone and physical_phone.shown: physical_phone.detach(pause_for_lens)
	if phone_live: get_tree().paused=pause_for_lens
	if surface: surface.rebuild()

func phone_return_from_lens():
	if phone_live:
		get_tree().paused=false
		if phone_resume_physical: show_physical_phone()
		phone_resume_physical=false

func release_surface():
	if physical_phone and physical_phone.shown: physical_phone.detach()
	if surface:
		surface.dispose()
		surface=null
		background.color=Color("121417eb")

func close():
	release_surface()
	phone_live=false
	phone_resume_physical=false
	if preview:
		preview.dispose()
		preview=null
	if trial>0: revert()
	hide()
	captured.clear()
	if field:
		host.controller.reset_touches()
		host.queue_redraw()
	else:
		host.menu=""
		host.interrupted=false
		host.panel.hide()
		if host.touch:
			host.touch.reset()
			host.touch.update_state()
			host.touch.refresh()
	get_tree().paused=before_map_pause
	Input.mouse_mode=before_map_mouse if field or root_page!="title" else (Input.MOUSE_MODE_VISIBLE if game.mobile else Input.MOUSE_MODE_CAPTURED)
	page=""
	screen_changed.emit(page)

func option(key:String,rect:Rect2,text:String,active:=false):
	regions[key]=rect
	Glass.action(self,key,rect,text,active)

func _draw():
	if surface: return
	if preview:
		regions.clear()
		preview.draw(self)
		return
	if not grid: return
	var a:=grid.position+Vector2(0,-15)
	var b:=a+Vector2(grid.size.x,0)
	draw_line(a,b,Color("55656e"),1.)
	draw_line(a,a+Vector2(78,0),O.accent(),3.)
	var center:=b-Vector2(36,54)
	for i in 4:
		var r:=11.+i*6.
		draw_arc(center,r,PI*.18*i,PI*(1.16+.16*i),40,O.accent().lerp(Glass.PEARL,.18*i),2.,true)

func add(key:String,a:String,b:String,highlight:=false):
	var btn:=Button.new()
	btn.text=O.tr2(a,b)
	btn.icon=preload("symbols.gd").get_icon("map" if key=="world" else key)
	if btn.icon:
		btn.expand_icon=true
		btn.add_theme_constant_override("icon_max_width",28)
		btn.add_theme_constant_override("h_separation",14)
		btn.add_theme_color_override("icon_normal_color",O.accent())
		btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_constant_override("outline_size",1)
	btn.name=key
	btn.size_flags_horizontal=SIZE_EXPAND_FILL
	btn.size_flags_vertical=SIZE_EXPAND_FILL
	btn.clip_text=true
	btn.add_theme_color_override("font_color",O.accent() if highlight else Glass.PEARL)
	btn.pressed.connect(choose.bind(key))
	buttons[key]=btn
	grid.add_child(btn)

func go(next:String):
	release_surface()
	if phone_live: get_tree().paused=next!="phone"
	if preview:
		preview.dispose()
		preview=null
	for node in [title,sub,grid,foot]: node.visible=next!="world"
	if next in ["settings","phone","items","people","echo","wardrobe","garage"]:
		page=next
		captured.clear()
		for node in [title,sub,grid,foot]: node.hide()
		surface=preload("settings/workbench.gd").new() if next=="settings" else preload("phone/handset.gd").new()
		if next=="items":
			surface.free()
			surface=preload("inventory/workbench.gd").new()
		if next in ["wardrobe","garage"]:
			surface.free()
			surface=preload("equipment/wardrobe.gd").new() if next=="wardrobe" else preload("equipment/garage.gd").new()
		surface.mount(self,"general" if next=="settings" else next)
		if next=="phone" and phone_live: show_physical_phone()
		queue_redraw()
		screen_changed.emit(page)
		return
	if next=="world":
		from_map=page
		page=next
		preview=preload("atlas.gd").new()
		preview.start(self,true)
		preview.pause_entry=from_map=="pause"
		captured.clear()
		reflow()
		screen_changed.emit(page)
		return
	page=next
	captured.clear()
	training_id=-1
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	buttons.clear()
	grid.columns=2
	sub.text="NEGRWINTER     /     "+O.tr2("ЧАС ПРИЛИВА","TIDE HOUR")
	title.text=O.tr2("Час прилива","Tide Hour")
	sub.add_theme_color_override("font_color",O.accent())
	background.color=Color("080e15") if O.values.contrast else Color("121417eb")
	foot.text=notice
	match page:
		"title","pause":
			var rec:=S.inspect(S.active)
			if page=="pause":
				title.text=O.tr2("Пауза","Paused")
				add("resume","В игру","Resume",true)
			elif rec.state=="ok":
				add("continue","Продолжить","Continue",true)
				foot.text=summary(rec)
			add("new","Новая игра","New game",true)
			add("slots","Сохранения","Save slots")
			add("settings","Настройки","Settings")
			add("lesson","Как играть","How to play")
			add("world","Атлас мира","World atlas")
			if rec.state in ["ok","empty"] or page=="pause":
				add("people","Люди и хронология","Journal")
				add("map","Карта Атласа","Atlas map")
			else: foot.text=summary(rec)
			if page=="pause":
				add("save","Сохранить","Save")
				add("phone","Телефон","Phone")
		"outcome":
			title.text="Выбор у часов"
			if game.hero.position.distance_to(game.clockpoint)>=110.:
				foot.text="Подойдите к часам на площади."
			else:
				add("end0","Разбить часы","Break the clock")
				add("end1","Вернуть вечер","Restore the evening")
				if game.seals.size()>=6: add("end2","Третья частота","Third frequency")
				else: foot.text="Врата  %d / 6"%game.seals.size()
		"end_confirm":
			title.text="Закрепить выбор?"
			foot.text="Это действие завершит историю Атласа."
			add("end_yes",["Разбить часы","Вернуть вечер","Третья частота"][outcome],"Confirm")

		"new":
			title.text=O.tr2("Начать новую игру?","Start a new game?")
			slot_id=S.vacant()
			if slot_id>=0:
				sub.text=O.tr2("Отдельный слот  ","New slot  ")+str(slot_id+1)
				add("confirm","Начать","Start",true)
			else: sub.text=O.tr2("Нет свободных слотов. Сохранения не изменены.","No slots available. Existing saves are safe.")
		"slots":
			title.text=O.tr2("Сохранения","Saved journeys")
			for i in S.MAX_SLOTS:
				var rec:=S.inspect(i)
				var line:="%02d   ·   "%(i+1)+summary(rec)
				add("slot"+str(i),line,line,i==S.active)
		"recover":
			title.text=O.tr2("Резервная копия","Backup available")
			sub.text=O.tr2("Восстановление займёт свободный слот. Оригинал сохранится.","Restore to a free slot and keep the original files.")
			if S.vacant()>=0: add("copy","Восстановить копию","Restore a copy",true)
			else: foot.text=O.tr2("Нет места для копии","No free slot for a copy")
		"lesson": lesson()
		"journal":
			title.text=O.tr2("Журнал кампании","Campaign journal")
			sub.text=preload("hud/readout.gd").objective(game)
			foot.text=preload("phone/ports.gd").letter(game.letter())
			add("log","Письмо","Letter")
			add("map","К цели","Show objective",true)
			for i in mini(4,feed.journal.size()):
				var entry:Dictionary=feed.journal[i]
				add("event"+str(i),entry.title,entry.get("en",entry.title))
		"loading":
			title.text=O.tr2("Загрузка…","Loading…")
			sub.text=O.tr2("Восстановление мира","Restoring the world")
	if page not in ["title","pause","loading","trial"]: add("back","Назад","Back")
	if buttons:
		buttons.values()[0].grab_focus()
	reflow()
	screen_changed.emit(page)

func summary(rec:Dictionary) -> String:
	match rec.state:
		"empty": return O.tr2("Свободно","Empty")
		"broken": return O.tr2("Повреждён","Damaged")
		"incompatible": return O.tr2("Другая версия","Incompatible")
	var stamp:=Time.get_datetime_string_from_unix_time(rec.time,true).left(16)
	return "%s  /  %02d   ·   %s UTC"%[rec.city,rec.stage+1,stamp]+("  ↶" if rec.state=="backup" else "")

func apply():
	O.apply(game,field)
	theme=preload("theme/graphite.gd").make(O.values.contrast,O.values.text_scale)
	if field:
		host.mirror=bool(O.values.left)
		host.chart.heading_up=bool(O.values.heading)
		host.layout()
	elif host.touch:
		host.touch.stick_on_right=bool(O.values.left)
		host.touch.layout()
	settings_applied.emit(O.values.duplicate())

func revert():
	O.values=before.duplicate()
	trial=0.
	apply()

func _process(dt):
	if surface: return
	if preview: preview.pad_tick(self,dt)
	if not visible and not field and host and not host.interrupted and host.menu=="pause" and game.ready_to_play and not game.smoke:
		open("pause")
	if trial>0:
		trial-=dt
		sub.text=O.tr2("Возврат через ","Restore in ")+str(ceili(trial))
		if trial<=0:
			revert()
			go("picture")

func load_slot(id:int,new_game:=false):
	if preload("res://native/core/boot/live.gd").accept(self,id,new_game): return
	if not S.select(id):
		foot.text=O.tr2("Ошибка записи","Write failed")
		return
	var record:=S.inspect(id)
	S.fresh=new_game
	go("loading")
	if DisplayServer.get_name()=="headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw
	get_tree().paused=false
	var result:Error
	if record.world and not new_game:
		result=S.expedition(get_tree())
	else:
		S.returning=true
		result=get_tree().change_scene_to_file("res://native/main.tscn")
	if result!=OK:
		S.returning=false
		get_tree().paused=true
		notice=error_string(result)
		go("slots")

func choose(key:String):
	if not visible or page=="loading": return
	O.feedback()
	notice=""
	if key.begins_with("slot") and key!="slots":
		slot_id=int(key.substr(4))
		var rec:=S.inspect(slot_id)
		match rec.state:
			"ok": load_slot(slot_id)
			"empty":
				go("new")
				slot_id=int(key.substr(4))
				sub.text=O.tr2("Отдельный слот  ","New slot  ")+str(slot_id+1)
			"backup": go("recover")
			_: foot.text=summary(rec)
		return
	if key.begins_with("event"):
		objective_requested.emit(feed.journal[int(key.substr(5))].id)
		return
	match key:
		"end0","end1","end2":
			outcome=int(key.right(1))
			go("end_confirm")
		"end_yes":
			if page=="end_confirm":
				close()
				host.story_action(6,outcome)
		"copy":
			var new_id:=S.recover(S.inspect(slot_id))
			if new_id<0: foot.text=O.tr2("Ошибка восстановления","Recovery failed")
			else: load_slot(new_id)
		"continue": load_slot(S.active)
		"confirm": load_slot(slot_id,true)
		"resume": close()
		"save":
			game.save_game()
			foot.text=O.tr2("Сохранено","Saved") if S.error=="" else S.error
		"log","map":
			close()
			host.toggle(key)
		"back":
			if page==root_page: close()
			elif page in ["controls","picture","access"]: go("settings")
			elif page=="recover": go("slots")
			elif page=="lesson" and return_page!="": go(return_page)
			else: go(root_page)
		"lesson":
			return_page=page
			training=0
			go("lesson")
		"practice": advance()
		_: go(key)

func lesson():
	title.text=O.tr2("Тренировка","Practice")+"   %d / 6"%(training+1)
	sub.text=O.tr2(["Проведите слева для движения","Проведите справа для обзора","Нажмите действие у объекта","Карта · выберите цель","После остановки переключайте D / R","Откат возвращает одно изменение"][training],["Swipe on the left to move","Swipe on the right to look","Use a nearby object","Map · pick a destination","Stop before selecting D / R","Rewind reverses one change"][training])
	if training>=2:
		add("practice",["","","Действие","Карта","D / R","Откат"][training],["","","Use","Map","D / R","Rewind"][training],true)
	else: foot.text=O.tr2("Попробуйте жест или используйте стрелки","Try a gesture or use the arrow keys")

func advance():
	tutorial_event.emit(["move","look","use","map","drive","rewind"][training])
	training+=1
	go(return_page if training>=6 else "lesson")

func leave_map():
	if from_map in ["pause",""]: close()
	else: go(from_map)

func browse(event):
	if preview and preview.gamepad(self,event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and preview.keyboard(self,event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and preview.search.has_focus(): return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		leave_map()
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			preview.orbit(self,event)
		elif preview.fingers.has(-1):
			var pan:=InputEventScreenDrag.new()
			pan.index=-1
			pan.relative=event.relative
			preview.handle(self,pan)
	elif event is InputEventMouseButton:
		if preview.search.visible and preview.search.get_rect().has_point(event.position): return
		if event.button_index==MOUSE_BUTTON_LEFT:
			var tap:=InputEventScreenTouch.new()
			tap.index=-1
			tap.position=event.position
			tap.pressed=event.pressed
			browse(tap)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and map_rect.has_point(event.position): preview.zoom_at(self,event.position,.8 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.25)
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event is InputEventScreenTouch and event.pressed and preview.search.visible and preview.search.get_rect().has_point(event.position):
			preview.search.grab_focus()
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_show(preview.search.text,preview.search.get_global_rect())
		elif preview.handle(self,event): captured.clear()
		elif event is InputEventScreenTouch and preview.fingers.is_empty():
			if event.pressed and not event.canceled:
				for k in regions:
					if regions[k].has_point(event.position): captured[event.index]=k
			else:
				var key:String=captured.get(event.index,"")
				captured.erase(event.index)
				if not event.canceled and regions.has(key) and regions[key].has_point(event.position):
					if key=="CLOSE": leave_map()
					elif key=="SYSTEM": go("pause")
					else: preview.choose(self,key)
	else: return
	get_viewport().set_input_as_handled()

func _input(event):
	if not visible: return
	if surface:
		if physical_phone and physical_phone.shown:
			if physical_phone.handle(event): get_viewport().set_input_as_handled()
		elif surface.handle(event): get_viewport().set_input_as_handled()
		return
	if preview:
		browse(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			if page=="trial": choose("undo")
			elif buttons.has("back"): choose("back")
			elif page=="pause": close()
			get_viewport().set_input_as_handled()
		elif page=="lesson" and training<2 and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			advance()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			for k in buttons:
				if buttons[k].get_global_rect().has_point(event.position):
					captured[event.index]=k
					buttons[k].grab_focus()
					break
			if page=="lesson" and training<2 and (event.position.x<size.x*.5)==(training==0):
				start=event.position
				training_id=event.index
		else:
			var key:String=captured.get(event.index,"")
			captured.erase(event.index)
			if training_id==event.index: training_id=-1
			if not event.canceled and buttons.has(key) and buttons[key].get_global_rect().has_point(event.position): choose(key)
	elif event is InputEventScreenDrag:
		if training_id==event.index and event.position.distance_to(start)>55: advance()
	else: return
	get_viewport().set_input_as_handled()

func _notification(what):
	if is_inside_tree() and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:
		O.Diagnostics.mark("suspend" if what==NOTIFICATION_APPLICATION_PAUSED else "resume")
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		captured.clear()
		if physical_phone and physical_phone.shown: physical_phone.clear_input()
		elif surface: surface.suspend()
		if preview: preview.dismiss()
		training_id=-1
		if trial>0:
			revert()
			go("picture")
