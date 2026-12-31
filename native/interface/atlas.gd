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
var chrome_zones: Array[Rect2]=[]
var details:=true
var event_sheet:=false
var panel_page:=0
static var atlas_styles:={}
const FRAME:=Color("a8b8bf57")
const PANEL:=Color("152128ee")
const PALE:=Color("e8eff1")
const DIM:=Color("bac6ca")
const PORTAL:=Color("91d7ff")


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
	# Frame the playable settlements and their actual connecting routes,
	# not the square extent of the source height field.
	h.map_center=Vector2(1080,4730)
	board.yaw=0. if board.flat else .21
	board.pitch=34.
	h.map_range=3710.
	chosen_city=-1
	selected=[]
	world_pick=Vector2.INF
	query=false

func ink_height(q:Vector2) -> float:
	if not elevations.has(q): elevations[q]=Board.surface(q)
	return elevations[q]

func ribbon(h,c,area:Rect2,a:Vector2,b:Vector2,color:Color,travel:float) -> float:
	var d:=a.distance_to(b)
	if d<.1 or not is_finite(d): return travel
	# Bound the dash loop to the visible piece even for a long, distant
	# world segment at street-scale zoom. Phase stays continuous offscreen.
	var delta:=b-a
	var lo:=0.
	var hi:=1.
	for axis in 2:
		if absf(delta[axis])<.0001:
			if a[axis]<area.position[axis] or a[axis]>area.end[axis]: return travel+d
			continue
		var start:float=(area.position[axis]-a[axis])/delta[axis]
		var finish:float=(area.end[axis]-a[axis])/delta[axis]
		lo=maxf(lo,minf(start,finish))
		hi=minf(hi,maxf(start,finish))
		if lo>hi: return travel+d
	c.map_line(h,area,a,b,Color("23303eef"),7.)
	c.map_line(h,area,a,b,color.darkened(.19),3.6)
	var left:=lo*d
	var right:=hi*d
	var cursor:=left-fposmod(travel+left,15.)
	while cursor<right:
		var start:=maxf(left,cursor)
		var finish:=minf(right,cursor+8.)
		if finish>start:
			c.map_line(h,area,a.lerp(b,start/d),a.lerp(b,finish/d),Color("fff0bb"),2.7)
		cursor+=15.
	return travel+d

func world_line(h,c,points:PackedVector2Array,offset:Vector3,color:Color):
	if points.size()<2: return
	var prev:=Vector2.ZERO
	var travel:=0.
	var area:Rect2=h.map_rect.grow(-5)
	for i in points.size():
		var q:=points[i]+Basin.xz(offset)
		var at:=board.screen(q,ink_height(q) if offset==Vector3.ZERO else offset.y)
		if i and (i==points.size()-1 or prev.distance_squared_to(at)>3.):
			travel=ribbon(h,c,area,prev,at,color,travel)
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
		if h.map_range>420.:
			city_caption(h,i,board.screen(centre,Basin.SHIFT[i].y))
		if h.map_range<2200. and i==3 and layer!=1:
			for row in places(i):
				if row[2]=="gate":
					mark(h,row[1]+Basin.xz(Basin.SHIFT[i]),"gate",PORTAL,row[3]+Basin.SHIFT[i].y)
		if layer==0 and (h.map_range<3500. or (i==0 and h.map_range<4950.)) and Basin.CITY[i].intersects(board.window):
			for item in G.poi(i):
				var annotated:bool=item[2]=="district"
				if h.map_range>=3500.:
					annotated=item[0]=="Северная 12" or (item[2]=="district" and (item[1]==Vector2(G.P.CENTERS[3])*100. or item[1]==Vector2(G.P.CENTERS[4])*100.))
				if annotated: label(h,item[0],item[1]+Basin.xz(Basin.SHIFT[i]),item[3]+Basin.SHIFT[i].y,false,i,item)
	if layer!=2 and layer!=1:
		for i in [8,6,7,5]:
			var pt:=landmark(i)
			if i==5: mark(h,Basin.xz(pt),"gate",PORTAL,pt.y)
			landmark_caption(h,i,pt)
	for i in Basin.tracks.size():
		var pt:=landmark(i)
		if layer==2 or i in [5,6,7,8] and layer!=1: continue
		if h.map_range<2500. or i in [0,1,2] or layer==1:
			var title:String=Basin.data.get_meta("network")[i][0]
			var caption:=title if h.map_range<2300. else title.get_slice(" · ",0)
			label(h,caption,Basin.xz(pt),pt.y,false,5,[title,Basin.xz(pt),"train" if i>=11 else ("road" if i<6 else "place"),0])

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
	# Present volumes, not a cadastral sheet. Flat/accessibility mode stays
	# north-up; the invertible map camera still owns all touch picking.
	board.yaw=0. if board.flat else [.16,.28,-.19,-.28][city]
	board.pitch=67. if board.flat else [52.,53.,52.,48.][city]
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

func pane(h,r:Rect2,fill:=PANEL,edge:=FRAME,radius:=12,line:=1):
	var key:=[fill,edge,radius,line]
	if not atlas_styles.has(key):
		var style:=StyleBoxFlat.new()
		style.bg_color=fill
		style.border_color=edge
		style.set_corner_radius_all(radius)
		style.set_border_width_all(line)
		style.corner_detail=8
		atlas_styles[key]=style
	h.draw_style_box(atlas_styles[key],r)

func rose(h,p:Vector2,r:float,north:=Vector2.UP):
	h.draw_arc(p,r*.69,0.,TAU,40,Color("a28d66"),1.2,true)
	for i in 4:
		var axis:=north.rotated(i*PI*.5)
		var across:=axis.orthogonal()*r*.20
		h.draw_colored_polygon(PackedVector2Array([p+axis*r,p+across,p,p-across]),Glass.GOLD.darkened(.26 if i%2 else .02))
	h.draw_circle(p,3.1,PALE,true,-1.,true)

func gateway(h,p:Vector2,r:float,col:=PORTAL):
	for i in [0.,.42]:
		var k:float=r*(1.-i*.52)
		var base:=p+Vector2(0,k*.21)
		h.draw_arc(base,k,PI,TAU,20,col,2.1,true)
		for hand in [-1.,1.]:
			var at:=base+Vector2(hand*k,0)
			h.draw_line(at,at+Vector2(0,k*.86),col,2.1,true)

func city_icon(h,p:Vector2,index:int,tint:Color):
	var heights:Array=[12.,21.,15.] if index==0 else ([14.,26.,19.] if index==1 else ([12.,20.,12.] if index==2 else [17.,27.,18.]))
	for j in 3:
		var height:float=heights[j]
		var x:=p.x+(j-1)*8.-3.5
		var y:=p.y+11.-height
		h.draw_rect(Rect2(x,y,7,height),tint,false,1.2)
		for k in int(height/5.):
			h.draw_rect(Rect2(x+2.5,y+2.5+k*5.,2.,2.),tint)
		if index>=2:
			h.draw_polyline(PackedVector2Array([Vector2(x-2,y),Vector2(x+3.5,y-5.),Vector2(x+9,y)]),tint,1.2,true)

func button(h,key:String,r:Rect2,value:String,active:=false,icon:=""):
	h.regions[key]=r
	var color:=Color("151a1d") if active else PALE
	pane(h,r,Glass.GOLD if active else Color("34434edf"),Glass.GOLD if active else FRAME,9)
	var center:=r.get_center()
	if icon=="search":
		var q:=(Vector2(r.position.x+20,center.y) if value!="" else center)+Vector2(-2,-3)
		h.draw_arc(q,8.5,0.,TAU,24,color,1.9,true)
		h.draw_line(q+Vector2(6,6),q+Vector2(13,13),color,1.9,true)
	elif icon=="center":
		h.draw_arc(center,7.5,0.,TAU,24,color,1.8,true)
		for i in 4:
			var dir:=Vector2.from_angle(i*PI*.5)
			h.draw_line(center+dir*9.,center+dir*13.,color,1.7,true)
	elif icon=="grid":
		for x in [-7.,0.,7.]:
			for y in [-7.,0.,7.]: h.draw_circle(center+Vector2(x,y),1.6,color)
	elif icon=="layers":
		for y in [-6.,0.,6.]:
			var q:=center+Vector2(0,y)
			h.draw_polyline(PackedVector2Array([q+Vector2(-11,-3),q+Vector2(0,3),q+Vector2(11,-3)]),color,1.8,true)
	elif icon!="":
		Glass.icon(h,icon,Vector2(r.position.x+22,center.y),23,color)
	if value!="":
		var pad:=36. if icon!="" else 5.
		Glass.text(h,Vector2(r.position.x+pad,center.y),value,r.size.x-pad-5.,21 if r.size.x<56 else 18,color,true)

func city_caption(h,index:int,p:Vector2):
	var title:String=G.TITLES[index].to_upper()
	var width:float=ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+24
	for dy in [-26.,15.,55.,-62.]:
		var r:=Rect2(p+Vector2(-width*.5,dy),Vector2(width,36))
		if not h.map_rect.grow(-8).encloses(r): continue
		if used.any(func(box): return r.intersects(box)): continue
		pane(h,r,Color("17232eb5"),Color.TRANSPARENT,6)
		Glass.text(h,r.position+Vector2(0,18),title,width,25,PALE,true)
		query_hits.append([r.grow(3),"CITY"+str(index)])
		used.append(r.grow(6))
		break

func landmark_caption(h,index:int,pt:Vector3):
	var p:=board.screen(Basin.xz(pt),pt.y)
	if not h.map_rect.grow(-6).has_point(p): return
	var caption:String=Basin.LANDMARKS[index]
	var width:float=ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+24.
	var offsets:=[Vector2(17,-42),Vector2(-width-17,-27),Vector2(14,20),Vector2(-width-14,20),Vector2(-width*.5,-55),Vector2(-width*.5,27),Vector2(-width-50,-64)]
	for delta:Vector2 in offsets:
		var tag:=Rect2(p+delta,Vector2(width,29))
		if not h.map_rect.grow(-5).encloses(tag): continue
		if used.any(func(box):return box.intersects(tag)): continue
		h.draw_line(p,tag.get_center(),Color("c2d1db9d"),1.4,true)
		h.draw_circle(p,3.5,Glass.GOLD,true,-1.,true)
		pane(h,tag,Color("13242dbd"),Color.TRANSPARENT,6)
		Glass.text(h,tag.position+Vector2(0,14.5),caption,width,17,PALE,true)
		query_hits.append([tag,"LOC"+str(index)])
		used.append(tag.grow(4))
		return

func scale_bar(h,r:Rect2,ppm:float):
	pane(h,r,Color("182733dc"))
	var step:=pow(10.,floorf(log((r.size.x-32.)/ppm)/log(10.)))
	if step*ppm<.17*r.size.x: step*=5.
	elif step*ppm<.28*r.size.x: step*=2.
	var length:=step*ppm
	var mid:=r.get_center()
	var p:=Vector2(mid.x-length*.5,r.end.y-13.)
	h.draw_line(p,p+Vector2(length,0),DIM,1.4,true)
	for i in 3:
		var at:=p+Vector2(length*i*.5,0)
		h.draw_line(at-Vector2(0,5),at+Vector2(0,1),DIM,1.2,true)
		var value:=step*i*.5
		var copy:="0" if i==0 else ("%.1f км"% (value/1000.) if value>=1000. and not is_equal_approx(fmod(value,1000.),0.) else ("%d км"%roundi(value/1000.) if value>=1000. else "%d м"%roundi(value)))
		Glass.text(h,at-Vector2(38,18),copy,76,15,DIM,true)

func distance_text(value:float) -> String:
	if not is_finite(value): return ""
	if value>=1000.: return "%.1f км"%(value*.001)
	return "%d м"%roundi(value)

func travel_allowed(h,c) -> bool:
	return c!=null and h.scene.mission.completed and not c.aboard and not h.scene.districts.country.driving()

func selected_world(h,c) -> Vector2:
	if selected and chosen_city>=0:
		return selected[1] if chosen_city==5 else selected[1]+Basin.xz(Basin.SHIFT[chosen_city])
	if c:
		if c.overland.destination.is_finite(): return c.overland.destination
		if c.target.is_finite(): return c.target+Basin.xz(Basin.SHIFT[current])
	return Vector2.INF

func location_art(h,r:Rect2,target:Vector2):
	# Crop an already-drawn atlas texture, not a fabricated photo or a
	# second rendering viewport. This remains bounded by the current view.
	if not target.is_finite(): return
	var point:=board.screen(target-shift(),ink_height(target) if wide else (float(deck) if deck>=0 else 0.))
	if not h.map_rect.has_point(point): return
	var size:=Vector2(board.size)
	var px:Vector2=(point-h.map_rect.position)/h.map_rect.size*size
	var crop:=Vector2(r.size.x,r.size.y)*minf(1.,size.y/maxf(1.,r.size.y*2.))
	var region:=Rect2((px-crop*.5).clamp(Vector2.ZERO,(size-crop).max(Vector2.ZERO)),crop)
	h.draw_texture_rect_region(board.get_texture(),r,region)
	h.draw_rect(r,Color("9db3bc55"),false,1.,true)
	h.draw_rect(Rect2(r.position.x,r.end.y-24.,r.size.x,24.),Color("131e28de"))
	Glass.text(h,Vector2(r.position.x+9.,r.end.y-12.),"Участок карты",r.size.x-18.,16,DIM)

func atlas_detail(h,box:Rect2,c,active:bool):
	pane(h,box,PANEL,FRAME,12)
	var origin:=box.position
	var w:=box.size.x
	var title:String=selected[0] if selected else (c.goal_name if c and c.goal_name else G.TITLES[city])
	var copy:="ВЫБРАННАЯ ТОЧКА" if selected else ("ТЕКУЩАЯ ЦЕЛЬ" if c else "ОБЗОР")
	Glass.text(h,origin+Vector2(14,23),copy,w-66,16,Glass.GOLD)
	button(h,"DETAIL",Rect2(box.end.x-38,origin.y+7,31,32),"×")
	var target:=selected_world(h,c)
	var image_h:=clampf(box.size.y-253.,0.,105.)
	var picture:Vector2=target if target.is_finite() else Basin.CITY[city].get_center()
	var content_y:=53.
	if image_h>=62. and picture.is_finite() and h.map_rect.has_point(board.screen(picture-shift(),ink_height(picture) if wide else 0.)):
		location_art(h,Rect2(origin+Vector2(12,46),Vector2(w-24,image_h)),picture)
		content_y+=image_h+5.
	var first:=""
	var second:=""
	for word in title.split(" "):
		if second!="" or ThemeDB.fallback_font.get_string_size(first+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x>w-29.:
			second+=(" " if second!="" else "")+word
		else: first+=(" " if first!="" else "")+word
	Glass.text(h,origin+Vector2(14,content_y),first,w-28,21,PALE)
	if second!="":
		Glass.text(h,origin+Vector2(14,content_y+24.),second,w-28,18,PALE)
		content_y+=24.
	var message:="Выберите место на карте"
	var metres_label:=""
	if c:
		if c.overland.destination.is_finite() and target.is_equal_approx(c.overland.destination):
			if c.overland.world.size()>1: metres_label=distance_text(metres(c.overland.world))+" · по маршруту"
		elif c.target.is_finite() and target.is_equal_approx(c.target+Basin.xz(Basin.SHIFT[current])) and c.route.size()>1:
			metres_label=distance_text(c.gps.metres)+" · по маршруту"
		if metres_label=="" and target.is_finite():
			metres_label=distance_text(Basin.xz(h.scene.districts.country.current()).distance_to(target))+" · по прямой"
		if (c.route.size()>1 or c.overland.world.size()>1) and notice=="": message="Маршрут построен"
		elif c.gps.why: message=c.gps.why
		if city==3 and not wide and not selected and (not active or not c.pin.is_finite()): message="Мосты  %d / 5"% (5-locks.size())
	elif selected: message=G.TITLES[chosen_city] if chosen_city in [0,1,2,3] else "Межгород"
	if notice: message=notice
	if metres_label!="":
		Glass.icon(h,"pin",origin+Vector2(24,content_y+29),18,Glass.GOLD)
		Glass.text(h,origin+Vector2(39,content_y+29),metres_label,w-52,17,Glass.GOLD)
		content_y+=27.
	Glass.text(h,origin+Vector2(14,content_y+29.),message,w-28,17,Glass.GOLD if notice else DIM)
	var y:=box.end.y-89.
	h.draw_line(Vector2(origin.x+12,y-8),Vector2(box.end.x-12,y-8),FRAME,1.,true)
	if selected:
		button(h,"STAR",Rect2(origin.x+12,y,w-24,36),"Убрать из сохранённых" if selected in saved("fav") else "Сохранить место",false,"pin")
	elif c and travel_allowed(h,c):
		button(h,"MAP_TRANSIT",Rect2(origin.x+12,y,w-24,36),"Направления")
	elif c and h.scene.districts.active:
		Glass.text(h,origin+Vector2(12,y+18.),"Способ пути: "+["Пешком","Экспресс","Паром","Монорельс","На машине"][method],w-24,16,DIM)
	elif not c:
		if not h.field and h.root_page!="title" and h.game.ready_to_play:
			button(h,"LOCAL_ATLAS",Rect2(origin.x+12,y,w-24,36),"Локальный Атлас",false,"map")
		else: button(h,"MAP_OVERVIEW",Rect2(origin.x+12,y,w-24,36),"Обзор карты")
	var ready:bool=c!=null and (c.route.size()>1 or c.overland.world.size()>1) and notice==""
	if c:
		var key:="GO" if selected and not ready else "START"
		var action:="Маршрут" if key=="GO" else ("Следовать маршруту" if selected else "К заданию")
		button(h,key,Rect2(origin.x+12,y+42,w-24,36),action,true)
	else: button(h,"ATLAS_DONE",Rect2(origin.x+12,y+42,w-24,36),"К меню",true)

func events(h,r:Rect2,c):
	pane(h,r,PANEL)
	Glass.text(h,r.position+Vector2(12,22),"СОБЫТИЯ МИРА",r.size.x-55,18,Glass.GOLD)
	button(h,"EVENT_CLOSE",Rect2(r.end.x-40,r.position.y+6,33,35),"×")
	var y:=r.position.y+53.
	if c and c.goal_name:
		Glass.text(h,Vector2(r.position.x+12,y),"Текущая цель",r.size.x-24,16,DIM)
		Glass.text(h,Vector2(r.position.x+12,y+23),c.goal_name,r.size.x-24,19,PALE)
		y+=62.
	if not feed.closures.is_empty():
		Glass.text(h,Vector2(r.position.x+12,y),"Ограничения на дорогах: %d"%feed.closures.size(),r.size.x-24,17,Glass.GOLD)
		y+=31.
	var rows:=maxi(1,int((r.end.y-y-54.)/37.))
	panel_page=clampi(panel_page,0,maxi(0,ceili(float(feed.journal.size())/rows)-1))
	for i in range(panel_page*rows,mini(feed.journal.size(),(panel_page+1)*rows)):
		h.draw_line(Vector2(r.position.x+12,y-16),Vector2(r.end.x-12,y-16),FRAME,1.)
		Glass.text(h,Vector2(r.position.x+12,y),str(feed.journal[i].title),r.size.x-24,17,PALE)
		y+=37.
	if feed.journal.is_empty() and feed.closures.is_empty():
		Glass.text(h,Vector2(r.position.x+12,y),"Нет отмеченных событий",r.size.x-24,17,DIM)
	if panel_page>0: button(h,"EVENT_PREV",Rect2(r.position.x+12,r.end.y-43,64,35),"‹")
	if (panel_page+1)*rows<feed.journal.size(): button(h,"EVENT_NEXT",Rect2(r.end.x-76,r.end.y-43,64,35),"›")

func legend(h,r:Rect2):
	pane(h,r,Color("18242bdc"),FRAME,9)
	var p:=r.position+Vector2(11,r.size.y*.5)
	h.draw_line(p,p+Vector2(18,0),Glass.GOLD,3.,true)
	Glass.text(h,p+Vector2(23,0),"Маршрут",r.size.x*.40-23,15,DIM)
	p.x+=r.size.x*.43
	gateway(h,p+Vector2(5,0),7.)
	Glass.text(h,p+Vector2(15,0),"Врата",r.size.x*.28-11.,15,DIM)
	p.x+=r.size.x*.29
	h.draw_line(p-Vector2(0,5),p+Vector2(10,5),Color("ff9777"),2.,true)
	h.draw_line(p+Vector2(0,5),p+Vector2(10,-5),Color("ff9777"),2.,true)
	Glass.text(h,p+Vector2(15,0),"Закр.",r.size.x*.28-23.,15,DIM)

func draw(h):
	var rect:Rect2=h.safe
	var q:=rect.position
	var x:=rect.end.x
	var head:=clampf(rect.size.y*.113,56.,76.)
	var top:=q.y+head
	var footer:=46.
	var bottom:=rect.end.y-footer-6.
	var rail_width:=clampf(rect.size.x*.217,213.,273.)
	var rail:=Rect2(q.x+4.,top+12.,rail_width,mini(392,int(bottom-top-20.)))
	var card_width:=clampf(rect.size.x*.252,249.,310.)
	var detail_h:=minf(355.,bottom-top-20.)
	var detail_box:=Rect2(x-card_width,bottom-detail_h,card_width,detail_h)
	var navigation:=Rect2(x-48,top+15,45,86)
	if navigation.grow(5).intersects(detail_box): navigation.position.x=detail_box.position.x-53.
	var search_box:=Rect2(rail.position.x+9.,rail.position.y+9.,rail.size.x-18.,36.)
	var scale_box:=Rect2(rail.position.x+134,rect.end.y-footer,125,40)
	var legend_box:=Rect2(x-card_width,rect.end.y-footer,card_width,40)
	var area:=Rect2(0.,top,h.size.x,maxf(1.,h.size.y-top))
	var pose:=[area.size,board.flat,board.pitch,board.yaw]
	if fitting and wide and pose!=fit_pose:
		fit_pose=pose
		var aspect:=area.size.x/area.size.y
		h.map_range=clampf(maxf(3610.,8720./maxf(1.,aspect*1.25)),3500.,5700.)
	h.map_rect=area
	h.map_start=area.get_center()
	h.map_ppm=area.size.y/(2*h.map_range)
	board.show_area(5 if wide else city,area,h.map_center,h.map_range,-1 if wide else deck,locks)
	h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("19242e"))
	h.draw_texture_rect(board.get_texture(),area,false)
	used.clear()
	query_hits.clear()
	chrome_zones.clear()
	chrome_zones.append_array([rail,navigation,search_box,Rect2(rect.position.x,rect.end.y-55,rect.size.x,50.)])
	if details and not query and not event_sheet: chrome_zones.append(detail_box)
	var result_box:=Rect2(x-maxf(card_width+44.,300.),top+12,maxf(card_width+44.,300.),bottom-top-12.)
	if query or event_sheet: chrome_zones.append(result_box.grow(8.))
	used.append_array(chrome_zones)
	var accent:=Options.accent()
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
				var travelled:=0.
				for i in range(1,c.route.size()):
					var a:=board.screen(c.route[i-1],board.focus_y)
					var b:=board.screen(c.route[i],board.focus_y)
					if a.is_finite() and b.is_finite():
						travelled=ribbon(h,c,area.grow(-5),a,b,accent,travelled)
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
			var travelled:=0.
			for j in range(1,road.size()):
				var a:=board.screen(road[j-1]-delta)
				var b:=board.screen(road[j]-delta)
				travelled=ribbon(h,c,area.grow(-4),a,b,accent,travelled)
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
	# Graphite instrument panel. Every control uses the same live atlas state.
	h.draw_rect(Rect2(0,0,h.size.x,top),Color("18242def"))
	h.draw_line(Vector2(0,top),Vector2(h.size.x,top),FRAME,1.2,true)
	var rose_pos:=Vector2(q.x+24,q.y+head*.51)
	rose(h,rose_pos,20.,direction(0.))
	var label_x:=rose_pos.x+32.
	var left_w:=clampf(rect.size.x*.23,230.,286.)
	Glass.text(h,Vector2(label_x,q.y+head*.32),"КАРТА МИРА",left_w-58.,25,PALE)
	var radius:String="Общий обзор" if wide else G.TITLES[city]+" · "+distance_text(h.map_range)
	Glass.text(h,Vector2(label_x,q.y+head*.73),radius,left_w-58.,16,DIM)
	var back_w:=104.
	button(h,"CLOSE",Rect2(x-back_w,q.y+(head-42.)*.5,back_w,42),"Назад",false,"back")
	var bar_x:=q.x+left_w
	var bar_w:=x-back_w-bar_x-10.
	var transit_tab:Array=[["MAP_TRANSIT","Переходы"],["TRAVEL","Быстрый переход"]][int(travel_allowed(h,c))]
	var tabs:=[["FIT","Обзор"],["MAP_ROUTES","Маршруты"],transit_tab,["EVENTS","События"]]
	var cell:=bar_w/4.
	for j in 4:
		var key:String=tabs[j][0]
		var chosen:bool=event_sheet if j==3 else (query and tab==1 if j==2 else (layer==1 and not query and not event_sheet if j==1 else layer!=1 and not query and not event_sheet))
		var r:=Rect2(bar_x+j*cell,q.y+(head-42.)*.5,cell-5.,42)
		button(h,key,r,tabs[j][1],chosen)

	pane(h,rail,PANEL)
	button(h,"FIND",search_box,"Найти место",query,"search")
	var cities_y:=search_box.end.y+26.
	Glass.text(h,Vector2(rail.position.x+12,cities_y-12.),"ГОРОДА",rail.size.x-24,16,Glass.GOLD)
	if c: Glass.text(h,Vector2(rail.position.x+97,cities_y-12.),"до центра",rail.size.x-109,15,DIM,true)
	var stride:=clampf((rail.size.y-205.)/4.,30.,40.)
	var player_world:Vector2=Basin.xz(h.scene.districts.country.current()) if c else Vector2.INF
	for i in 4:
		var r:=Rect2(rail.position.x+8,cities_y+i*stride,rail.size.x-16,stride-3)
		var key:="CITY"+str(i)
		h.regions[key]=r
		if i==city: pane(h,r,Color("625236b5"),Glass.GOLD,7,1)
		elif i%2==0: h.draw_rect(r,Color("8da0aa0a"))
		city_icon(h,Vector2(r.position.x+21,r.get_center().y),i,Glass.GOLD if i==city else DIM)
		var has_distance:=player_world.is_finite()
		Glass.text(h,Vector2(r.position.x+44,r.get_center().y),G.TITLES[i],r.size.x-46-(68 if has_distance else 0),19,PALE)
		if has_distance:
			Glass.text(h,Vector2(r.end.x-64,r.get_center().y),distance_text(player_world.distance_to(Basin.CITY[i].get_center())),60,16,Glass.GOLD if i==city else DIM,true)
	var line_y:=cities_y+stride*4.+6.
	h.draw_line(Vector2(rail.position.x+10,line_y),Vector2(rail.end.x-10,line_y),FRAME,1.,true)
	var source:Node=h.game if current<0 else h.scene
	var seals=source.get("seals") if is_instance_valid(source) else null
	var gates:="Врата: %d / 6"%seals.size() if seals is Array else "Межгород"
	gateway(h,Vector2(rail.position.x+19,line_y+17),8.)
	Glass.text(h,Vector2(rail.position.x+34,line_y+16),gates,rail.size.x-44,17,Glass.GOLD)
	var places_left:=[["LOC0","М-1 · Солёный мост"],["LOC3","Змеиный перевал"],["LOC5","Волчий Клык"],["LOC6","Маяк"],["LOC7","Старый разъезд"]]
	var row_y:=line_y+31.
	var capacity:=maxi(0,int((rail.end.y-row_y-5.)/27.))
	var n:=mini(places_left.size(),maxi(0,capacity-(1 if capacity<places_left.size() else 0)))
	for i in n:
		var r:=Rect2(rail.position.x+8,row_y+i*27.,rail.size.x-16,25.)
		h.regions[places_left[i][0]]=r
		h.draw_circle(Vector2(r.position.x+11,r.get_center().y),3.8,PORTAL)
		Glass.text(h,Vector2(r.position.x+24,r.get_center().y),places_left[i][1],r.size.x-28,17,PALE)
	if n<places_left.size() and capacity>n:
		button(h,"NETWORK",Rect2(rail.position.x+9,row_y+n*27.,rail.size.x-18,26.),"Все направления  ›")
	button(h,"NORTH",Rect2(rail.position.x,rect.end.y-footer,40,40),"",false,"center")
	button(h,"TOP",Rect2(rail.position.x+44,rect.end.y-footer,40,40),"",board.flat,"grid")
	button(h,"LAYER",Rect2(rail.position.x+88,rect.end.y-footer,40,40),"",layer!=0,"layers")
	scale_bar(h,scale_box,h.map_ppm)
	if not query and not event_sheet:
		button(h,"IN",Rect2(navigation.position,Vector2(45,41)),"+")
		button(h,"OUT",Rect2(navigation.position+Vector2(0,45),Vector2(45,41)),"−")
	legend(h,legend_box)
	if query:
		pane(h,result_box.grow(7),PANEL)
		results(h,result_box)
	elif event_sheet:
		events(h,result_box,c)
	else:
		if details:
			atlas_detail(h,detail_box,c,active)
		else: button(h,"DETAIL",Rect2(x-126,bottom-39,126,39),"Маршрут")
	var controls:=[["ROT","Поворот"],["TILT","Угол"]]
	if city==3 and not wide: controls.append(["DECK",deck_name(deck)])
	if c: controls.append(["HOME","К себе"])
	if c and (c.pin.is_finite() or c.overland.destination.is_finite()): controls.append(["CLEAR","Снять пин"])
	if c and h.scene.districts.active and not c.aboard and not h.scene.districts.country.driving():
		controls.append(["METHOD",["Пешком","Экспресс","Паром","Монорельс","На авто"][method]])

	if c and wide and h.scene.mission.completed and h.scene.districts.active and current!=3 and not c.aboard and not h.scene.districts.country.driving(): controls.append(["GT","Вызвать GT"])
	if not bookmark.is_empty() and c: controls.append(["LAST","Прошлый вид"])
	if pause_entry: controls.append(["SYSTEM","Пауза"])
	var mid_x:=scale_box.end.x+7.
	var mid_w:=legend_box.position.x-mid_x-7.
	var columns:=maxi(1,floori(mid_w/81.))
	var rows:=ceili(float(controls.size())/columns)
	var ww:=mid_w/minf(columns,controls.size())
	for i in controls.size():
		var r:=Rect2(mid_x+(i%columns)*ww,bottom,ww-4.,40.)
		r.position.y=rect.end.y-footer-42.*(rows-1-floori(float(i)/columns))
		chrome_zones.append(r)
		button(h,controls[i][0],r,controls[i][1])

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
	h.draw_circle(p,16,Color("152732e8"))
	if key=="gate":
		h.draw_circle(p,20,Color("5ba6ff39"),true,-1.,true)
		gateway(h,p,10.,color)
	else: Glass.icon(h,key,p,27,color)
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
	pane(h,tag,Color("315775ec") if road else Color("11212b84"),Color("aed6ef87") if road else Color.TRANSPARENT,6)
	Glass.text(h,p-Vector2(width*.5,0),text,width,px,PALE,true)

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
	if key!="EVENTS" and not key.begins_with("EVENT_"): event_sheet=false
	if key.begins_with("CITY"):
		city=int(key.right(1))
		deck=-1
		selected=[]
		chosen_city=-1
		query=false
		overview(h)
		page=0
	elif key.begins_with("LOC") and key!="LOCAL_ATLAS":
		var index:=int(key.substr(3))
		if index<0 or index>=Basin.tracks.size(): return
		var p:=landmark(index)
		visible_rows=[[Basin.LANDMARKS[index],Basin.xz(p),"place",0]]
		scopes=[5]
		choose(h,"POI0")
		return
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
			"MAP_OVERVIEW":
				query=false
				layer=0
				fit(h)
			"MAP_ROUTES":
				query=false
				layer=1
			"MAP_TRANSIT","NETWORK":
				query=true
				search.text=""
				tab=1 if key=="MAP_TRANSIT" else 3
				page=0
			"EVENTS":
				event_sheet=not event_sheet
				query=false
				panel_page=0
			"EVENT_CLOSE": event_sheet=false
			"EVENT_PREV": panel_page-=1
			"EVENT_NEXT": panel_page+=1
			"ATLAS_DONE":
				if current<0: h.leave_map()
				else: h.close()
				return
			"LOCAL_ATLAS":
				if current<0 and not h.field and h.root_page!="title" and h.game.ready_to_play:
					h.close()
					h.host.toggle("map")
				return
			"DETAIL": details=not details
			"FIT":
				query=false
				layer=0
				fit(h)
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
			"FIND":
				query=not query
				if query:
					tab=0
					page=0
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
	elif key in ["FIND","MAP_TRANSIT","NETWORK"]: search.grab_focus()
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
			# Buttons on top of the map must follow the host's tap capture,
			# never become a map pan/pin or a second simultaneous gesture.
			if fingers.is_empty():
				for r in h.regions.values():
					if r.has_point(event.position): return false
				for r in chrome_zones:
					if r.has_point(event.position): return false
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
