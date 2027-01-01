extends RefCounted
## One driving composition for the Atlas coupe and the continuous world's GT.
## Coordinates are canvas-space, already inset by Glass.bounds. Rects are the
## actual touch targets; the visual controls may be a little smaller.
const Glass=preload("skin.gd")
const Symbols=preload("../interface/symbols.gd")
const O=preload("../interface/options.gd")
const GOLD=Color("d8b46c")
const INK=Color("1b2630df")
const TEXT=Color("f5f4ef")
const LINE=Color("d2bd918c")
static var plates:={}

static func layout(safe:Rect2,mirror:bool,analog:bool,atlas:bool,scale:float=1.,lift:int=0)->Dictionary:
	var u:=clampf(minf(safe.size.y/640.,safe.size.x/1050.)*scale,.42,1.2)
	# The narrow height bound leaves free space between the utility strip and
	# steering controls even at the largest configured button scale.
	u=minf(u,minf(safe.size.y/610.,safe.size.x/870.))
	var l:=safe.position.x
	var r:=safe.end.x
	var t:=safe.position.y
	var b:=safe.end.y
	var boxes:Dictionary={}
	var map_box:=Rect2(Vector2(l+3.*u,b-184.*u),Vector2.ONE*180.*u)
	var gauge_box:=Rect2(Vector2(r-183.*u,b-184.*u),Vector2.ONE*180.*u)
	# Rect2 constructor uses Vector2 position / size.
	boxes.MAP=map_box
	var steering_y:=b-(282.+float(lift)*9.)*u
	if analog: boxes.STEER=Rect2(Vector2(l,steering_y),Vector2(185,88)*u)
	else:
		boxes.LEFT=Rect2(Vector2(l,steering_y),Vector2.ONE*88.*u)
		boxes.RIGHT=Rect2(Vector2(l+97.*u,steering_y),Vector2.ONE*88.*u)
	var pedal_bottom:=b-(197.+float(lift)*9.)*u
	boxes.BRAKE=Rect2(Vector2(r-207.*u,pedal_bottom-90.*u),Vector2(115,90)*u)
	boxes.GAS=Rect2(Vector2(r-84.*u,pedal_bottom-128.*u),Vector2(84,128)*u)
	# Compact unified toolbar: keep the label and the hit region distinct.
	var strip:=Rect2(Vector2(r-342.*u,t),Vector2(342,88)*u)
	for n in 3:
		boxes[["VIEW","RADIO","EXIT"][n]]=Rect2(strip.position+Vector2(114.*n*u,0),Vector2(112,88)*u)
	# Preserve all existing actions, in understated utility tiles separate
	# from the primary grip. Atlas also retains beam/rear/horn/P/handbrake.
	var utility:=["PAUSE","PHONE","DIR","BOOST"] if not atlas else ["WORLD","PAUSE","PHONE","REAR","BEAM","HORN","DIR","PARK","HAND"]
	for n in utility.size():
		var x:=float(n%3)*88.*u
		var y:=floorf(float(n)/3.)*88.*u
		boxes[utility[n]]=Rect2(Vector2(l+x,t+y),Vector2(84,84)*u)
	if mirror:
		for key in ["MAP","LEFT","RIGHT","STEER","BRAKE","GAS"]:
			if not boxes.has(key): continue
			var q:Rect2=boxes[key]
			q.position.x=l+r-q.end.x
			boxes[key]=q
		if not analog:
			var q:Rect2=boxes.LEFT
			boxes.LEFT=boxes.RIGHT
			boxes.RIGHT=q
		gauge_box.position.x=l+r-gauge_box.end.x
	return {"boxes":boxes,"u":u,"strip":strip,"gauge":gauge_box}

static func hit(boxes:Dictionary,p:Vector2)->String:
	for key in boxes:
		if boxes[key].has_point(p): return key
	return ""

static func slider(rect:Rect2,p:Vector2)->float:
	return clampf((p.x-rect.get_center().x)/maxf(1.,rect.size.x*.36),-1.,1.)

static func audio(scene):
	var film=scene.get_node_or_null("CutsceneDirector")
	return film.audio if film and film.audio else null

static func cycle_radio(scene)->bool:
	var owner=audio(scene)
	if not owner: return false
	owner.select_radio((owner.station+2)%4-1)
	return true

static func plate(c:CanvasItem,r:Rect2,pressed:bool=false,muted:bool=false,rounded:int=12):
	var k:=str([pressed,muted,rounded])
	if not plates.has(k):
		var s:=StyleBoxFlat.new()
		s.set_corner_radius_all(rounded)
		s.set_border_width_all(1)
		s.bg_color=Color("57472dbf") if pressed else INK
		s.border_color=GOLD if pressed else LINE
		if muted:
			s.bg_color=Color("1822279e")
			s.border_color=Color("8b939451")
		plates[k]=s
	c.draw_style_box(plates[k],r)

static func caption(c:CanvasItem,mid:Vector2,value:String,width:float,px:float,color:Color=TEXT):
	# Width-based optical sizing, no ellipsis on these fixed short labels.
	var font:=ThemeDB.fallback_font
	var pts:=maxi(10,roundi(px))
	while pts>10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x>width: pts-=1
	var extent:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pts)
	c.draw_string(font,Vector2(mid.x-extent.x*.5,mid.y+(font.get_ascent(pts)-font.get_descent(pts))*.5),value,HORIZONTAL_ALIGNMENT_LEFT,-1,pts,color)

static func glyph(c:CanvasItem,key:String,at:Vector2,d:float,tint:Color):
	var tex:=Symbols.get_icon(key)
	if tex: c.draw_texture_rect(tex,Rect2(at-Vector2.ONE*d*.5,Vector2.ONE*d),false,tint)
	elif key=="phone": Glass.hud_icon(c,"phone",at,d,tint)
	else: Glass.icon(c,key,at,d,tint)

static func active(state:Dictionary,key:String)->bool:
	return bool(state.get("held",{}).get(key,false))

static func disabled(state:Dictionary,key:String)->bool:
	return bool(state.get("disabled",{}).get(key,false))

# Both native callers (Atlas and the touring field) pass the actual GT.
# Keep gearbox and motor telemetry independent of the direction selector.
# Fit the speed and its small units as one typographic line, preserving
# the large main speed value without squeezing four rows into the gauge.
static func speed_style(kmh:int,u:float,width:float)->Dictionary:
	var font:=ThemeDB.fallback_font
	var units:=maxi(10,roundi(14.*u))
	var value:=maxi(10,roundi(43.*u))
	var space:=3.*u
	var unit_w:=font.get_string_size("км/ч",HORIZONTAL_ALIGNMENT_LEFT,-1,units).x
	var digit_w:=font.get_string_size(str(kmh),HORIZONTAL_ALIGNMENT_LEFT,-1,value).x
	while value>10 and unit_w+digit_w+space>width:
		value-=1
		digit_w=font.get_string_size(str(kmh),HORIZONTAL_ALIGNMENT_LEFT,-1,value).x
	return {"value":value,"units":units,"digit_w":digit_w,"unit_w":unit_w,"space":space,"width":digit_w+unit_w+space}

static func telemetry(car)->Dictionary:
	if car==null or car.handling==null:
		return {"rpm":0,"gear_label":"—","motor_on":false}
	var h=car.handling
	var gear:=int(h.gear)
	var gear_label:="R" if gear==-1 else "N" if gear==0 else str(gear) if gear>0 else "—"
	var electric:bool=car.spec!=null and (bool(car.spec.get("electric")) or car.spec.key=="vector")
	if electric: gear_label="EV "+gear_label
	if not h.motor_on: gear_label+=" · выкл."
	return {"rpm":roundi(h.rpm),"gear_label":gear_label,"motor_on":h.motor_on}

static func draw(c:CanvasItem,layout_:Dictionary,radar,car,state:Dictionary):
	var u:float=layout_.u
	var boxes:Dictionary=layout_.boxes
	var map_rect:Rect2=boxes.MAP
	radar.draw(c,map_rect.get_center(),map_rect.size.x*.46,radar.eye,radar.span)
	# Real radar draws compass, streets, current heading and active GPS route.
	# No duplicate distance readout or centre reticle.
	var gauge:Rect2=layout_.gauge
	var p:=gauge.get_center()
	var r:=gauge.size.x*.46
	var start:=2.34
	var sweep:=4.74
	c.draw_circle(p,r,INK,true,-1,true)
	c.draw_arc(p,r,0.,TAU,64,LINE,1.3*u,true)
	var kmh:=absf(car.velocity)*3.6
	var speed_kmh:=roundi(kmh)
	# Arc remains calibrated for road speed (0..100 km/h). The text
	# independently shows the live motor RPM and actual gear.
	c.draw_arc(p,r*.88,start,start+sweep,64,Color("aeb7b953"),4.*u,true)
	for i in 11:
		var a:=start+sweep*float(i)/10.
		var v:=Vector2.from_angle(a)
		c.draw_line(p+v*r*.76,p+v*r*.84,LINE,1.35*u,true)
	if kmh>.05: c.draw_arc(p,r*.88,start,start+sweep*clampf(kmh/100.,.001,1.),64,GOLD,4.*u,true)
	var instruments:=telemetry(car)
	caption(c,p+Vector2(0,-47)*u,"%d об/мин"%instruments.rpm,r*1.55,15.*u,TEXT if instruments.motor_on else Color("aeb7b9"))
	var speed:=speed_style(speed_kmh,u,r*1.75)
	var font:=ThemeDB.fallback_font
	var left:float=p.x-speed.width*.5
	var value_baseline:float=p.y+(font.get_ascent(speed.value)-font.get_descent(speed.value))*.5
	c.draw_string(font,Vector2(left,value_baseline),str(speed_kmh),HORIZONTAL_ALIGNMENT_LEFT,-1,speed.value,GOLD)
	c.draw_string(font,Vector2(left+speed.digit_w+speed.space,value_baseline),"км/ч",HORIZONTAL_ALIGNMENT_LEFT,-1,speed.units,TEXT)
	caption(c,p+Vector2(0,45)*u,instruments.gear_label,r*1.55,15.*u,GOLD if instruments.motor_on else Color("aeb7b9"))
	var strip:Rect2=layout_.strip
	plate(c,strip.grow_individual(-1,-11,-1,-11),false,false,9)
	var labels:={"VIEW":"Камера","RADIO":"Радио","EXIT":"Выход"}
	var icons:={"VIEW":"gallery","RADIO":"radio","EXIT":"out"}
	for key in labels:
		var cell:Rect2=boxes[key]
		var on:=active(state,key)
		var off:=disabled(state,key)
		if on: plate(c,cell.grow_individual(-3,-13,-3,-13),true,false,8)
		var mid:=cell.get_center()
		var tint:=Color("8c9799") if off else GOLD
		glyph(c,icons[key],mid-Vector2(39,0)*u,22.*u,tint)
		caption(c,mid+Vector2(12,0)*u,labels[key],cell.size.x-40.*u,18.*u,Color("9ca3a2") if off else TEXT)
		if key=="RADIO" and state.get("station",-1)>=0: c.draw_circle(mid+Vector2(44,-19)*u,3.*u,GOLD)
	# An explicit disabled exit explains why the single top button cannot act.
	if disabled(state,"EXIT") or state.get("show_exit_hint",false):
		var msg: String = state.get("exit_hint","Остановитесь для выхода")
		# The hint sits over bright sky in a blizzard. Give it a small matte
		# background instead of unreadable floating white text.
		var hint_box:=Rect2(strip.get_center()+Vector2(-130,36)*u,Vector2(260,32)*u)
		plate(c,hint_box,false,false,8)
		caption(c,hint_box.get_center(),msg,hint_box.size.x-10.*u,16.*u,TEXT)
	# Large independent touch pedals. Pressed state uses muted champagne.
	for key in ["BRAKE","GAS"]:
		var cell:Rect2=boxes[key]
		var area:=cell.grow(-4.*u)
		var on:=active(state,key)
		plate(c,area,on,false,11)
		caption(c,area.get_center(),("ТОРМОЗ" if key=="BRAKE" else "ГАЗ"),area.size.x-12.*u,19.*u,GOLD if on else TEXT)
	# Compact steering, not a second driving stick covering the radar.
	if boxes.has("STEER"):
		var cell:Rect2=boxes.STEER
		plate(c,cell.grow_individual(-4,-9,-4,-9),active(state,"STEER"),false,28)
		var mid:=cell.get_center()
		c.draw_line(mid-Vector2(cell.size.x*.33,0),mid+Vector2(cell.size.x*.33,0),LINE,2.2*u,true)
		var k:=mid+Vector2(cell.size.x*.33*clampf(state.get("steer",0.),-1.,1.),0)
		c.draw_circle(k,14.*u,GOLD if active(state,"STEER") else Color("aeb9bd"),true,-1,true)
		c.draw_arc(k,14.*u,0,TAU,32,Color("ddd5c9"),1.2*u,true)
	else:
		for key in ["LEFT","RIGHT"]:
			var p_:Vector2=boxes[key].get_center()
			var on:=active(state,key)
			c.draw_circle(p_,32.*u,Color("57472dbf") if on else INK,true,-1,true)
			c.draw_arc(p_,32.*u,0,TAU,48,GOLD if on else LINE,1.4*u,true)
			glyph(c,key.to_lower(),p_,25.*u,GOLD if on else TEXT)
	# Quiet secondary controls preserve the capabilities of the old layout.
	var secondary:={"WORLD":["map","Мир"],"PAUSE":["pause","Пауза"],"PHONE":["phone","Телефон"],
		"DIR":["","R" if state.get("reverse",false) else "D"],"BOOST":["","Турбо"],"REAR":["REAR","Вид назад"],
		"BEAM":["","Дальний" if state.get("beam",false) else "Ближний"],"HORN":["horn","Сигнал"],"PARK":["","(P)"],"HAND":["","Ручник"]}
	for key in secondary:
		if not boxes.has(key): continue
		var cell:Rect2=boxes[key]
		var on:=active(state,key)
		var off:=disabled(state,key)
		var inner:=cell.grow_individual(-5,-13,-5,-13)
		plate(c,inner,on,off,9)
		var v:Array=secondary[key]
		var tint:=Color("929a9e") if off else GOLD if on else TEXT
		if v[0]!="":
			glyph(c,v[0],inner.get_center()-Vector2(0,9.)*u,20.*u,tint)
			caption(c,inner.get_center()+Vector2(0,12.)*u,v[1],inner.size.x-3.*u,14.*u,tint)
		else:
			caption(c,inner.get_center(),v[1],inner.size.x-6.*u,16.*u,tint)
