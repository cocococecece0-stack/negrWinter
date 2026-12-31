extends RefCounted
## Shared canvas-space artwork. Atlas regions are inset to avoid neighbouring
## texels bleeding into controls at fractional DPI. No screen copy or blur.
const Words=preload("../interface/labels.gd")
const ATLAS = preload("res://native/mobile/glass.svg")
const GOLD = Color("d8b46c")
const PEARL = Color("fffaf1")
const INK = Color("1b1b1cdc")
const KEYS := ["map", "bag", "book", "settings", "jump", "run", "look", "roll", "use", "fire", "dash", "wing", "thread", "wall", "left", "right", "horn", "out", "car", "down", "pin", "sky", "hit", "rail", "expand", "close", "pause", "talk", "more", "paper", "walk", "back", "glass", "halo", "face"]
static var styles := {}
static func safe(size: Vector2, screen: Vector2i, clear: Rect2i) -> Rect2:
	var scaled := Rect2(Vector2.ZERO,size)
	if screen.x>0 and screen.y>0 and clear.has_area():
		scaled = Rect2(Vector2(clear.position)*size/Vector2(screen),Vector2(clear.size)*size/Vector2(screen))
	return scaled.grow_individual(-12,-14,-12,-14)

static func bounds(size: Vector2) -> Rect2:
	if OS.get_name()=="iOS":
		return safe(size,DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area())
	if OS.get_cmdline_user_args().has("--touch"):
		return safe(size,Vector2i(2436,1125),Rect2i(132,0,2172,1062))
	return safe(size,Vector2i.ZERO,Rect2i()).grow(-14)

static func icon(c: CanvasItem, key: String, pos: Vector2, width: float, color := PEARL):
	var i := KEYS.find(key)
	assert(i>=0)
	c.draw_texture_rect_region(ATLAS,Rect2(pos-Vector2.ONE*width*.5,Vector2.ONE*width),
		Rect2(Vector2(i%8,floori(i/8.))*96.+Vector2.ONE,Vector2.ONE*94.),color)

static func panel(c: CanvasItem, rect: Rect2, active := false, r := 16):
	var key := r*2+int(active)
	if not styles.has(key):
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(r)
		s.set_border_width_all(1)
		s.bg_color = Color("574128e9") if active else INK
		s.border_color = GOLD if active else Color("f9e7c061")
		s.shadow_size = 6 if active else 3
		s.shadow_color = Color("ffc16c45") if active else Color("0707084d")
		styles[key] = s
	c.draw_style_box(styles[key],rect)

static func text(c: CanvasItem, p: Vector2, value: String, width: float, px := 20, tint := PEARL, centered := false):
	value=Words.ui(value)
	if width<8.: return
	var font:=ThemeDB.fallback_font
	if value.length()*px*.76>width and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		px=maxi(15,px-2)
		if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
			var low:=0
			var high:=value.length()
			while low<high:
				var n:=ceili((low+high)*.5)
				if font.get_string_size(value.left(n)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width: low=n
				else: high=n-1
			value=value.left(low)+"…"
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(ThemeDB.fallback_font,p+Vector2(0,px*.34),value,align,width,px,tint)

static func disc(c: CanvasItem, p: Vector2, d: float, key: String, pressed := false, primary := false):
	if primary or pressed: icon(c,"halo",p,d*1.29)
	if pressed: d*=.91
	icon(c,"glass",p,d)
	if primary or pressed: c.draw_arc(p,d*.486,0,TAU,52,GOLD,3.,true)
	if not key.is_empty(): icon(c,key,p,d*.59,GOLD if pressed else PEARL)

static func stick(c: CanvasItem, p: Vector2, r: float, v: Vector2):
	icon(c,"glass",p,2*r,Color(1,1,1,.69))
	for i in 4:
		var a := Vector2.from_angle(i*PI*.5)
		var mid := p+a*r*.82
		c.draw_colored_polygon(PackedVector2Array([mid+a*6.,mid-a*5.+a.orthogonal()*8.,mid-a*5.-a.orthogonal()*8.]),PEARL)
	var k := p+v*r*.61
	c.draw_circle(k,r*.41,Color("eae2caae") if v.length()>.05 else Color("dcd6c579"),true,-1,true)
	c.draw_arc(k,r*.41,0,TAU,48,Color("fff4ddb3"),2.,true)

static func player(c: CanvasItem, p: Vector2, label: String, value: float, title: String, target: String):
	panel(c,Rect2(p,Vector2(318,77)),false,38)
	icon(c,"face",p+Vector2(38,38),66)
	text(c,p+Vector2(79,24),label,231,17)
	c.draw_rect(Rect2(p+Vector2(83,49),Vector2(203,8)),Color("11161a"))
	c.draw_rect(Rect2(p+Vector2(83,49),Vector2(203*clampf(value,0,1),8)),Color("cfad70"))
	if not label.begins_with("Курьер"): c.draw_rect(Rect2(p+Vector2(83,61),Vector2(119,3)),GOLD)
	panel(c,Rect2(p+Vector2(0,84),Vector2(356,77)))
	icon(c,"pin",p+Vector2(22,112),30,GOLD)
	text(c,p+Vector2(43,108),title,305,19)
	text(c,p+Vector2(43,138),target,305,17,GOLD)

static func pedal(c: CanvasItem, rect: Rect2, gas: bool, down: bool):
	var r := rect.grow(-5)
	panel(c,r,down,18)
	var f := r.grow(-13)
	c.draw_rect(f,Color("e7dcc657"))
	for i in 4:
		var a := f.position + (Vector2(f.size.x*(i+1)*.2,0) if gas else Vector2(0,f.size.y*(i+1)*.2))
		c.draw_line(a,a+(Vector2.DOWN*f.size.y if gas else Vector2.RIGHT*f.size.x),PEARL,5.,true)

static func gauge(c: CanvasItem,p: Vector2,v: float,reverse: bool):
	var k := absf(v)*3.6
	icon(c,"glass",p,136.)
	c.draw_arc(p,56.,2.55,6.88,60,Color("ffffff4e"),6.,true)
	c.draw_arc(p,56.,2.55,2.55+4.33*clampf(k/100.,.001,1.),60,GOLD,6.,true)
	text(c,p-Vector2(55,7),str(roundi(k)),110,37,PEARL,true)
	text(c,p+Vector2(-56,26),("R" if reverse else "D")+"  км/ч",112,17,GOLD,true)

static func action(canvas:CanvasItem,key: String, rect: Rect2, caption: String, active := false):
	panel(canvas,rect,active)
	var glyph:=preload("../interface/symbols.gd").get_icon(key)
	var pad:=0.
	if glyph and rect.size.x>=120.:
		pad=27.
		canvas.draw_texture_rect(glyph,Rect2(rect.position+Vector2(10,rect.size.y*.5-11),Vector2(22,22)),false,Words.O.accent())
	text(canvas,rect.position+Vector2(8+pad,rect.size.y*.5),caption,rect.size.x-16-pad,19,PEARL,true)

static func tile(c: CanvasItem, center:Vector2, icon_id:String, title:String, down:bool=false):
	var area:=Rect2(center-Vector2(42,42),Vector2(84,84))
	panel(c,area,down,24)
	if icon_id=="phone":
		var mid:=center-Vector2(0,12)
		c.draw_rect(Rect2(mid-Vector2(11,17),Vector2(22,34)),GOLD,false,2.,true)
		c.draw_line(mid+Vector2(-4,12),mid+Vector2(4,12),GOLD,2.,true)
	else: icon(c,icon_id,center-Vector2(0,12),38,GOLD if down else PEARL)
	text(c,center+Vector2(-42,21),title,84,14,GOLD if down else PEARL,true)

# Gameplay-only optics; do not restyle pause sheets, the atlas, or vehicle pedals.
const HUD_PLATE=preload("res://native/mobile/hud_plate.svg")
static var field_cards:={}
static func field_card(c:CanvasItem, rect:Rect2, radius:=6, accent:=false):
	if not field_cards.has(radius):
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("25333de9")
		style.border_color=Color("b4c2cb64")
		style.set_border_width_all(1)
		style.set_corner_radius_all(radius)
		style.shadow_color=Color("0b0e1166")
		style.shadow_size=3
		field_cards[radius]=style
	c.draw_style_box(field_cards[radius],rect)
	if accent: c.draw_line(rect.position+Vector2(1,4),Vector2(rect.position.x+1,rect.end.y-4),GOLD,2.5,true)

static func hud_icon(c:CanvasItem,key:String,p:Vector2,d:float,tint:Color):
	var w:=maxf(1.7,d*.058)
	if key=="map":
		for i in 3:
			var xx:float=-.43+i*.30
			var slope:float=-1. if i%2==0 else 1.
			var y0:float=-.29 if i%2==0 else -.39
			var y1:float=y0+.10*slope
			var points:=PackedVector2Array([p+d*Vector2(xx,y0),p+d*Vector2(xx+.26,y1),p+d*Vector2(xx+.26,y1+.71),p+d*Vector2(xx,y0+.71)])
			c.draw_colored_polygon(points,tint)
	elif key=="book":
		c.draw_rect(Rect2(p+d*Vector2(-.37,-.44),d*Vector2(.69,.86)),tint)
		var ink:=Color("343b41")
		c.draw_line(p+d*Vector2(-.22,-.21),p+d*Vector2(.16,-.21),ink,w*.8,true)
		c.draw_line(p+d*Vector2(-.22,-.05),p+d*Vector2(.11,-.05),ink,w*.8,true)
		c.draw_line(p+d*Vector2(-.31,.28),p+d*Vector2(.31,.28),ink,w*1.1,true)
	elif key=="phone":
		c.draw_rect(Rect2(p-Vector2(.24,.41)*d,Vector2(.48,.82)*d),tint,false,w,true)
		c.draw_line(p+Vector2(-.09,.29)*d,p+Vector2(.09,.29)*d,tint,w,true)
	elif key=="sight" or key=="fire":
		var rad:=d*.33
		for i in 4:
			var axis:=Vector2.from_angle(i*PI*.5)
			c.draw_arc(p,rad,i*PI*.5+.17,(i+1)*PI*.5-.17,12,tint,w,true)
			c.draw_line(p+axis*rad*.69,p+axis*rad*1.36,tint,w,true)
		if key=="sight": c.draw_circle(p,w*.85,tint,true,-1,true)
		else:
			var v:=Vector2(.707,-.707)
			c.draw_line(p-v*d*.13,p+v*d*.13,tint,w*1.7,true)
	elif key=="land":
		c.draw_line(p-Vector2(0,.42)*d,p+Vector2(0,.12)*d,tint,w*1.7,true)
		c.draw_polyline(PackedVector2Array([p+Vector2(-.22,-.04)*d,p+Vector2(0,.19)*d,p+Vector2(.22,-.04)*d]),tint,w*1.55,true)
		c.draw_polyline(PackedVector2Array([p+Vector2(-.36,.22)*d,p+Vector2(-.36,.37)*d,p+Vector2(.36,.37)*d,p+Vector2(.36,.22)*d]),tint,w,true)
	elif key=="wing" or key=="fold":
		for direction in [-1.,1.]:
			var points:=PackedVector2Array()
			for xy in [Vector2(.025,.28),Vector2(.02,-.04),Vector2(.43,-.41),Vector2(.38,-.14),Vector2(.24,.005),Vector2(.38,-.07),Vector2(.29,.09),Vector2(.16,.16),Vector2(.26,.15),Vector2(.17,.25)]:
				points.append(p+Vector2(xy.x*float(direction),xy.y)*d)
			c.draw_colored_polygon(points,tint)
	elif key=="low":
		c.draw_circle(p+Vector2(.17,-.30)*d,d*.104,tint,true,-1,true)
		for stroke in [[Vector2(.11,-.13),Vector2(-.02,.04),Vector2(-.11,.12),Vector2(.17,.12),Vector2(.20,.35)],[Vector2(.02,-.06),Vector2(.16,.005),Vector2(.33,-.01)],[Vector2(-.07,.12),Vector2(-.23,.30),Vector2(-.33,.30)]]:
			var points:=PackedVector2Array()
			for xy in stroke: points.append(p+xy*d)
			c.draw_polyline(points,tint,w*1.9,true)
	else:
		icon(c,key,p,d,tint)

static func field_disc(c:CanvasItem,p:Vector2,d:float,key:String,caption:="",pressed:=false,primary:=false,disabled:=false):
	var tint:=Color("dadfe39c") if disabled else (GOLD if primary or pressed else PEARL)
	if pressed: d*=.94
	if primary:
		c.draw_arc(p,d*.507,0.,TAU,64,Color("ffd28b60"),9.,true)
	c.draw_texture_rect(HUD_PLATE,Rect2(p-Vector2.ONE*d*.5,Vector2.ONE*d),false,Color(1,1,1,.60 if disabled else 1.))
	if primary or pressed:
		c.draw_arc(p,d*.443,0.,TAU,64,GOLD if primary else tint,4.3 if primary else 2.,true)
		c.draw_arc(p,d*.415,0.,TAU,64,Color("fce0af54"),1.,true)
	if not key.is_empty(): hud_icon(c,key,p,d*(.63 if primary else .58),tint)
	if not caption.is_empty():
		var space:=maxf(116.,d*1.46)
		var px:=19 if d>=55 else 16
		# Outlined labels remain legible against white snow, unlike a whole opaque tile.
		var font:=ThemeDB.fallback_font
		var label:=Words.ui(caption)
		var at:=p+Vector2(-space*.5,d*.5+px*.84)
		c.draw_string_outline(font,at,label,HORIZONTAL_ALIGNMENT_CENTER,space,px,3,Color("111820eb"))
		c.draw_string(font,at,label,HORIZONTAL_ALIGNMENT_CENTER,space,px,PEARL)

static func field_stick(c:CanvasItem,p:Vector2,r:float,v:Vector2,boost:=false):
	c.draw_texture_rect(HUD_PLATE,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(1,1,1,.82))
	for i in 4:
		var d:=Vector2.from_angle(i*PI*.5)
		var k:=p+d*r*.76
		c.draw_polyline(PackedVector2Array([k-d*r*.05-d.orthogonal()*r*.09,k+d*r*.035,k-d*r*.05+d.orthogonal()*r*.09]),Color("eef2ef92"),2.6,true)
	var k:=p+v*r*.52
	c.draw_texture_rect(HUD_PLATE,Rect2(k-Vector2.ONE*r*.40,Vector2.ONE*r*.80),false,Color(1.,1.,1.,.96))
	c.draw_arc(p,r*.98,-1.52,-.30,32,Color("ead6ae65"),2.,true)
	c.draw_arc(p,r*.98,-1.51,-.76+.44*clampf(v.length(),0.,1.),32,GOLD,5. if boost else 3.4,true)
