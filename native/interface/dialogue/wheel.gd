extends Control
## Presentation-only conversation owner. The selected citizen is a live actor;
## dispatch goes exclusively through the existing citizen / Neighborhood ports.
const Glass=preload("../../mobile/skin.gd")
const Book=preload("res://data/living_v4/neighbors.gd")
const LABELS=["Поговорить","Флирт","Угостить","Помочь","Подвезти"]
const CATEGORIES=["talk","flirt","treat","help","ride"]
const LEASE=&"dialogue_wheel"
const OPS={
	"meet":["talk","Познакомиться"],"invite":["talk","Предложить встречу"],
	"visit":["talk","Остаться поговорить"],"remote":["talk","Созвониться"],
	"reply":["talk","Поблагодарить"],"pair":["flirt","Согласиться на свидание"],
	"friends":["flirt","Остаться друзьями"],"dinner":["treat","Пригласить на чай"]
}
var life
var opened:=false
var site:=""
var actor:=""
var candidate:=""
var scope:={}
var offers:={}
var current_line:=""
var last_line:=""
var last_event:=""
var chosen:=0
var hover:=-1
var pointer:=-1
var capture_kind:=""
var down:=Vector2.ZERO
var down_hit:=""
var pulse:=0.
var safe:=Rect2()
var prompt_rect:=Rect2()
var panel_rect:=Rect2()
var ring:=Vector2.ZERO
var radius:=0.
var inner:=0.
var unit:=1.
var button_rects:={}
var previous_hud:=true
var previous_mission:=true
var previous_mouse:=Input.MOUSE_MODE_VISIBLE
var selected_source:={}
var is_touch:=false
var speech:=""
var borrowed_lens:Camera3D
var saved_lens:=Transform3D.IDENTITY
var saved_fov:=0.
var subscribed_core
var rewinding:=false

func attach(owner):
	life=owner
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	is_touch=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	_layout()

func manager():
	return life.scene.get_node_or_null("CausalWorld/Neighborhood") if is_instance_valid(life) and is_instance_valid(life.scene) else null

func pad():
	return life.scene.get_node_or_null("TouchControls")

func _available()->bool:
	if not is_instance_valid(life) or not is_instance_valid(life.player) or not manager(): return false
	var p=life.player
	var t=pad()
	if not t or t.finished or not t.overlay or not life.scene.transit: return false
	if get_tree().paused or t.overlay.hub.visible or t.overlay.sheet!="" or life.scene.transit.opened: return false
	if p.driver or p.passenger or p.flight.enabled or p.crouched or not p.is_physics_processing() or not p.is_on_floor(): return false
	return _player_lens_owned()

func _player_lens_owned()->bool:
	var p=life.player
	var motion=life.scene.get_node_or_null("MotionV2")
	var view:=get_viewport().get_camera_3d()
	return view==p.camera or (motion!=null and view==motion.safety.proxy and motion.safety.original==p.camera)

func _frame_actor():
	# Keep the production eye and its collision-safe optical proxy. The
	# dialogue may frame the lens, but never takes ownership or teleports it.
	if not opened or not _player_lens_owned() or is_instance_valid(borrowed_lens):return
	var w=life.citizens.live.get(site)
	if not is_instance_valid(w):return
	var cam:Camera3D=life.player.camera
	var target:Vector3=w.global_position+Vector3.UP*1.10
	var dist:=cam.global_position.distance_to(target)
	if dist<.65 or dist>3.65:return
	borrowed_lens=cam
	saved_lens=cam.transform
	saved_fov=cam.fov
	# The NPC stays slightly left of center, with room for the ring on the
	# right. Move only the lens angle, leaving its collision-safe origin.
	target+=cam.global_basis.x*.13
	cam.look_at(target,Vector3.UP)
	cam.fov=minf(saved_fov,clampf(rad_to_deg(2.*atan(.66/dist)),39.,57.))
	cam.force_update_transform()

func _restore_camera():
	if is_instance_valid(borrowed_lens):
		borrowed_lens.transform=saved_lens
		borrowed_lens.fov=saved_fov
		borrowed_lens.force_update_transform()
	borrowed_lens=null

func _core_rewound(_id:String):
	_restore_camera()
	if not rewinding:close()


func _focus()->String:
	if not _available() or not life.free_hands(): return ""
	var cast=life.citizens
	var m=manager()
	cast.select()
	var s:String=cast.focus
	if s=="" or not m.sites.has(s): return ""
	var w:String=m.sites[s]
	if not w in m.context().near: return ""
	var model:Dictionary=m.life.snapshot(m.context())
	for target in m.life.offers:
		var opt:Dictionary=m.life.offers[target]
		if opt.actor==w and opt.op in OPS and _row(model,target):return s
	# The already-shipped local assistance action can remain after named talk.
	if not cast._recent(s,95.) and not cast.select().is_empty():return s
	return ""

func _row(model:Dictionary,target:String)->Dictionary:
	for tab in ["contacts","messages","spark","notes"]:
		for row in model.get(tab,[]):
			if row.id==target:return row
	return {}

func _same_target()->bool:
	if not _available() or actor=="" or site=="":return false
	var m=manager()
	var ctx:Dictionary=m.context()
	var w=life.citizens.live.get(site)
	return is_instance_valid(w) and w.is_visible_in_tree() and actor in ctx.near and m.sites.get(site)==actor and ctx.slot==scope.slot and ctx.region_id==scope.region_id and str(m.core.db.generation)==scope.timeline_id

func _refresh():
	var m=manager()
	var ctx:Dictionary=m.context()
	var model:Dictionary=m.life.snapshot(ctx)
	offers={}
	for cat in CATEGORIES: offers[cat]=[]
	for target in m.life.offers:
		var opt:Dictionary=m.life.offers[target]
		if opt.actor!=actor or not OPS.has(opt.op):continue
		var row:=_row(model,target)
		if row.is_empty():continue
		var kind:Array=OPS[opt.op]
		offers[kind[0]].append({"target":target,"verb":opt.verb,"label":kind[1],"body":row.body,"op":opt.op})
	# Legacy assistance is not a fabricated named social command. Only present
	# the actual prompt if the physical actor currently has a fresh offer.
	var cast=life.citizens
	cast.release(site,LEASE)
	if not cast._recent(site,95.):
		var help:String=cast.select()
		if cast.focus==site and not help.is_empty():
			offers.help.append({"target":"legacy","verb":"help","label":help,"body":help})
	cast.request(site,LEASE,&"wait",30.)
	if chosen<0 or chosen>=CATEGORIES.size():chosen=0
	var list:Array=offers[CATEGORIES[chosen]]
	if list.is_empty() and last_line.is_empty():
		for i in CATEGORIES.size():
			if not offers[CATEGORIES[i]].is_empty():
				chosen=i
				break
	_line()
	_layout()

func _line():
	var rows:Array=offers.get(CATEGORIES[chosen],[])
	current_line=last_line if not last_line.is_empty() else (str(rows[0].body) if not rows.is_empty() else Book.PEOPLE[actor][7])
	if current_line.is_empty(): current_line=Book.PEOPLE[actor][7]

func open_dialogue()->bool:
	if opened:return false
	var s:=_focus()
	if s.is_empty():return false
	var m=manager()
	var w:String=m.sites[s]
	if not life.citizens.request(s,LEASE,&"wait",30.):return false
	var ctx:Dictionary=m.context()
	site=s
	actor=w
	scope={"slot":ctx.slot,"region_id":ctx.region_id,"timeline_id":str(m.core.db.generation)}
	chosen=0
	hover=-1
	last_event=""
	last_line=""
	speech=""
	opened=true
	var t=pad()
	t.reset_touches()
	previous_hud=t.overlay.visible
	t.overlay.hide()
	var mission=life.scene.get_node_or_null("MissionHUD")
	if mission and mission is CanvasLayer:previous_mission=mission.visible; mission.hide()
	previous_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	subscribed_core=m.core
	subscribed_core.rewind_started.connect(_core_rewound)
	_refresh()
	_frame_actor()
	return true

func close():
	if not opened and pointer==-1:return
	var was_open:=opened
	opened=false
	_restore_camera()
	if is_instance_valid(subscribed_core) and subscribed_core.rewind_started.is_connected(_core_rewound):
		subscribed_core.rewind_started.disconnect(_core_rewound)
	subscribed_core=null
	if is_instance_valid(life) and life.citizens and site!="":life.citizens.release(site,LEASE)
	var t=pad() if is_instance_valid(life) else null
	if was_open and t:
		t.reset_touches()
		t.overlay.visible=previous_hud
		var mission=life.scene.get_node_or_null("MissionHUD")
		if mission and mission is CanvasLayer:mission.visible=previous_mission
		Input.mouse_mode=previous_mouse
	site=""
	actor=""
	candidate=""
	scope={}
	offers={}
	current_line=""
	last_event=""
	last_line=""
	speech=""
	hover=-1
	_cancel_pointer()
	_layout()

func _cancel_pointer():
	pointer=-1
	capture_kind=""
	down_hit=""
	hover=-1

func _rewind_available()->bool:
	if not opened or last_event.is_empty() or not _same_target():return false
	var m=manager()
	var e:Dictionary=m.core.db.by_id.get(last_event,{})
	if e.is_empty() or not e.get("reversible",false) or e.kind!="choice" or not m.core.db.effective.has(last_event):return false
	if e.region_id!=scope.region_id or m.core.db.tick-e.tick>12*60 or last_event in m.core.db.anchors.values():return false
	# A short phrase button must not silently erase a later family decision.
	for child in m.core.db.events:
		if child.event_id!=last_event and m.core.db.effective.has(child.event_id) and last_event in child.causes:return false
	return m.core._writable()

func _choice(i:int):
	if not _same_target():close();return
	var m=manager()
	var old_rows:Array=offers.get(CATEGORIES[chosen],[])
	if i<0 or i>=old_rows.size():return
	var intended:Dictionary=old_rows[i]
	var key:String=intended.target
	last_line=""
	_refresh()
	var found:Dictionary={}
	for opt in offers.get(CATEGORIES[chosen],[]):
		if opt.target==key and opt.verb==intended.verb:found=opt;break
	if found.is_empty():speech="Предложение уже изменилось";_layout();return
	if key=="legacy":
		var cast=life.citizens
		cast.release(site,LEASE)
		var prompt:String=cast.select()
		if cast.focus==site and not prompt.is_empty() and not cast._recent(site,95.) and cast.use(false):
			last_line=life.message
			last_event=""
		cast.request(site,LEASE,&"wait",30.)
	else:
		m.serial+=1
		var request:=scope.duplicate()
		request.merge({"target_ref":key,"kind":found.verb,"request_id":"wheel.%d.%d.%d"%[m.core.db.generation,m.core.db.seq+1,m.serial]})
		var receipt:Dictionary=m.ui_request(request)
		if receipt.get("status")=="accepted":
			last_event=receipt.event_id
			m.life.pop.hold(actor,m.core.db.tick)
			var p:Array=Book.PEOPLE[actor]
			last_line=str({"meet":p[7],"invite":p[8],"visit":p[10],"remote":p[9],"reply":Book.postcard(actor,m.core.db.tick/m.life.Pop.DAY)}.get(found.op,found.body))
		else:speech="Действие сейчас недоступно"
	_refresh()

func rewind_phrase()->bool:
	if not _rewind_available():return false
	rewinding=true
	var result:Dictionary=manager().core.restore_id(last_event,true)
	rewinding=false
	if not result.ok:return false
	_restore_camera()
	last_event=""
	last_line=""
	speech="Фраза отмотана"
	_refresh()
	return true

func _process(dt):
	if not is_instance_valid(life):return
	pulse-=dt
	if pulse>0.:return
	pulse=.16
	if opened:
		if not _same_target():close();return
		# Refresh once per interaction, not every frame. Still revalidate each
		# choice at dispatch; an expired offer must never create a new event.
		_layout()
	else:
		candidate=_focus()
		queue_redraw()

func _layout():
	if not is_inside_tree():return
	var view:=get_viewport_rect().size
	safe=Glass.safe(view,DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area()) if OS.get_name() in ["Android","iOS"] else Glass.bounds(view)
	unit=clampf(safe.size.y/420.,.76,3.)
	var bottom:=safe.end.y-10.*unit
	var w:=minf(safe.size.x*.81,650.*unit)
	var h:=124.*unit
	panel_rect=Rect2(Vector2(safe.get_center().x-w*.5,bottom-h),Vector2(w,h))
	var room:=panel_rect.position.y-safe.position.y
	radius=minf(105.*unit,room*.46)
	inner=radius*.37
	ring=Vector2(minf(safe.position.x+safe.size.x*.78,safe.end.x-radius-7.*unit),safe.position.y+room*.48)
	prompt_rect=Rect2(Vector2(safe.end.x-220.*unit,safe.position.y+safe.size.y*.41),Vector2(200.,43.)*unit)
	button_rects={}
	if opened:
		var rows:Array=offers.get(CATEGORIES[chosen],[])
		var buttons:=mini(2,rows.size())+int(_rewind_available())
		var btnw:float=(panel_rect.size.x-18.*unit-6.*unit*max(0,buttons-1))/max(1,buttons)
		for j in mini(2,rows.size()):
			button_rects["choice%d"%j]=Rect2(Vector2(panel_rect.position.x+9.*unit+j*(btnw+6.*unit),panel_rect.end.y-44.*unit),Vector2(btnw,36.*unit))
		if _rewind_available():
			button_rects["rewind"]=Rect2(Vector2(panel_rect.end.x-9.*unit-btnw,panel_rect.end.y-44.*unit),Vector2(btnw,36.*unit))
		button_rects["close"]=Rect2(safe.end-Vector2(49.*unit,safe.size.y-6.*unit),Vector2(43.,43.)*unit)
	queue_redraw()

func _sector(p:Vector2)->int:
	var d:=p-ring
	if d.length()<inner or d.length()>radius+2.*unit:return -1
	return posmod(roundi((d.angle()+PI*.5)/TAU*5.),5)

func _hit(p:Vector2)->String:
	for b in button_rects:
		if button_rects[b].has_point(p):return b
	var i:=_sector(p)
	return "sector%d"%i if i>=0 else ""

func _select(i:int):
	if i<0 or i>=5 or offers.get(CATEGORIES[i],[]).is_empty():return
	chosen=i
	last_line=""
	speech=""
	_line()
	_layout()

func handle(event:InputEvent)->bool:
	# Only the modal/prompt consumes input; unhandled events retain their
	# normal movement/HUD/vehicle paths. No global touch reset on release.
	if event is InputEventKey:
		if not event.pressed or event.echo:return opened
		if not opened:
			if event.keycode==KEY_G and open_dialogue():return true
			return false
		match event.keycode:
			KEY_ESCAPE, KEY_G: close()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:_select(event.keycode-KEY_1)
			KEY_LEFT,KEY_UP:
				for j in range(1,6):
					var n:=posmod(chosen-j,5)
					if not offers.get(CATEGORIES[n],[]).is_empty():_select(n);break
			KEY_RIGHT,KEY_DOWN:
				for j in range(1,6):
					var n:=posmod(chosen+j,5)
					if not offers.get(CATEGORIES[n],[]).is_empty():_select(n);break
			KEY_ENTER, KEY_E: _choice(0)
			KEY_Z:_choice(1)
			KEY_R:rewind_phrase()
		return true
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		var id:int=event.index if event is InputEventScreenTouch else -2
		var canceled:bool=event.canceled if event is InputEventScreenTouch else false
		if event.pressed and not canceled:
			if pointer!=-1:return opened
			if not opened:
				if candidate.is_empty() or not prompt_rect.has_point(event.position) or not open_dialogue():return false
				capture_kind="launch"
			else:capture_kind="modal"
			pointer=id
			down=event.position
			down_hit=_hit(down) if capture_kind=="modal" else ""
			hover=_sector(down)
			queue_redraw()
			return true
		if pointer==id:
			var hit:=_hit(event.position)
			var was:=capture_kind
			var started:=down_hit
			var moved:bool=down.distance_to(event.position)>18.*unit
			_cancel_pointer()
			if not canceled and opened:
				if hit.begins_with("sector") and (was!="launch" or moved):_select(int(hit.trim_prefix("sector")))
				elif was!="launch" and hit==started and not moved:
					if hit.begins_with("choice"):_choice(int(hit.trim_prefix("choice")))
					elif hit=="rewind":rewind_phrase()
					elif hit=="close":close()
			queue_redraw()
			return true
		return opened
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if opened:
			var id:int=event.index if event is InputEventScreenDrag else -2
			if id==pointer:
				hover=_sector(event.position)
				queue_redraw()
			return true
	return opened

func _input(event):
	if handle(event):get_viewport().set_input_as_handled()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:close()

func _text(value:String,r:Rect2,size_px:int,color:=Glass.PEARL,center:=false):
	Glass.text(self,r.get_center()-Vector2(r.size.x*.5,0.),value,r.size.x,size_px,color,center)

func _lines(text:String,max_width:float,px:int)->PackedStringArray:
	var font:=ThemeDB.fallback_font
	var rows:=PackedStringArray()
	var line:=""
	for word in text.replace("\n"," ").split(" ",false):
		var test:=(line+" "+word).strip_edges()
		if font.get_string_size(test,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width and line!="":
			rows.append(line)
			line=word
		else:line=test
	if line!="":rows.append(line)
	return rows

func _icon(i:int,p:Vector2,d:float,col:Color):
	match i:
		0:Glass.icon(self,"talk",p,d,col)
		4:Glass.icon(self,"car",p,d,col)
		3:Glass.icon(self,"use",p,d,col)
		1:
			draw_circle(p+Vector2(-.15,-.10)*d,.19*d,col,true,-1,true)
			draw_circle(p+Vector2(.15,-.10)*d,.19*d,col,true,-1,true)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-.32,-.04)*d,p+Vector2(.32,-.04)*d,p+Vector2(0,.29)*d]),col)
		2:
			var r:=Rect2(p-Vector2(.25,.20)*d,Vector2(.45,.36)*d)
			draw_rect(r,col,false,maxf(1.,d*.065))
			draw_arc(p+Vector2(.22,-.01)*d,.12*d,-PI*.5,PI*.5,16,col,maxf(1.,d*.06),true)
			draw_line(p+Vector2(-.33,.23)*d,p+Vector2(.32,.23)*d,col,maxf(1.,d*.06),true)

func _draw():
	if not is_instance_valid(life):return
	if not opened:
		if candidate.is_empty() or not _available():return
		var who:String=manager().sites.get(candidate,"")
		if not Book.PEOPLE.has(who):return
		Glass.panel(self,prompt_rect,false,14)
		Glass.icon(self,"talk",prompt_rect.position+Vector2(22.,21.)*unit,24.*unit,Glass.GOLD)
		var title:String=("Разговор · " if is_touch else "G · ")+Book.PEOPLE[who][0]
		_text(title,Rect2(prompt_rect.position+Vector2(40.,0.)*unit,prompt_rect.size-Vector2(47.*unit,0)),roundi(17*unit))
		return
	if actor=="":return
	# Five separated annular wedges; the center remains transparent world.
	for i in 5:
		var on:bool=not offers.get(CATEGORIES[i],[]).is_empty()
		var selected:bool=on and (chosen==i or hover==i)
		var a:float=-PI*.5+i*TAU/5.
		var span:=TAU/10.-.026
		var poly:=PackedVector2Array()
		for j in 25:poly.append(ring+Vector2.from_angle(a-span+j*span*2./24.)*radius)
		for j in range(24,-1,-1):poly.append(ring+Vector2.from_angle(a-span+j*span*2./24.)*inner)
		draw_colored_polygon(poly,Color("504535df") if selected else Color("1e2933db" if on else "1a242c9c"))
		poly.append(poly[0])
		draw_polyline(poly,Glass.GOLD if selected else Color("d5e0eb72" if on else "77828c65"),maxf(1.,unit*1.15),true)
		var at:=ring+Vector2.from_angle(a)*(radius*.72)
		var col:Color=Glass.GOLD if on else Color("9da5ad")
		_icon(i,at-Vector2(0,8.*unit),27.*unit,col)
		var tw:=minf(radius*.99,122.*unit)
		_text(LABELS[i],Rect2(at-Vector2(tw*.5,-7.*unit),Vector2(tw,17.*unit)),roundi(14.*unit),Glass.PEARL if on else Color("bbc1c8"),true)
		if not on:_text("Недоступно",Rect2(at-Vector2(tw*.5,-22.*unit),Vector2(tw,13.*unit)),roundi(10.5*unit),Color("aab1b8"),true)
	draw_arc(ring,inner-3.*unit,0.,TAU,64,Glass.GOLD,1.5*unit,true)
	Glass.panel(self,panel_rect,false,14)
	var tag:=Rect2(panel_rect.position-Vector2(0.,13.*unit),Vector2(minf(125.*unit,panel_rect.size.x*.32),26.*unit))
	Glass.panel(self,tag,true,13)
	_text(Book.PEOPLE[actor][0].to_upper(),tag,roundi(14.5*unit),Glass.GOLD,true)
	var rows:=_lines(current_line,panel_rect.size.x-24.*unit,roundi(17.*unit))
	for j in mini(rows.size(),3):
		var text:=rows[j]+("…" if j==2 and rows.size()>3 else "")
		_text(text,Rect2(panel_rect.position+Vector2(12.,17.+18.*j)*unit,Vector2(panel_rect.size.x-24.*unit,18.*unit)),roundi(17.*unit))
	var choices:Array=offers.get(CATEGORIES[chosen],[])
	for key in button_rects:
		var r:Rect2=button_rects[key]
		Glass.panel(self,r,key=="rewind",14)
		var label:String="×" if key=="close" else ("Отмотать фразу" if key=="rewind" else choices[int(key.trim_prefix("choice"))].label)
		_text(label,r.grow(-5.*unit),roundi(15.*unit),Glass.GOLD if key=="rewind" else Glass.PEARL,true)
	if speech!="":
		_text(speech,Rect2(panel_rect.position-Vector2(0,29.*unit),panel_rect.size*Vector2(1,0)+Vector2(0,22.*unit)),roundi(14.*unit),Glass.GOLD,true)
