extends Control
const GOLD:=Color("D8B46C")
const INK:=Color("10161b")
const PAPER:=Color("f7f2e9")
const SMOKE:=Color("b6c6cd")
const PAGES:=[
	["ОБРАТНЫЙ БИЛЕТ","19 эпизодов   /   Час прилива"],
	["Морозов","Семён   ·   Северная"],
	["В пути","Место 07   ·   у окна"],
	["Аурелия","Вера   ·   Биржа"],
	["Синьхай","Цзюнь   ·   Канал"],
	["Ноктис","Рута   ·   Венец"],
	["Атлас","Над облаками"],
	["negrWinter","Godot Engine   /   Спасибо за игру"]
]
var host
var buttons:={}
var safe:=Rect2()
var font:Font
var reader:RichTextLabel
var manual:=false
var pages: Array=[]
var section:=0
var line:=""
var who:=""
var signal_text:=""
var signal_time:=0.
var k:=1.

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font=ThemeDB.fallback_font

static func bounds(canvas:Vector2, window:Vector2, available:Rect2) -> Rect2:
	var full:=Rect2(Vector2.ZERO,canvas)
	if not available.has_area() or window.x<=0. or window.y<=0.: return full
	return full.intersection(Rect2(available.position/window*canvas,available.size/window*canvas))

func notice(text:String):
	signal_text=text
	signal_time=2.
	queue_redraw()

func licenses():
	if not reader:
		reader=RichTextLabel.new()
		add_child(reader)
		reader.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		reader.add_theme_font_size_override("normal_font_size",21)
		reader.add_theme_color_override("default_color",PAPER)
		var engine="Godot Engine "+Engine.get_version_info().string+"\nhttps://godotengine.org/license/\n\n"+Engine.get_license_text()
		pages.append(["Godot Engine · MIT",engine])
		for file in ["OFL.txt","CREDITS.md"]:
			var path:="res://platform/ios_launch/"+str(file)
			if FileAccess.file_exists(path): pages.append([file,FileAccess.get_file_as_string(path)])
		pages.append(["Звуки поездки · CC0 1.0","negrWinter · авторские эффекты PR124. Без голоса игрока.\nhttps://creativecommons.org/publicdomain/zero/1.0/"])
		var credits:="res://assets/environment_sfx/credits.json"
		if FileAccess.file_exists(credits): pages.append(["Звуки среды",FileAccess.get_file_as_string(credits)])
		var components:=""
		for item in Engine.get_copyright_info():
			components+=str(item.name)+"\n"
			for part in item.parts:
				components+="\n".join(part.copyright)+"\n"+part.license+"\n"
			components+="\n"
		pages.append(["Компоненты и встроенные шрифты",components])
		var texts:=Engine.get_license_info()
		for id in texts: pages.append([id,texts[id]])
		var sources=load("res://assets/cinematics_v2/notices.gd").SOURCES
		for path in sources: pages.append([path,sources[path]])
	manual=true
	reader.show()
	page(0)

func page(step:int):
	section=posmod(section+step,pages.size())
	reader.text=pages[section][0]+"\n\n"+pages[section][1]
	reader.scroll_to_line(0)
	queue_redraw()

func close_reader():
	if reader: reader.hide()
	manual=false
	queue_redraw()

func label(pos:Vector2, text:String, px:float, tint:Color, w:float, centered:=false):
	var font_size:=maxi(16,roundi(px*k))
	while font_size>15 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>w: font_size-=1
	draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT,w,font_size,tint)

func button(id:String, box:Rect2, text:String, primary:=false):
	buttons[id]=box
	draw_rect(box,GOLD if primary else Color("10161beb"))
	draw_rect(box,GOLD if primary else Color("78858588"),false,1.3)
	label(Vector2(box.position.x+8,box.get_center().y+7*k),text,21,INK if primary else PAPER,box.size.x-16,true)

func compass(c:Vector2,r:float,turn:float):
	draw_arc(c,r*.84,-PI*.91,PI*.76,92,Color(GOLD,.6),1.5,true)
	for i in 48:
		var ray:=Vector2.UP.rotated(TAU*i/48.)
		draw_line(c+ray*r*(.81 if i%6==0 else .95),c+ray*r,Color(GOLD,1. if i%6==0 else .47),2 if i%6==0 else 1,true)
	for s in [1.,-1.]:
		var axis:Vector2=Vector2.UP.rotated(turn)*s*r
		draw_colored_polygon([c+axis*.8,c+axis.orthogonal()*.14,c-axis*.11],GOLD if s>0 else SMOKE)
		draw_polyline([c+axis*.8,c-axis.orthogonal()*.14,c-axis*.11],GOLD,1.6,true)
	draw_circle(c,r*.068,INK)
	draw_circle(c,r*.03,PAPER)

func _draw():
	buttons.clear()
	if not host: return
	var state:String=host.mode
	var mobile:=OS.has_feature("mobile")
	safe=bounds(size,Vector2(DisplayServer.screen_get_size()),Rect2(DisplayServer.get_display_safe_area())) if mobile else Rect2(Vector2.ZERO,size)
	k=clampf(minf(safe.size.x/610.,safe.size.y/670.),.62,1.7)
	safe=safe.grow(-28*k)
	var c:=safe.get_center()
	var w:=safe.size.x
	var h:=safe.size.y
	var x:=safe.position.x
	var y:=safe.position.y
	var edge:=safe.end
	var full:=Rect2(Vector2.ZERO,size)
	var seconds:float=host.t
	if manual:
		draw_rect(full,INK)
		label(Vector2(x,y+30*k),"О движке и лицензиях     %d / %d"%[section+1,pages.size()],26,GOLD,w)
		reader.position=Vector2(x,y+58*k)
		reader.size=Vector2(w,h-135*k)
		for j in 3:
			button(["prev","next","back"][j],Rect2(x+j*w/3.,edge.y-60*k,w/3.-5,58*k),["‹ Назад","Далее ›","Закрыть"][j])
		return
	if state=="intro":
		draw_rect(full,INK)
		var u:=1. if host.reduced else smoothstep(.0,1.55,seconds)
		compass(c-Vector2(0,54*k),74*k,(1.-u)*-1.45-.23)
		label(c+Vector2(-w/2,94*k),"negrWinter",61,PAPER,w,true)
		draw_line(c+Vector2(-68*k,120*k),c+Vector2(68*k,120*k),GOLD,1.4)
		label(c+Vector2(-w/2,163*k),"О Б Р А Т Н Ы Й    Б И Л Е Т",17,GOLD,w,true)
		label(Vector2(x,edge.y-8*k),"Коснитесь, чтобы пропустить",18,SMOKE,w,true)
	elif state=="menu":
		var panel:=minf(465*k,w)
		draw_rect(Rect2(0,0,x+panel+24*k,size.y),Color("10161bd9"))
		compass(Vector2(x+32*k,y+43*k),30*k,-.22)
		label(Vector2(x+84*k,y+52*k),"negrWinter",36,PAPER,panel-90*k)
		label(Vector2(x,y+121*k),"О Б Р А Т Н Ы Й    Б И Л Е Т",20,GOLD,panel)
		var actions=[["play","Играть"],["continue","Продолжить  ·  "+host.slot_label()],
			["intro","Пропускать заставку  ·  "+("да" if host.no_intro else "нет")],
			["reduce","Меньше движения  ·  "+("да" if host.reduced else "нет")],
			["mute","Звук  ·  "+("выкл." if host.audio.muted else "вкл.")],
			["radio","Радио  ·  "+("выкл." if host.audio.station<0 else host.audio.WAVES[host.audio.station])],
			["levels","Уровни звука и кадр"],["licenses","О движке и лицензиях"]]
		if host.setting:
			actions.clear()
			for bus in host.audio.LEVELS:
				var n:float=host.audio.profile.get_value("mix",bus,1.)
				actions.append([bus,host.audio.LEVELS[bus]+"   ·   "+str(roundi(n*100.))+" %"])
			actions.append(["bars","Кадр 21:9   ·   "+("да" if host.bars else "нет")])
			actions.append(["levels","Готово"])
		var dy:=minf((h-171*k)/actions.size(),73*k)
		for j in actions.size():
			button(actions[j][0],Rect2(x,y+150*k+dy*j,panel,dy-6*k),actions[j][1],j==0)
	elif state=="credits":
		draw_rect(Rect2(0,0,size.x,size.y),Color("10161b94"))
		var index:=clampi(int(seconds/4.),0,PAGES.size()-1)
		var a:=1. if host.reduced else clampf(1.-absf(fposmod(seconds,4.)-2.)*.46,.25,1.)
		draw_rect(Rect2(x,c.y-104*k,w,202*k),Color("10161bc8"))
		label(Vector2(x,c.y-52*k),host.ending_label(),18,GOLD,w,true)
		label(Vector2(x,c.y+10*k),PAGES[index][0],52,Color(PAPER,a),w,true)
		label(Vector2(x,c.y+62*k),PAGES[index][1],25,SMOKE,w,true)
		draw_rect(Rect2(x,edge.y-84*k,w*seconds/32.,2.5*k),GOLD)
		for j in 4:
			button(["pause","fast","licenses","leave"][j],Rect2(x+j*w/4.,edge.y-65*k,w/4.-5,59*k),
				["Дальше" if host.frozen else "Пауза","×1" if host.fast else "×3","Лицензии","Выйти"][j])
	elif state=="scene":
		if host.key=="answer" and seconds>4. and seconds<13. and not host.lens.reduced:
			# A local two-second loop, without spawning a weather system or rewinding the world.
			var cycle:=.5-.5*cos(seconds*PI)
			for i in 34:
				var p:=Vector2(fposmod(i*.618+.035*cycle,1.),fposmod(i*.369+.135*cycle,1.))
				draw_circle(p*size,1.+i%3,Color(PAPER,.37*(1.-smoothstep(11.,13.,seconds))))
		if host.bars and size.x/size.y<2.33 and size.x>size.y:
			var bar:float=(size.y-size.x/2.33)*.5
			draw_rect(Rect2(0,0,size.x,bar),INK)
			draw_rect(Rect2(0,size.y-bar,size.x,bar),INK)
		if not line.is_empty():
			var block:=minf(w,880*k)
			draw_rect(Rect2(c.x-block/2,edge.y-126*k,block,110*k),Color("0b1117ed"))
			draw_rect(Rect2(c.x-block/2,edge.y-126*k,3*k,110*k),GOLD)
			label(Vector2(c.x-block/2+23*k,edge.y-88*k),who,21,GOLD,block-46*k)
			label(Vector2(c.x-block/2+23*k,edge.y-44*k),line,28,PAPER,block-46*k)
		label(Vector2(edge.x-268*k,y+28*k),"Удерживать для пропуска",18,PAPER,268*k,true)
		draw_rect(Rect2(edge.x-268*k,y+42*k,minf(1.,host.hold/.55)*268*k,3*k),GOLD)
	if signal_time>0 and state!="intro":
		var span:=minf(w,425*k)
		draw_rect(Rect2(c.x-span*.5,y+48*k,span,49*k),Color("10161beb"))
		label(Vector2(c.x-span*.5,y+80*k),signal_text,21,GOLD,span,true)
