extends RefCounted
## Actual free-camera presentation only. All control actions dispatch through
## the existing PhoneOS sheet and lens lease; no separate pause, UI owner or
## gameplay state. Exact camera property support checked against Godot 4.7.
const T=preload("../theme/graphite.gd")
const P=preload("ports.gd")
const BG:=Color("1a232ce7")
const SHADE:=Color("222a32ee")

static func button(s,id:String,title:String,r:Rect2,selected:=false,enabled:=true)->Button:
	var b:Button=s.phone_button(id,title,r,selected)
	b.disabled=not enabled
	return b

static func gold(s,id:String,title:String,r:Rect2)->Button:
	var b:=button(s,id,title,r,true)
	for state in ["normal","hover","pressed","hover_pressed"]:
		b.add_theme_stylebox_override(state,T.box(Color("d8b46c") if state!="pressed" else Color("c4a365"),Color("f6df9e"),10,1))
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("271e13"))
	return b

static func rail(s,id:String,label:String,r:Rect2,value:float,lo:float,hi:float,step:float,enabled:bool):
	s.text(label,Rect2(r.position,Vector2(r.size.x*.72,25)),17,T.PAPER if enabled else T.MUTED)
	var tip:Label=s.text(format(id,value) if enabled else "—",Rect2(r.end.x-89.,r.position.y,89.,25.),17,T.GOLD if enabled else T.MUTED)
	tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var bar:=HSlider.new()
	bar.min_value=lo
	bar.max_value=hi
	bar.step=step
	bar.value=clampf(value,lo,hi)
	bar.accessibility_name=label
	bar.editable=enabled
	bar.scrollable=false
	bar.focus_mode=Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	bar.modulate=Color.WHITE if enabled else Color(1.,1.,1.,.4)
	s.add_child(bar)
	bar.position=r.position+Vector2(0,25.)
	bar.size=Vector2(r.size.x,32.)
	if enabled:
		s.rails[id]=bar
		bar.value_changed.connect(func(v:float):
			tip.text=format(id,v)
			s.slide(id,v))

static func format(id:String,v:float)->String:
	if id=="photo/hour":
		var mins:=roundi(v*60.)
		return "%02d:%02d"%[posmod(floori(mins/60.),24),posmod(mins,60)]
	if id=="photo/ev": return "%+.1f"%v
	return "%d%%"%roundi(v)

static func build(s):
	var a:Rect2=s.area
	var l=s.lens
	var x:=a.position.x
	var y:=a.position.y
	var w:=a.size.x
	var bottom:=a.end.y-62.
	if l.controls_hidden:
		button(s,"photo/hide","Показать HUD",Rect2(x,bottom,180,54))
		gold(s,"shoot","СНИМОК",Rect2(a.get_center().x-85,bottom,170,54))
		button(s,"back","Выход",Rect2(a.end.x-128,bottom,128,54))
		return
	s.rectangle(Rect2(x,y,w,64),BG,12)
	s.text("◈  ФОТОРЕЖИМ",Rect2(x+16,y+3,236,55),22,T.GOLD)
	var grid:=Rect2(x+w*.25,y+6,153,51)
	button(s,"framing","Сетка 3×3 · "+("Вкл" if l.guides else "Выкл"),grid,l.guides)
	button(s,"zoom","Зум "+l.zoom_label(),Rect2(grid.end.x+7,y+6,118,51),false,l.focal_available())
	s.photo_horizon=s.text("",Rect2(grid.end.x+133,y+5,w*.22,53),15,T.MUTED)
	s.photo_clock=s.text("",Rect2(a.end.x-w*.25-12,y+5,w*.25,53),17,T.GOLD)
	s.photo_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var width:=clampf(w*.27,282.,354.)
	var py:=y+76.
	var panel:=Rect2(a.end.x-width,py,width,minf(430.,bottom-py-12.))
	s.rectangle(panel,SHADE,15)
	var px:=panel.position.x+15.
	var pw:=panel.size.x-30.
	s.text("НАСТРОЙКИ КАМЕРЫ",Rect2(px,py+5,pw,34),18,T.GOLD)
	var optical:bool=l.optics_available()
	var visual:bool=l.weather_available()
	var row:=minf(70.,(panel.size.y-159.)/3.)
	rail(s,"photo/dof","Глубина резкости",Rect2(px,py+44,pw,row),l.dof_percent,0.,100.,1.,optical)
	rail(s,"photo/ev","Экспозиция · EV",Rect2(px,py+44+row,pw,row),l.exposure_ev,-2.,2.,.1,optical)
	rail(s,"photo/hour","Время суток",Rect2(px,py+44+2.*row,pw,row),maxf(0.,l.hour()),0.,23.99,.1,visual)
	var wy:=py+44+3.*row
	if not optical:
		s.text("Оптика · Mobile / Forward+",Rect2(px,wy-13,pw,22),13,T.MUTED)
	s.text("ПОГОДА",Rect2(px,wy+7,pw,26),15,T.GOLD)
	var gap:=6.
	var bw:float=(pw-2.*gap)/3.
	for i in 3:
		var id:String=["clear","rain","blizzard"][i]
		button(s,"photo/weather/"+id,l.WEATHER[id],Rect2(px+i*(bw+gap),wy+36,bw,45),l.weather_id()==id,visual and l.director.light.catalog.table.has(id))
	var fy:=wy+88.
	var fw:float=(pw-3.*gap)/4.
	for i in 4:
		var mm:int=l.FOCAL[i]
		button(s,"photo/focal/"+str(mm),"%d мм"%mm,Rect2(px+i*(fw+gap),fy,fw,47),l.focal_mm==mm,l.focal_available())
	s.rectangle(Rect2(x,bottom-4,w,66),BG,12)
	button(s,"photo/hide","Скрыть HUD",Rect2(x+8,bottom,180,54))
	gold(s,"shoot","●  СНИМОК",Rect2(a.get_center().x-86,bottom,172,54))
	button(s,"back","Выход",Rect2(a.end.x-136,bottom,128,54))
	# Small movement pad for mobile; does not occupy the central view.
	var arrows:=["←","↑","→","↓","Выше","Ниже"]
	var mw:=91.
	var mx:=x+8.
	var my:=bottom-121.
	for i in 6:
		button(s,"step"+str(i),arrows[i],Rect2(mx+(i%3)*(mw+5.),my+floori(i/3.)*51.,mw,46.))
	s.text("WASD · Q/E · свайп",Rect2(mx,my-29.,290.,28.),15,T.MUTED)
	update(s)

static func update(s):
	var l=s.lens
	if is_instance_valid(s.photo_clock):
		s.photo_clock.text=P.LABELS.get(s.ports.scope.region_id,"")+"  ·  "+l.clock_text(str(s.ports.model.get("clock","—:—")))
	if is_instance_valid(s.photo_horizon) and is_instance_valid(l.view):
		s.photo_horizon.text="Горизонт  %+.0f°"%rad_to_deg(l.view.rotation.x)
