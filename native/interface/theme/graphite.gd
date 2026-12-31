extends RefCounted
## Shared native Control palette. Never allocate styles in a draw callback.
const GOLD:=Color("d8b46c")
const PAPER:=Color("fff9ed")
const MUTED:=Color("c1c4c6")
const INK:=Color("121417")
const EDGE:=Color("ffffff23")
const ALERT:=Color("ffad91")
const TOUCH:=54.
static var themes:={}

static func box(bg:Color,border:Color=EDGE,radius:=12,line:=1) -> StyleBoxFlat:
	var b:=StyleBoxFlat.new()
	b.bg_color=bg
	b.border_color=border
	b.set_corner_radius_all(radius)
	b.set_border_width_all(line)
	b.content_margin_left=14.
	b.content_margin_right=14.
	return b

static func make(contrast:int=0,text_scale:int=0) -> Theme:
	var key:=contrast*10+text_scale
	if themes.has(key): return themes[key]
	var t:=Theme.new()
	t.default_font=ThemeDB.fallback_font
	t.default_font_size=[18,21,24][clampi(text_scale,0,2)]
	var edge:=Color("c6c6c6") if contrast else EDGE
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var active:bool=state in ["pressed","hover_pressed"]
		var fill:=Color("383021") if active else Color("353739") if state=="hover" else Color("202327f6")
		var s:=box(fill,GOLD if active or state=="focus" else edge,11,2 if state=="focus" else 1)
		if state=="focus": s.draw_center=false
		t.set_stylebox(state,"Button",s)
		var tint:=GOLD if active else Color("a6a7a9") if state=="disabled" else PAPER
		t.set_color("font_"+state+"_color" if state!="normal" else "font_color","Button",tint)
	t.set_color("font_color","Label",PAPER)
	t.set_color("font_color","LineEdit",PAPER)
	t.set_color("font_placeholder_color","LineEdit",MUTED)
	t.set_stylebox("normal","LineEdit",box(Color("17191d"),edge))
	t.set_stylebox("focus","LineEdit",t.get_stylebox("focus","Button"))
	t.set_stylebox("panel","Panel",box(Color("111315f5"),edge,18))
	for part in ["slider","grabber_area","grabber_area_highlight"]:
		var track:=box(Color("575957") if part=="slider" else GOLD,Color.TRANSPARENT,3,0)
		track.set_content_margin_all(3.)
		t.set_stylebox(part,"HSlider",track)
	themes[key]=t
	return t

static func label(parent:Control,copy:String,px:int,tint:=PAPER) -> Label:
	var line:=Label.new()
	line.text=copy
	line.add_theme_font_size_override("font_size",px)
	line.add_theme_color_override("font_color",tint)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(line)
	return line

static func action(parent:Control,copy:String,callback:Callable,active:=false) -> Button:
	var b:=Button.new()
	b.text=copy
	b.focus_mode=Control.FOCUS_ALL
	b.clip_text=true
	b.custom_minimum_size=Vector2(0,TOUCH)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.toggle_mode=active
	b.button_pressed=active
	b.pressed.connect(callback)
	parent.add_child(b)
	return b
