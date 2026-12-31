extends RefCounted
const G = preload("geography.gd")
const Glass = preload("../mobile/skin.gd")
const Folio=preload("folio.gd")
const Board = preload("relief.gd")
const MINT = Glass.GOLD
var layer:=0 # annotations only, never hide closures or change the route
var board: Board
var city := 0
var deck := -1
var fingers := {}
var origin := Vector2.ZERO
var moved := false
var used := []
var selected := []
var page := 0
var method:=0
var tab := 0
var search: LineEdit
var visible_rows := []
var history := ConfigFile.new()
var path := ""
var feed
var query := false
var current := 0
var locks := []
var notice := ""
const Basin=preload("../country/geo.gd")
var wide:=true
var world_pick:=Vector2.INF
var zoom_tween:Tween
var chosen_city:=-1
var base_radius:=0.
var pause_entry:=false
var fitting:=false
var fit_pose:=[]
var moved_px:=0.
var query_hits:=[]
var elevations:={}
const Options=preload("options.gd")

# The last view is an optional UI bookmark, never the spawn position or
# a mandatory zoom on entry. Save world XZ even when viewing a street.
var bookmark:=[]
var pan:=Vector2.ZERO
var orbit_axis:=Vector2.ZERO
var highlight:=""
var crosshair:=false

func save_view(h):
	if fitting or current<0 or not board or not h: return
	var q:=position(h)
	if not Basin.WORLD.has_point(q): return
	var cfg:=ConfigFile.new()
	if cfg.load(path) not in [OK,ERR_FILE_NOT_FOUND]: return
	cfg.set_value("camera","last",[q,h.map_range,board.yaw,board.pitch,board.flat,deck,wide,base_radius])
	if cfg.save(path)!=OK: push_warning("Atlas view not saved")

func read_view():
	var pose=history.get_value("camera","last",[])
	if not pose is Array or pose.size()!=8 or not pose[0] is Vector2 or not Basin.WORLD.has_point(pose[0]): return
	for i in [1,2,3,7]:
		if typeof(pose[i]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(pose[i]): return
	if not pose[4] is bool or not pose[6] is bool or not pose[5] is int or pose[5] not in [-1,0,32,64]: return
	if not pose[6] and Basin.inside(pose[0])<0: return
	bookmark=pose

func restore_view(h):
	if not bookmark: return
	fitting=false
	wide=bookmark[6]
	if not wide: city=Basin.inside(bookmark[0])
	h.map_center=bookmark[0]-shift()
	h.map_range=clampf(bookmark[1],14.,9500.)
	board.yaw=wrapf(bookmark[2],-PI,PI)
	board.pitch=clampf(bookmark[3],34.,84.)
	board.flat=bookmark[4] or bool(Options.values.calm)
	deck=bookmark[5] if not wide and city==3 else -1
	base_radius=clampf(bookmark[7],0.,9500.)
	selected=[]
	chosen_city=-1
	query=false

func pad_tick(h,dt:float):
	if pan==Vector2.ZERO and orbit_axis==Vector2.ZERO: return
	if query or fingers or not h.map_rect.has_area(): return
	if zoom_tween:
		zoom_tween.kill()
		zoom_tween=null
	var secs:=minf(dt,.05)
	var mid:Vector2=h.map_start
	var step:Vector2=pan.limit_length()*h.map_rect.size.y*secs*.9
	if not board.flat: board.pitch=clampf(board.pitch-orbit_axis.y*secs*42.,35.,84.)
	anchor(h,mid,mid-step,1.,orbit_axis.x*secs*1.5)
	h.queue_redraw()

func cycle(h,step:int):
	var keys:Array=h.regions.keys()
	if not keys: return
	var i:=keys.find(highlight)
	highlight=keys[posmod(i+step if i>=0 else (0 if step>0 else -1),keys.size())]
	crosshair=false
	h.queue_redraw()

func press(h,key:String):
	highlight=""
	crosshair=false
	if current>=0: h.choose(key)
	elif key=="CLOSE": h.leave_map()
	elif key=="SYSTEM": h.go("pause")
	else: choose(h,key)

func gamepad(h,e) -> bool:
	if e is InputEventJoypadMotion:
		if e.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]: return true
		var amount:=signf(e.axis_value)*clampf((absf(e.axis_value)-.21)/.79,0.,1.)
		match e.axis:
			JOY_AXIS_LEFT_X: pan.x=amount
			JOY_AXIS_LEFT_Y: pan.y=amount
			JOY_AXIS_RIGHT_X: orbit_axis.x=amount
			JOY_AXIS_RIGHT_Y: orbit_axis.y=amount
		if amount and not query:
			highlight=""
			crosshair=true
		return true
	if not e is InputEventJoypadButton: return false
	if not e.pressed: return true
	match e.button_index:
		JOY_BUTTON_B:
			if query: choose(h,"FIND")
			else: press(h,"CLOSE")
		JOY_BUTTON_Y: choose(h,"FIT")
		JOY_BUTTON_X: choose(h,"HOME" if current>=0 else "FIT")
		JOY_BUTTON_RIGHT_SHOULDER: choose(h,"IN")
		JOY_BUTTON_LEFT_SHOULDER: choose(h,"OUT")
		JOY_BUTTON_RIGHT_STICK: choose(h,"NORTH")
		JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT: cycle(h,-1)
		JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT: cycle(h,1)
		JOY_BUTTON_A:
			if h.regions.has(highlight): press(h,highlight)
			elif query:
				if visible_rows: choose(h,"POI"+str(first_row))
			else:
				pick(h,h.map_start)
				h.queue_redraw()
	return true

func focus_ink(h):
	if highlight and h.regions.has(highlight):
		h.draw_rect(h.regions[highlight].grow(2.),Glass.GOLD,false,3.,true)
	elif crosshair and not query:
		var mid:Vector2=h.map_start
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			h.draw_line(mid+dir*5.,mid+dir*17.,Folio.INK,5.,true)
			h.draw_line(mid+dir*5.,mid+dir*17.,Glass.PEARL,2.,true)

func cancel_focus():
	if search and search.has_focus(): search.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): DisplayServer.virtual_keyboard_hide()

func cancel_motion():
	pan=Vector2.ZERO
	orbit_axis=Vector2.ZERO
	highlight=""
	crosshair=false
	if zoom_tween:
		zoom_tween.kill()
		zoom_tween=null
	fingers.clear()
	moved=true
	moved_px=0.

func dismiss():
	cancel_motion()
	cancel_focus()

func shift() -> Vector2:
	return Vector2.ZERO if wide else Basin.xz(Basin.SHIFT[city])

func position(h) -> Vector2:
	return h.map_center+shift()

# Snapshot-independent inverse of the atlas orthographic projection. Draw may
# be one frame behind a pair of iOS events, so never read stale camera rays.
func unproject(h,p:Vector2) -> Vector2:
	var mid:=position(h)
	var u:Vector2=(p-h.map_rect.get_center())*(2.*h.map_range/maxf(1.,h.map_rect.size.y))
	var tilt:=PI*.5 if board.flat else deg_to_rad(board.pitch)
	var plan:=Vector2(u.x,u.y/sin(tilt)).rotated(-board.yaw)
	var q:=mid+plan
	if wide and not board.flat:
		var axis:=Vector2.DOWN.rotated(-board.yaw)*Board.exaggeration(h.map_range)/tan(tilt)
		var elevation:=Board.datum(mid,h.map_range)
		for i in 5:
			var next:=mid+plan+axis*(Board.surface(q)-elevation)
			if next.distance_squared_to(q)<.000025: return next
			q=next
	return q

func anchor(h,a:Vector2,b:Vector2,scale:float,angle:float):
	fitting=false
	var point:=unproject(h,a)
	h.map_range=clampf(h.map_range*scale,14.,9500.)
	board.yaw=wrapf(board.yaw+angle,-PI,PI)
	for i in 3:
		var correction:=point-unproject(h,b)
		h.map_center+=correction
		limit(h)
		if correction.length_squared()<.000025: break

func zoom_at(h,at:Vector2,scale:float):
	cancel_motion()
	anchor(h,at,at,scale,0.)
	h.queue_redraw()

func keyboard(h,e:InputEventKey) -> bool:
	if not e.pressed: return false
	if search.has_focus():
		if e.keycode==KEY_ESCAPE:
			choose(h,"FIND")
			return true
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER] and visible_rows:
			choose(h,"POI"+str(first_row))
			return true
		return false
	match e.keycode:
		KEY_V: choose(h,"LAST")
		KEY_TAB: cycle(h,-1 if e.shift_pressed else 1)
		KEY_F: choose(h,"FIND")
		KEY_HOME: choose(h,"HOME" if current>=0 else "FIT")
		KEY_N: choose(h,"NORTH")
		KEY_0,KEY_KP_0: choose(h,"FIT")
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: choose(h,"IN")
		KEY_MINUS,KEY_KP_SUBTRACT: choose(h,"OUT")
		KEY_T: choose(h,"TOP")
		KEY_R: choose(h,"ROT")
		KEY_DELETE,KEY_BACKSPACE:
			if current>=0: choose(h,"CLEAR")
		KEY_ENTER,KEY_KP_ENTER:
			if h.regions.has(highlight): press(h,highlight)
			elif crosshair:
				pick(h,h.map_start)
				h.queue_redraw()
			elif current>=0 and selected: choose(h,"GO")
		KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
			cancel_motion()
			crosshair=true
			var v:=Vector2(int(e.keycode==KEY_RIGHT)-int(e.keycode==KEY_LEFT),int(e.keycode==KEY_DOWN)-int(e.keycode==KEY_UP))
			anchor(h,h.map_start,h.map_start-v*67.,1.,0.)
			h.queue_redraw()
		_: return false
	return true

func orbit(h,event):
	if not fingers.is_empty(): return
	fitting=false
	board.yaw=wrapf(board.yaw+event.relative.x*.008,-PI,PI)
	if not Options.values.calm and not board.flat: board.pitch=clampf(board.pitch-event.relative.y*.2,43.,84.)
	h.queue_redraw()

func fit(h):
	wide=true
	fitting=true
	fit_pose.clear()
	h.map_center=Basin.WORLD.get_center()
	var aspect:float=(h.safe.size.x-clampf(h.safe.size.x*.25,255,340)-16.)/maxf(1.,h.safe.size.y-46.)
	board.yaw=0. if board.flat or aspect<1.39 else .32
	board.pitch=39.
	h.map_range=Basin.WORLD.size.y*.52/clampf(aspect,.66,1.)
	chosen_city=-1
	selected=[]
	world_pick=Vector2.INF
	query=false

func ink_height(q:Vector2) -> float:
	if not elevations.has(q): elevations[q]=Board.surface(q)
	return elevations[q]

func world_line(h,c,points:PackedVector2Array,offset:Vector3,color:Color):
	if points.size()<2: return
	var prev:=Vector2.ZERO
	var area:Rect2=h.map_rect.grow(-5)
	for i in points.size():
		var q:=points[i]+Basin.xz(offset)
		var at:=board.screen(q,ink_height(q) if offset==Vector3.ZERO else offset.y)
		if i and (i==points.size()-1 or prev.distance_squared_to(at)>3.):
			c.map_line(h,area,prev,at,Folio.INK,7.)
			c.map_line(h,area,prev,at,color,3.6)
		elif i: continue
		prev=at

# Bearings live in world XZ. Project a direction with the same pitch
# and rotation as the orthographic plan (including the compass).
func direction(bearing:float) -> Vector2:
	var line:=Vector2.UP.rotated(board.yaw+bearing)
	if not board.flat: line.y*=sin(deg_to_rad(board.pitch))
	return line.normalized()

func world_marks(h,area:Rect2,c):
	if c:
		var reach=h.scene.districts.country
		var v:Vector3=reach.current()
		if c.overland.destination.is_finite():
			world_line(h,c,c.overland.world,Vector3.ZERO,Options.accent())
			if not world_pick.is_finite(): world_pick=c.overland.destination
		elif not reach.outside:
			var offset:Vector3=Basin.SHIFT[reach.frame]+Vector3.UP*maxf(0.,c.altitude)
			world_line(h,c,c.route,offset,Options.accent())
			world_line(h,c,c.gps.transfer,offset,Glass.GOLD)
			world_line(h,c,c.gps.final_walk,offset,Options.accent())
			if c.target.is_finite(): mark(h,c.target+Basin.xz(offset),"pin",Glass.GOLD,offset.y)
		var pos:=board.screen(Basin.xz(v),v.y)
		if area.grow(-13).has_point(pos):
			h.draw_circle(pos,16,Glass.INK)
			arrow(h,pos,direction(c.bearing),13,MINT)
			used.append(Rect2(pos-Vector2.ONE*17.,Vector2.ONE*34.))
	for box:Rect2 in preload("guidance.gd").exclusions(feed.closures):
		var at:=box.get_center()
		if board.window.has_point(at): mark(h,at,"close",Color("ff9777"),ink_height(at))
	if world_pick.is_finite():
		mark(h,world_pick,"pin",Glass.GOLD,ink_height(world_pick))
	for i in 4:
		var centre:Vector2=Basin.CITY[i].get_center()
		if h.map_range>2200.:
			Folio.tab(h,self,i,board.screen(centre,Basin.SHIFT[i].y))
		elif h.map_range>420.:
			label(h,G.TITLES[i],centre,Basin.SHIFT[i].y,true,i)
		if layer==0 and h.map_range<3500. and Basin.CITY[i].intersects(board.window):
			for item in G.poi(i):
				if item[2]=="district": label(h,item[0],item[1]+Basin.xz(Basin.SHIFT[i]),item[3]+Basin.SHIFT[i].y,false,i,item)
	for i in Basin.tracks.size():
		var pt:=landmark(i)
		if layer==2: continue
		if h.map_range<3900. or i in [0,1,2,3] or layer==1:
			var title:String=Basin.data.get_meta("network")[i][0]
			var caption:=title if h.map_range<3000. else title.get_slice(" · ",0)
			label(h,caption,Basin.xz(pt),pt.y,false,5,[title,Basin.xz(pt),"train" if i>=11 else "road",0])

static func landmark(i:int) -> Vector3:
	var route:=Basin.tracks[i]
	return route[route.size()/2] if i<5 or i>=11 else route[-1]


func change_scale(h,factor:float):
	fitting=false
	if zoom_tween: zoom_tween.kill()
	var initial:float=h.map_range
	if preload("options.gd").values.calm:
		h.map_range*=factor
		limit(h)
		return
	zoom_tween=h.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	zoom_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	zoom_tween.tween_method(func(t:float):
		h.map_range=t
		limit(h)
		h.queue_redraw(),initial,initial*factor,.2)


const COVER_KEY:=&"_nw_atlas_cover"
var covered:WeakRef

func cover(view:Viewport):
	if covered!=null or not is_instance_valid(view): return
	var state:Dictionary=view.get_meta(COVER_KEY,{})
	if state.is_empty(): state={"users":0,"prior":view.disable_3d}
	state.users+=1
	view.set_meta(COVER_KEY,state)
	view.disable_3d=true
	covered=weakref(view)

func uncover():
	if covered==null: return
	var view:Viewport=covered.get_ref()
	covered=null
	if not is_instance_valid(view) or not view.has_meta(COVER_KEY): return
	var state:Dictionary=view.get_meta(COVER_KEY)
	state.users-=1
	if state.users<=0:
		view.disable_3d=bool(state.prior)
		view.remove_meta(COVER_KEY)
	else: view.set_meta(COVER_KEY,state)

func start(h,preview:=false):
	feed=h.feed if preview else h.hub.feed
	current=-1 if preview else G.family(h.chart.region)
	city=maxi(0,current)
	if not preview: method=4 if h.scene.districts.country.driving() else h.chart.gps.method
	board=Board.new()
	h.add_child(board)
	cover(h.get_viewport())
	board.tree_exiting.connect(uncover,CONNECT_ONE_SHOT)
	board.name="AtlasRelief"
	board.flat=bool(preload("options.gd").values.calm)
	var S=preload("session.gd")
	path=preload("address.gd").file(S.slot(S.active) if preview else h.scene.save_slot)
	history.load(path)
	if not preview: read_view()
	search=LineEdit.new()
	search.theme=preload("theme/graphite.gd").make(Options.values.contrast,Options.values.text_scale)
	search.placeholder_text=Glass.Words.ui("Место или X Z")
	search.visible=false
	search.add_theme_font_size_override("font_size",21)
	h.add_child(search)
	search.text_changed.connect(func(_s): page=0; h.queue_redraw())
	Basin.prepare()
	fit(h)
	if preview:
		collect_locks(null)
		return
	if city==3: deck = 64 if h.chart.altitude>50 else (32 if h.chart.altitude>25 else 0)
	collect_locks(h)
	for i in h.scene.structure.sections.size():
		if not h.scene.structure.nodes[h.scene.structure.sections[i]].visible: board.section_mask|=1<<i

func places(f:=-1) -> Array:
	if f<0: f=city
	if feed.places.is_empty(): return G.poi(f)
	var result:=G.poi(f).duplicate()
	for row in feed.places:
		if row[4]==f: result.push_front(row.slice(0,4))
	return result

func collect_locks(h):
	var night=h.scene.districts.night_city if h else null
	var progress:Dictionary=h.scene.world.progress if h else {}
	var seals:=int(progress.get(G.N.KEY,0))
	var bits:=int(progress.get(G.Guild.KEY,0))
	board.roof_open=night.tower.roof_open() if night and night.tower else seals==4 and (int(progress.get(G.Tower.KEY,0))&7)==7
	locks.clear()
	for i in 3:
		var open:bool=night.bridges[i].collision_layer!=0 if night else seals>i
		if not open: locks.append(Vector2(16000+100*i,-8))
		if i==2: break
		var pair:=3<<i
		open=night.streets.bridges[i].collision_layer!=0 if night else seals>i and (bits&pair)==pair
		if not open: locks.append(Vector2(16050+100*i,70))

func dispose():
	uncover()
	save_view(board.get_parent())
	dismiss()
	board.queue_free()
	search.queue_free()

func overview(h):
	fitting=false
	wide=false
	var box: Rect2=G.LIMIT[city]
	h.map_center=box.get_center()
	h.map_range=maxf(box.size.y,box.size.x*h.map_rect.size.y/maxf(1.,h.map_rect.size.x))*.59
	board.yaw=0.
	board.pitch=67.
	base_radius=h.map_range

func limit(h):
	# Never clamp to the local streets before converting back to world.
	var q:=position(h)
	var index:=Basin.inside(q)
	if wide:
		if index>=0 and h.map_range<=168. and Basin.margin(q,index)<-10.:
			city=index
			wide=false
			base_radius=0.
			h.map_center=q-shift()
			deck=selected[3] if selected and chosen_city==city and city==3 else -1
	elif index!=city or h.map_range>maxf(184.,base_radius*1.01):
		wide=true
		h.map_center=q
		base_radius=0.
	if wide:
		h.map_center=h.map_center.clamp(Basin.WORLD.position,Basin.WORLD.end)
	h.map_range=clampf(h.map_range,14.,9500.)

func draw(h):
	var rect: Rect2=h.safe
	var q:=rect.position
	var x:=rect.end.x
	var side:=clampf(rect.size.x*.25,255,340)
	var w:=rect.size.x-side-16
	h.draw_rect(Rect2(Vector2.ZERO,h.size),Folio.INK)
	var area:=Rect2(q,Vector2(w,rect.size.y-46))
	var pose:=[area.size,board.flat,board.pitch,board.yaw]
	if fitting and wide and pose!=fit_pose:
		fit_pose=pose
		var aspect:=area.size.x/area.size.y
		var extent:=absf(sin(board.yaw))+absf(cos(board.yaw))
		var vertical:=1. if board.flat else sin(deg_to_rad(board.pitch))
		h.map_range=minf(9500.,Basin.WORLD.size.y*.52*maxf(1.,extent*maxf(vertical,1./aspect)))
	h.map_rect=area
	h.map_start=area.get_center()
	h.map_ppm=area.size.y/(2*h.map_range)
	board.show_area(5 if wide else city,area,h.map_center,h.map_range,-1 if wide else deck,locks)
	h.draw_texture_rect(board.get_texture(),area,false)
	used.clear()
	query_hits.clear()
	for i in 2:
		var zone:=Rect2(q+Vector2(13,area.size.y-141+66*i),Vector2(60,60))
		var key:="IN" if i==0 else "OUT"
		Folio.action(h,key,zone,"+" if i==0 else "−")
		used.append(zone)
		query_hits.append([zone,key])
	var home:=Rect2(q+Vector2(6,5),Vector2(74,74))
	h.regions.NORTH=home
	query_hits.append([home,"NORTH"])

	var accent:=preload("options.gd").accent()
	var rose:=area.position+Vector2(40,42)
	used.append(Rect2(rose-Vector2(38,38),Vector2(76,76)))
	h.draw_circle(rose,30,Glass.INK)
	var north:=direction(0.)
	arrow(h,rose,north,14.,Glass.PEARL)
	Glass.text(h,rose+24.*north-Vector2(8,0),"С",16,14,Glass.GOLD,true)
	var layer_box:=Rect2(area.end-Vector2(190,63),Vector2(182,56))
	Folio.action(h,"LAYER",layer_box,["Слои  ·  Все","Транспорт","Районы"][layer]+"  ›",layer!=0)
	used.append(layer_box.grow(7))
	var active: bool=not wide and city==current
	var c=h.chart if current>=0 else null
	if wide: world_marks(h,area,c)
	else:
		if active:
			var on_deck: bool=deck<0 or absf(c.altitude-deck)<6.
			if on_deck:
				for i in range(1,c.gps.final_walk.size()):
					var a:=board.screen(c.gps.final_walk[i-1])
					var b:=board.screen(c.gps.final_walk[i])
					if a.is_finite() and b.is_finite(): c.map_line(h,area.grow(-4),a,b,accent.darkened(.28),4.)
				for i in range(1,c.gps.transfer.size()):
					var a:=board.screen(c.gps.transfer[i-1])
					var b:=board.screen(c.gps.transfer[i])
					if a.is_finite() and b.is_finite(): c.map_line(h,area.grow(-4),a,b,Glass.GOLD,4.)
				for i in range(1,c.route.size()):
					var a:=board.screen(c.route[i-1],board.focus_y)
					var b:=board.screen(c.route[i],board.focus_y)
					if a.is_finite() and b.is_finite():
						c.map_line(h,area.grow(-5),a,b,Color("102e3f"),8.)
						c.map_line(h,area.grow(-5),a,b,accent,4.)
						# A chevron makes direction legible without relying on colour.
						if a.distance_squared_to(b)>11000.:
							var mid:=a.lerp(b,.54)
							if area.grow(-16).has_point(mid): arrow(h,mid,a.direction_to(b),7.,Glass.PEARL)
				var p:=board.screen(c.eye,board.focus_y)
				if area.grow(-19).has_point(p):
					h.draw_circle(p,18,Glass.INK)
					arrow(h,p,direction(c.bearing),14,MINT)
					used.append(Rect2(p-Vector2(19,19),Vector2(38,38)))
			if not on_deck and c.pin.is_finite() and c.gps.floor_y==deck:
				mark(h,c.pin,"pin",Glass.GOLD)
			if c.target.is_finite() and on_deck:
				if city==3 and c.pin.is_finite() and c.gps.floor_y!=roundi(board.focus_y) and not c.route.is_empty():
					mark(h,c.route[-1],"pin",Glass.GOLD)
				elif city!=3 or deck<0 or c.gps.floor_y==deck or not c.pin.is_finite():
					mark(h,c.target,"pin",Glass.GOLD)
		elif c and c.overland.destination.is_finite() and deck<=0:
			var road:PackedVector2Array=c.overland.world
			var delta:=shift()
			for j in range(1,road.size()):
				var a:=board.screen(road[j-1]-delta)
				var b:=board.screen(road[j]-delta)
				c.map_line(h,area.grow(-4),a,b,Folio.INK,7.)
				c.map_line(h,area.grow(-4),a,b,accent,3.6)
			mark(h,c.overland.destination-delta,"pin",Glass.GOLD)
		if city==3 and deck in [0,32]:
			mark(h,Vector2(16146,21.5),"expand" if not locks.has(Vector2(16000,-8)) else "close",Glass.GOLD)
		if city==3 and deck==64 and not board.roof_open:
			mark(h,Vector2(16150,21.5),"close",Color("ff9777"))
		if city==3 and deck<=0:
			for p in locks: mark(h,p,"close",Color("ff9777"))
		if selected and chosen_city==city and (deck<0 or selected[3]==deck) and (not active or selected[1]!=c.target): mark(h,selected[1],"pin",accent)
		for item in places():
			if item[2]=="gallery" and h.map_range>180: continue
			if deck>=0 and item[3]!=deck: continue
			if layer==2 and item[2]!="district": continue
			if layer==1 and item[2] not in ["train","ferry","lift","road"]: continue
			if city==3 and item[3]==64 and not board.roof_open: continue
			if layer!=1 and item[2]!="district" and h.map_range>550: continue
			label(h,item[0],item[1],item[3],item[2]=="district",city,item)
		if active and layer==0 and h.map_range<105:
			for key in c.marks: label(h,key,c.marks[key],board.focus_y,false)
		if active:
			for box:Rect2 in feed.closures: mark(h,box.get_center(),"close",Color("ff9777"))
	Folio.keyline(h,area,h.map_ppm,-1 if wide else city)
	var rail:=Rect2(x-side,q.y,side,rect.size.y)
	var head:=rail.position
	Glass.text(h,head+Vector2(5,28),"АТЛАС",side-142,26,Glass.PEARL)
	Folio.action(h,"CLOSE",Rect2(x-138,q.y,138,56),"Назад")
	Folio.action(h,"FIND",Rect2(head+Vector2(0,64),Vector2(side,57)),"К карте" if query else "Найти место",query)
	rail.position.y+=132
	rail.size.y-=132
	if query:
		results(h,rail)
		focus_ink(h)
		return
	var title:String="Четыре города" if wide else G.TITLES[city]
	if c and c.goal_name and (wide or active): title=c.goal_name
	if selected:
		title=selected[0]
		if chosen_city==3 and selected[2]=="pin": title+=" · "+deck_name(selected[3])
	elif not wide and city==3 and deck>=0: title=G.TITLES[3]+"  ·  "+deck_name(deck)
	Glass.text(h,rail.position+Vector2(4,18),title,side-8,21,Glass.GOLD)
	var message: String="Выберите город на карте" if wide else "Коснитесь места"
	if c and (active or wide or c.overland.destination.is_finite()) and c.target.is_finite():
		message=c.gps.why if c.route.is_empty() else "%d м  ·  "%roundi(c.gps.metres)+(c.gps.advice if c.gps.advice else c.gps.cue)
	if city==3 and not wide and not selected and (not active or not c.pin.is_finite()):
		message="Мосты  %d / 5   ·   "%(5-locks.size())+("Венец открыт" if board.roof_open else "Венец закрыт")
	if notice and (not c or selected and blocked(h,chosen_city,selected)!="" or not c.route): message=notice
	Glass.text(h,rail.position+Vector2(4,48),message,side-8,18,Folio.AQUA)
	var rows: Array = [[["FIT","Весь мир"],["HOME","К себе"] if c else ["CENTER","Центр"]]]
	if bookmark: rows[0].append(["LAST","К виду"])
	rows.append([["TOP","3D" if board.flat else "Сверху"],["ROT","↻ 30°"],["TILT","Угол"]])
	if wide and not selected and current<0:
		rows.append([["CITY0",G.TITLES[0]],["CITY1",G.TITLES[1]]])
		rows.append([["CITY2",G.TITLES[2]],["CITY3",G.TITLES[3]]])
	if city==3 and not wide:
		rows.append([["DECK","Ярус  ·  "+deck_name(deck)+"    ›"]])
	if c and (wide or active) and current!=3 and h.scene.districts.active and not h.scene.districts.country.driving():
		rows.append([["METHOD",["Пешком","Экспресс","Паром","Монорельс","На машине"][method]+"    ›"],["CLEAR","Снять пин"]])
	elif c: rows.append([["CLEAR","Снять пин"]])
	if selected:
		var actions:=[["STAR","Убрать" if selected in saved("fav") else "Сохранить"]]
		if c:
			var ready:bool=not notice and not c.route.is_empty() and not blocked(h,chosen_city,selected)
			actions.push_front(["START","В путь"] if ready else ["GO","Маршрут"])
		rows.append(actions)
	if c and h.scene.mission.completed and not c.aboard and not h.scene.districts.country.driving():
		var actions:=[["TRAVEL","Переезд"]]
		if h.scene.districts.active and current!=3: actions.append(["GT","Вызвать GT"])
		rows.append(actions)
	if pause_entry: rows.append([["SYSTEM","Меню паузы"]])
	var height:=minf(70.,(rail.size.y-72.)/rows.size())
	for j in rows.size():
		var step:float=(side+6)/rows[j].size()
		for i in rows[j].size():
			var entry=rows[j][i]
			Folio.action(h,entry[0],Rect2(rail.position+Vector2(i*step,72+j*height),Vector2(step-6,height-6)),entry[1],entry[0] in ["GO","START","WAY"])
	if rail.size.y-72-rows.size()*height>118:
		var pos:=Vector2(rail.position.x+6,rail.end.y-102)
		h.draw_line(pos,pos+Vector2(side-10,0),Color("315364"),1.)
		Glass.text(h,pos+Vector2(0,28),"Управление",side-12,20,Glass.GOLD)
		Glass.text(h,pos+Vector2(0,58),"Сдвиг  ·  палец, мышь или стик",side-12,17,Folio.DIM)
		Glass.text(h,pos+Vector2(0,85),"Масштаб  ·  щипок, колесо, LB/RB",side-12,17,Folio.DIM)

	focus_ink(h)

static func deck_name(value:int) -> String:
	return {-1:"Все уровни",0:"Дворы",32:"Звонница",64:"Венец"}.get(value,"Дворы")


static func metres(route: PackedVector2Array) -> float:
	var distance:=0.
	for i in range(1,route.size()): distance+=route[i-1].distance_to(route[i])
	return distance

static func arrow(h,p:Vector2,d:Vector2,r:float,col:Color):
	var s:=d.orthogonal()*r*.68
	h.draw_colored_polygon(PackedVector2Array([p+r*d,p-r*d+s,p-r*d*.55,p-r*d-s]),col)

func mark(h,point: Vector2,key: String,color:Color,y:=INF):
	var p:=board.screen(point,board.focus_y if is_inf(y) else y)
	if not h.map_rect.grow(-18).has_point(p): return
	h.draw_circle(p,16,Glass.INK)
	Glass.icon(h,key,p,27,color)
	used.append(Rect2(p-Vector2(17,17),Vector2(34,34)))

func label(h,text:String,point:Vector2,y:float,major:bool,f:=-1,row:=[]):
	var p:=board.screen(point,y)
	if not h.map_rect.has_point(p): return
	p=p.round()
	text=Glass.Words.ui(text)
	var px:=20 if major else 16
	var width:=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+22
	var base:=p
	if not wide and city==3 and deck>=32:
		p.x+=(width*.5+53.)*(1. if point.x>=16150. else -1.)
	var tag:=Rect2(p-Vector2(width*.5,15),Vector2(width,30))
	if not h.map_rect.grow(-5).encloses(tag): return
	for r in used:
		if tag.intersects(r): return
	if p!=base:
		h.draw_line(base,tag.get_center(),Glass.GOLD,1.5,true)
		h.draw_circle(base,4.,Folio.INK)
		h.draw_circle(base,2.,Glass.GOLD)
	used.append(tag.grow(4))
	if f>=0:
		query_hits.append([tag.grow(4),f,row])
	var road:bool=not row.is_empty() and row[2]=="road"
	Folio.card(h,tag,Color("574329f5") if road else Color("0b1c2cdb"),7)
	if road: h.draw_line(tag.position+Vector2(6,tag.size.y),tag.end-Vector2(6,0),Glass.GOLD,1.5,true)
	Glass.text(h,p-Vector2(width*.5,0),text,width,px,Glass.GOLD if major else Glass.PEARL,true)

func saved(kind:String,f:=-1) -> Array:
	if f<0: f=chosen_city if chosen_city>=0 else city
	return history.get_value(str(f),kind,[])

func remember(kind:String):
	if not selected or chosen_city<0: return
	history.load(path)
	var entries:=saved(kind).duplicate()
	if entries.has(selected):
		entries.erase(selected)
		if kind=="recent": entries.push_front(selected)
	else: entries.push_front(selected)
	if entries.size()>32: entries.resize(32)
	history.set_value(str(chosen_city),kind,entries)
	if history.save(path)!=OK: notice="Ошибка записи"

var scopes:=[]
var first_row:=0
const LATIN:=["a","b","v","g","d","e","zh","z","i","y","k","l","m","n","o","p","r","s","t","u","f","kh","ts","ch","sh","shch","","y","","e","yu","ya"]
const ALIAS:=["morozov","aurelia avreliya","xinhai sinhaj sinhai","noctis noktis","", "corridors koridory"]
static func latin(value:String)->String:
	var result:=""
	for letter in clean(value):
		var idx:int=letter.unicode_at(0)-1072
		result+=LATIN[idx] if idx>=0 and idx<LATIN.size() else letter
	return result

static func clean(value:String) -> String:
	return value.to_lower().replace("ё","е").strip_edges()

func blocked(h,f:int,row:Array) -> String:
	if current<0: return ""
	var d=h.scene.districts
	if not d.active and f!=0: return "Сначала откройте экспедицию"
	if f<4 and not d.country.allowed(f): return "Въезд закрыт"
	if f==3:
		if row[3]==64 and not board.roof_open: return "Венец закрыт"
		if (row[2]=="lift" or row[3]==32) and locks.has(Vector2(16000,-8)): return "Подъёмник закрыт"
		if row[1].x>=16050 and locks.has(Vector2(16000,-8)): return "Нужна первая печать"
		if row[1].x>=16190 and locks.has(Vector2(16100,-8)): return "Нужна вторая печать"
		for spot in locks:
			if row[1].distance_to(spot)<3. or (row[1].x==spot.x and row[1].y<0 and spot.y<0):
				return "Проход закрыт"
	if f==1 and row[3]>30 and int(h.scene.world.progress.get("aurelia_stage",0))<1:
		return "Лифт ещё закрыт"
	return ""

func results(h,r:Rect2):
	search.position=r.position
	search.size=Vector2(r.size.x,52)
	var names:=["Все места","Транспорт","Районы","Межгород","Сохранённые","Недавние"]
	Folio.action(h,"TAB",Rect2(r.position+Vector2(0,58),Vector2(r.size.x,56)),names[tab]+"  ›")
	var rows:=maxi(1,int((r.size.y-174)/64))
	visible_rows=[]
	scopes.clear()
	var terms:=clean(search.text).replace("‑","-").split(" ",false)
	var roman:=false
	for word in terms:
		for ch in word:
			if ch>="a" and ch<="z": roman=true
	var coords:=preload("address.gd").coordinates(search.text)
	if coords and (tab==0 or tab==3 and coords[0]==5):
		visible_rows.append(coords[1])
		scopes.append(coords[0])
	var order:=[0,1,2,3,5]
	order.erase(city)
	order.push_front(city)
	for f in order:
		var array:=[]
		if tab>=4: array=saved("fav" if tab==4 else "recent",f)
		elif f==5:
			for i in Basin.tracks.size():
				var pt:=landmark(i)
				array.append([Basin.data.get_meta("network")[i][0],Basin.xz(pt),"train" if i>=11 else "road",0])
		elif tab!=3:
			array=places(f)
		for item in array:
			if not item is Array or item.size()!=4 or not item[0] is String or not item[1] is Vector2 or not item[1].is_finite(): continue
			if tab==1 and item[2] not in ["train","ferry","lift"]: continue
			if tab==2 and item[2]!="district": continue
			var title:=clean(item[0]+" "+("Межгород" if f==5 else G.TITLES[f]))
			if f==5 and tab<4:
				# Keep the colloquial names alongside the road authority names.
				title+=" "+clean(Basin.LANDMARKS[array.find(item)])
			if roman:
				title+=" "+ALIAS[f]+" "+latin(title).replace("m‑","m-").replace("r‑","r-")
			var found:=true
			for word in terms:
				if not word in title:
					found=false
					break
			if found:
				visible_rows.append(item)
				scopes.append(f)
	if visible_rows.is_empty(): Glass.text(h,r.position+Vector2(9,153),"Нет совпадений",r.size.x-18)
	page=clampi(page,0,maxi(0,ceili(float(visible_rows.size())/rows)-1))
	first_row=page*rows
	var types:={"train":"Линия","ferry":"Паром","lift":"Лифт","gate":"Врата","road":"Путь","signal":"Сигнал","district":"Район","gallery":"Галерея"}
	for j in rows:
		var i:=first_row+j
		if i>=visible_rows.size(): break
		var rect:=Rect2(r.position+Vector2(0,120+64*j),Vector2(r.size.x,59))
		h.regions["POI"+str(i)]=rect
		Folio.card(h,rect,Color("172f41"))
		var f:int=scopes[i]
		var item:Array=visible_rows[i]
		var restriction:=blocked(h,f,item)
		var group:String="Межгород" if f==5 else G.TITLES[f]
		var kind:String=deck_name(item[3]) if f==3 else types.get(item[2],"Место")
		Glass.text(h,rect.position+Vector2(13,18),item[0],r.size.x-20,19)
		Glass.text(h,rect.position+Vector2(13,42),group+"   ·   "+(restriction if restriction else kind),r.size.x-20,16,Glass.GOLD if restriction else Folio.AQUA)
	if page>0: Folio.action(h,"PREV",Rect2(r.position.x,r.end.y-52,92,52),"‹")
	if first_row+rows<visible_rows.size(): Folio.action(h,"NEXT",Rect2(r.end.x-92,r.end.y-52,92,52),"›")
	if visible_rows: Glass.text(h,Vector2(r.position.x+94,r.end.y-26),"%d / %d"%[page+1,ceili(float(visible_rows.size())/rows)],r.size.x-188,17,Folio.DIM,true)

func choose(h,key:String):
	cancel_motion()
	notice=""
	if key.begins_with("CITY"):
		city=int(key.right(1))
		deck=-1
		selected=[]
		chosen_city=-1
		query=false
		overview(h)
		page=0
	elif key.begins_with("POI"):
		var i:=int(key.substr(3))
		if i<0 or i>=visible_rows.size(): return
		fitting=false
		selected=visible_rows[i]
		chosen_city=scopes[i]
		wide=chosen_city==5
		if not wide: city=chosen_city
		base_radius=0.
		h.map_center=selected[1]
		h.map_range=244. if wide else (145. if selected[2]=="district" else 74.)
		deck=selected[3] if city==3 and not wide else -1
		query=false
		world_pick=selected[1] if wide else Vector2.INF
		navigate(h)
	else:
		match key:
			"FIT": fit(h)
			"LAYER": layer=(layer+1)%3
			"LAST": restore_view(h)
			"NORTH": board.yaw=0.
			"CENTER":
				if wide: fit(h)
				else: overview(h)
			"GT":
				if h.scene.districts.country.call_car():
					h.sync()
					h.close()
					return
				notice="Выйдите на свободную дорогу"
			"IN","OUT": change_scale(h,.65 if key=="IN" else 1.54)
			"TOP": board.flat=not board.flat
			"ROT": board.yaw+=PI/6
			"TILT":
				board.flat=false
				board.pitch=board.pitch-16 if board.pitch>=59 else 77.
			"HOME","CLEAR":
				fitting=false
				base_radius=0.
				city=current
				wide=h.scene.districts.country.outside
				h.map_center=Basin.xz(h.scene.districts.country.current()) if wide else h.chart.eye
				h.map_range=104.
				board.yaw=0.
				board.pitch=73.
				selected=[]
				chosen_city=-1
				deck=(64 if h.chart.altitude>55 else (32 if h.chart.altitude>22 else 0)) if city==3 else -1
				if key=="CLEAR":
					world_pick=Vector2.INF
					if h.chart.overland.destination.is_finite(): h.chart.overland.select(h.scene,Vector2.INF,"")
					h.chart.place_pin(h.scene,Vector2.INF)
					h.sync()
			"FIND": query=not query
			"TAB":
				tab=(tab+1)%6
				page=0
			"PREV": page-=1
			"NEXT": page+=1
			"DECK":
				deck=[0,32,64,-1][[-1,0,32,64].find(deck)]
				if deck>0:
					h.map_center=Vector2(16150,21.5)
					h.map_range=108. if deck==32 else 78.
					base_radius=0.
			"STAR": remember("fav")
			"METHOD":
				var choices:=[0,4]
				if not wide and current==2: choices=[0,1,2,4]
				if not wide and current==1: choices=[0,3,4]
				method=choices[(choices.find(method)+1)%choices.size()]
				if selected: navigate(h)
				elif h.chart.overland.destination.is_finite():
					h.chart.gps.method=method
					h.sync()
				elif h.chart.pin.is_finite():
					h.chart.gps.select(h.chart.pin,h.chart.gps.floor_y,method)
					h.chart.Address.remember(h.scene.save_slot,h.chart.pin_origin,h.chart.pin,h.chart.gps.floor_y,method)
					h.sync()
			"START": h.close(); return
			"GO": navigate(h)
	search.visible=query
	if not query: cancel_focus()
	elif key=="FIND": search.grab_focus()
	limit(h)
	h.queue_redraw()

func navigate(h):
	if current<0 or selected.is_empty() or chosen_city<0: return
	elevations.clear()
	var c=h.chart
	var target:Vector2=selected[1]
	var d=h.scene.districts
	notice=blocked(h,chosen_city,selected)
	if notice: return
	if chosen_city!=current or d.country.outside or chosen_city==5 or (method==4 and selected[3]==0 and chosen_city!=3):
		# A GT diversion can leave and re-enter the same city. Persist its
		# world endpoint through the existing country pin, not a chart offset.
		if not d.active:
			notice="Сначала откройте экспедицию"
			return
		if chosen_city!=5:
			if selected[3]>0:
				notice="Выберите ярус по прибытии"
				return
			target+=Basin.xz(Basin.SHIFT[chosen_city])
		if method not in [0,4]: method=0
		world_pick=target
		if c.pin.is_finite(): c.place_pin(h.scene,Vector2.INF)
		c.gps.method=method
		c.overland.select(h.scene,target,selected[0])
	else:
		world_pick=Vector2.INF
		if c.overland.destination.is_finite(): c.overland.select(h.scene,Vector2.INF,"")
		c.gps.select(target,int(selected[3]),method)
		c.place_pin(h.scene,target)
	h.sync()
	if c.route.is_empty(): notice=c.gps.why
	remember("recent")

func pick(h,at:Vector2):
	for tag in query_hits:
		if tag[0].has_point(at):
			if tag.size()==2: choose(h,tag[1])
			elif tag[2].is_empty(): choose(h,"CITY"+str(tag[1]))
			else:
				visible_rows=[tag[2]]
				scopes=[tag[1]]
				choose(h,"POI0")
			return
	var q:=unproject(h,at)
	if not Basin.WORLD.has_point(q): return
	query=false
	search.hide()
	notice=""
	cancel_focus()
	var f:=Basin.inside(q) if wide else city
	var p:=q
	if f>=0:
		p-=Basin.xz(Basin.SHIFT[f])
		if not G.LIMIT[f].has_point(p):
			if not wide: return
			p=q
			f=-1
	chosen_city=5 if f<0 else f
	selected=["%d  /  %d"%[p.x,p.y],p,"pin",maxi(0,deck) if not wide and city==3 else 0]
	world_pick=q if wide else Vector2.INF
	if current>=0: navigate(h)
	if wide and (current<0 or notice): world_pick=q

func handle(h,event) -> bool:
	if event is InputEventScreenTouch:
		if event.canceled:
			if not fingers.has(event.index): return false
			cancel_motion()
		elif event.pressed:
			if not h.map_rect.has_point(event.position): return false
			if fingers.is_empty():
				cancel_motion()
				cancel_focus()
				origin=event.position
				moved=false
			else: moved=true
			fingers[event.index]=event.position
		elif fingers.has(event.index):
			fingers.erase(event.index)
			if fingers.is_empty() and not moved and origin.distance_to(event.position)<12. and h.map_rect.has_point(event.position):
				pick(h,event.position)
		else: return false
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var prev:Vector2=fingers[event.index]
		var next:Vector2=prev+event.relative
		moved_px+=event.relative.length()
		moved=moved or moved_px>10.
		if fingers.size()==1:
			anchor(h,prev,next,1.,0.)
		elif fingers.size()==2:
			var other:Vector2=fingers[fingers.keys()[1] if fingers.keys()[0]==event.index else fingers.keys()[0]]
			var d:=prev.distance_to(other)
			var e:=next.distance_to(other)
			var turn:float=(prev-other).angle_to(next-other) if minf(d,e)>44. and not Options.values.calm else 0.
			anchor(h,(prev+other)*.5,(next+other)*.5,maxf(40.,d)/maxf(40.,e),turn)
		fingers[event.index]=next
	else: return false
	h.queue_redraw()
	return true
