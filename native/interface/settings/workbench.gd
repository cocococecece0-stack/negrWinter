extends "../theme/sheet.gd"
const SECTIONS:={"general":"Общее","controls":"Управление","picture":"Графика","sound":"Звук","world_ops":"Мир и Откат"}
const AREA:={"general":["text_scale","contrast","subtitle","calm","flashes","haptic","heading","dnd"],
	"controls":["camera_sense","aim_sense","button_scale","opacity","assist","invert","autosprint","left","x","y","analog","layout","sway","hold"],
	"picture":["quality","range","fps","shadow","shadow_grade","render","atmosphere","haze"],
	"sound":["audio","music","effects","voices","radio"]}
const RAILS:=[["camera_sense","Обзор",0,100],["aim_sense","Прицел",0,100],["button_scale","Размер кнопок",90,110],["opacity","Непрозрачность",20,100]]
var saved:={}
var draft:={}
var status:=""
var preview:=false
var reporting:=false
var report_scroll:RichTextLabel
var scroll_id:=-1
var report_text:=""
var confirm:=""
var destination:=""
var main:=Rect2()
var left:float
var actor
var panel_source
var previous_scale:=1.
var bind_active:=false
var header_bar:=Rect2()
var footer_bar:=Rect2()
var compass_at:=Vector2.ZERO
var slider_labels:={}
var thumb:Texture2D
var glass_shader:Shader
var detailed_graphics:=true

func boot_only()->bool:
	return is_instance_valid(h) and h.has_method("_active")

const SECTION_ICON:={"general":"settings","controls":"controls","picture":"picture","sound":"access","world_ops":"time"}

func mount(hub,initial:String):
	saved=O.values.duplicate()
	draft=saved.duplicate()
	previous_scale=hub.get_viewport().scaling_3d_scale
	panel_source=hub.host if hub.field else hub.host.touch
	super.mount(hub,initial)

func build():
	self_modulate.a=draft.opacity*.01 if preview else 1.
	h.background.color=Color.TRANSPARENT if preview else Color("14202b66")
	slider_labels.clear()
	header_bar=Rect2()
	footer_bar=Rect2()
	var x:=area.position.x
	var y:=area.position.y
	var w:=area.size.x
	var height:=area.size.y
	left=clampf(w*.235,226.,325.)
	main=Rect2(x+20,y+108,w-40,height-198)
	if reporting:
		var panel:=Rect2(x+18,y+18,w-36,height-103)
		glass_card(panel)
		var body:=RichTextLabel.new()
		report_scroll=body
		scroll_id=-1
		body.position=panel.position+Vector2(16,12)
		body.size=panel.size-Vector2(32,24)
		body.add_theme_color_override("default_color",T.PAPER)
		body.add_theme_font_size_override("normal_font_size",20+O.values.text_scale)
		body.text=report_text
		body.selection_enabled=true
		add_child(body)
		var bottom:=area.end.y-70
		skin_button("report_close","Назад",Rect2(x+20,bottom,142,52))
		skin_button("refresh_report","Обновить",Rect2(x+174,bottom,160,52))
		if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			skin_button("copy_report","Копировать отчёт",Rect2(area.end.x-275,bottom,255,52),true)
		message=text(status,Rect2(x+346,bottom,w-635,52),18,T.GOLD)
		return
	if confirm!="":
		var r:=Rect2(area.get_center()-Vector2(353,129),Vector2(706,258))
		glass_card(r)
		var dirty:=confirm=="discard"
		text("Сохранить изменения?" if dirty else "Подтвердить действие",Rect2(r.position+Vector2(27,16),Vector2(650,50)),26,T.GOLD)
		text("Без сохранения вернутся предыдущие значения." if dirty else confirm,Rect2(r.position+Vector2(27,74),Vector2(650,78)),20,T.PAPER,true)
		for i in (3 if dirty else 2):
			skin_button(["accept","discard","stay"][i] if dirty else ["keep","danger"][i],["Сохранить","Не сохранять","Отмена"][i] if dirty else ["Отмена","Подтвердить"][i],Rect2(r.position.x+23+i*221,r.end.y-82,211,60),i==0)
		return
	if preview:
		left=w*.55
		main=Rect2(x+left+24,y+82,w-left-50,height-174)
		rectangle(Rect2(x+left,y,w-left,height),Color("161d24f5"))
		text("Предпросмотр HUD",Rect2(main.position.x,y+8,main.size.x-138,63),25)
		skin_button("preview","Назад",Rect2(main.end.x-120,y+12,120,54))
	else:
		header_bar=Rect2(x,y,w,66)
		footer_bar=Rect2(x,area.end.y-72,w,72)
		compass_at=Vector2(-100,-100)
		text("negrWinter",Rect2(x+12,y+4,165,54),26,T.GOLD)
		text("НАСТРОЙКИ",Rect2(x+190,y+4,230,54),23,T.PAPER)
		var back:=skin_button("back","Назад",Rect2(area.end.x-124,y+7,111,46))
		mark(back,"back",18)
		fit_caption(back,19+O.values.text_scale,32)
		left=clampf(w*.22,198.,292.)
		var top:=y+84.
		var gap:=11.
		var nav_h:=minf(61.,(height-180.-gap*4)/5.)
		var index:=0
		for key in SECTIONS:
			var entry:=skin_button(key,SECTIONS[key],Rect2(x+12,top+index*(nav_h+gap),left-18,nav_h),false,active==key)
			entry.alignment=HORIZONTAL_ALIGNMENT_LEFT
			mark(entry,SECTION_ICON[key],22)
			fit_caption(entry,20+O.values.text_scale,32)
			index+=1
		main=Rect2(x+left+14,top,w-left-30,height-180)
		# All frosted cards sample the same screen copy. No full-viewport
		# blur passes or per-card copies. A single immutable mip chain.
		if DisplayServer.get_name()!="headless":
			var copy:=BackBufferCopy.new()
			copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
			add_child(copy)

	match active:
		"controls": controls()
		"sound": audio()
		"picture":
			if detailed_graphics: graphics()
			else: graphics_cards()
		"world_ops": world_ops()
		_: general()
	if active!="world_ops":
		if preview:
			var cell:=(main.size.x-20.)/3.
			for i in 3:
				skin_button(["undo","reset","apply"][i],["Вернуть","По умолчанию","Применить"][i],Rect2(main.position.x+i*(cell+10.),area.end.y-65,cell,54),i==2)
		else:
			var bx:=main.position.x
			var cell:=minf(143.,(main.size.x-32.)/5.)
			skin_button("reset","Сбросить",Rect2(bx,area.end.y-60,cell,49))
			var apply_btn:=skin_button("apply","Применить",Rect2(bx+cell+8,area.end.y-60,cell,49),draft!=saved)
			apply_btn.disabled=draft==saved
			skin_button("undo","Вернуть",Rect2(bx+2*(cell+8),area.end.y-60,cell,49))
			if active=="general":
				skin_button("diagnostics","Отчёт",Rect2(bx+3*(cell+8),area.end.y-60,cell,49))
			if active=="picture":
				skin_button("graphics_more","Пресеты" if detailed_graphics else "Тени / масштаб",Rect2(bx+3*(cell+8),area.end.y-60,cell,49))
			var resume:=skin_button("resume","В меню" if h.root_page=="title" else "Продолжить",Rect2(area.end.x-cell-8,area.end.y-60,cell,49),false,true)
			fit_caption(resume,20+O.values.text_scale,0)
	else:
		skin_button("resume","В меню" if h.root_page=="title" else "Продолжить",Rect2(area.end.x-158,area.end.y-60,145,49),false,true)

	message=text(status,Rect2(main.position.x,main.end.y+5,main.size.x,29),16,T.GOLD)

func glass_card(r:Rect2):
	if DisplayServer.get_name()!="headless":
		if not glass_shader:
			glass_shader=Shader.new()
			glass_shader.code="""shader_type canvas_item;
render_mode unshaded;
uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 card_size = vec2(1.0);
void fragment() {
	vec2 q=abs(UV*card_size-card_size*0.5)-(card_size*0.5-vec2(14.0));
	float edge=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-14.0;
	float mask=1.0-smoothstep(-0.6,0.8,edge);
	vec3 blur=textureLod(behind,SCREEN_UV,2.5).rgb;
	COLOR=vec4(mix(blur,vec3(0.11,0.15,0.19),0.76),mask*0.96);
}"""
		var frosted:=ColorRect.new()
		frosted.mouse_filter=MOUSE_FILTER_IGNORE
		var material:=ShaderMaterial.new()
		material.shader=glass_shader
		material.set_shader_parameter("card_size",r.size)
		frosted.material=material
		add_child(frosted)
		frosted.position=r.position
		frosted.size=r.size
	var pane:=Panel.new()
	pane.mouse_filter=MOUSE_FILTER_IGNORE
	var style:=T.box(Color.TRANSPARENT if DisplayServer.get_name()!="headless" else Color("26333ee0"),Color("a8bbc65c"),15,1)
	style.shadow_color=Color("05090e69")
	style.shadow_size=5
	style.shadow_offset=Vector2(0,3)
	pane.add_theme_stylebox_override("panel",style)
	add_child(pane)
	pane.position=r.position
	pane.size=r.size

func skin_button(id:String,value:String,r:Rect2,gold:=false,selected:=false) -> Button:
	var node:=btn(id,value,r,gold or selected)
	node.custom_minimum_size.y=minf(T.TOUCH,r.size.y)
	node.size=r.size
	fit_caption(node,21+O.values.text_scale,0)
	var normal:=T.box(Color("1f2a34cf"),Color("a8bbc64d"),10,1)
	if gold:
		normal=T.box(Color("d8b46c"),Color("fff0c0bb"),10,2)
		normal.shadow_color=Color("d8b46c4f")
		normal.shadow_size=5
	elif selected:
		normal=T.box(Color("d8b46c30"),Color("d8b46c91"),10,2)
		node.add_theme_color_override("font_color",T.GOLD)
	for state in ["normal","pressed","hover","hover_pressed"]:
		var st:=normal.duplicate() as StyleBoxFlat
		if state=="hover": st.bg_color=st.bg_color.lightened(.10)
		if state=="pressed": st.bg_color=st.bg_color.darkened(.12)
		node.add_theme_stylebox_override(state,st)
		node.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("251d15") if gold else (T.GOLD if selected else T.PAPER))
	node.add_theme_stylebox_override("focus",T.box(Color.TRANSPARENT,Color("d8b46c60"),10,1))
	node.add_theme_color_override("font_focus_color",Color("251d15") if gold else T.PAPER)
	return node

func fit_caption(node:Button,wanted:int,reserve:float):
	var width:=maxf(15.,node.size.x-30.-reserve)
	var font:=node.get_theme_font("font")
	var px:=wanted
	while px>12 and font.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px-=1
	node.add_theme_font_size_override("font_size",px)

func segmented(r:Rect2,ids:Array,names:Array,chosen:int):
	var outer:=Panel.new()
	outer.mouse_filter=MOUSE_FILTER_IGNORE
	outer.add_theme_stylebox_override("panel",T.box(Color("15202b8b"),Color("bfcbd471"),12,1))
	add_child(outer)
	outer.position=r.position
	outer.size=r.size
	var cw:=(r.size.x-10.)/ids.size()
	for i in ids.size():
		var item:=skin_button(ids[i],names[i],Rect2(r.position.x+5+i*cw,r.position.y+5,cw-3,r.size.y-10),chosen==i)
		if i!=chosen:
			for state in ["normal","pressed","hover","hover_pressed"]:
				item.add_theme_stylebox_override(state,T.box(Color("28343b55"),Color.TRANSPARENT,8,0))
				item.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",T.MUTED)
		fit_caption(item,24+O.values.text_scale,0)

func card_title(r:Rect2,caption:String):
	glass_card(r)
	text(caption,Rect2(r.position+Vector2(18,12),Vector2(r.size.x-36,38)),28,T.PAPER)

func horizontal_rail(id:String,r:Rect2,value:float,low:float,high:float,step_value:float,label:String):
	var node:=HSlider.new()
	node.min_value=low
	node.max_value=high
	node.step=step_value
	node.value=value
	node.scrollable=false
	node.focus_mode=FOCUS_ALL
	node.accessibility_name=label
	var track:=T.box(Color("17212b"),Color("99adb760"),4,1)
	track.set_content_margin_all(4)
	node.add_theme_stylebox_override("slider",track)
	var fill:=T.box(Color("d8b46c"),Color("ffe2aa9f"),4,1)
	fill.set_content_margin_all(4)
	node.add_theme_stylebox_override("grabber_area",fill)
	node.add_theme_stylebox_override("grabber_area_highlight",fill)
	if not thumb:
		var image:=Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30"><circle cx="15" cy="15" r="13" fill="#25333e" stroke="#e5c68a" stroke-width="2"/><circle cx="15" cy="15" r="9" fill="#d8b46c" stroke="#fff0bf" stroke-width="1.5"/></svg>',1.)
		thumb=ImageTexture.create_from_image(image)
	for part in ["grabber","grabber_highlight","grabber_disabled"]: node.add_theme_icon_override(part,thumb)
	add_child(node)
	node.position=r.position
	node.size=r.size
	node.value_changed.connect(func(n): slide(id,n))
	rails[id]=node
	return node

func toggle_art(id:String,caption:String,r:Rect2,on:bool):
	var item:=skin_button(id,caption,r)
	item.alignment=HORIZONTAL_ALIGNMENT_LEFT
	fit_caption(item,20+O.values.text_scale,66)
	for state in ["normal","pressed","hover","hover_pressed"]:
		item.add_theme_stylebox_override(state,T.box(Color.TRANSPARENT,Color.TRANSPARENT,1,0))
	item.accessibility_name=caption+(" — включено" if on else " — выключено")
	var sw:=Panel.new()
	sw.mouse_filter=MOUSE_FILTER_IGNORE
	sw.add_theme_stylebox_override("panel",T.box(Color("d8b46c") if on else Color("465565"),Color("e7d1a0"),18,1))
	item.add_child(sw)
	sw.position=Vector2(r.size.x-55,(r.size.y-28)*.5)
	sw.size=Vector2(54,28)
	var knob:=Panel.new()
	knob.mouse_filter=MOUSE_FILTER_IGNORE
	knob.add_theme_stylebox_override("panel",T.box(Color("fffaf0"),Color.TRANSPARENT,13,0))
	sw.add_child(knob)
	knob.position=Vector2(30 if on else 3,3)
	knob.size=Vector2(22,22)
func controls():
	var length:=minf(66.,(main.size.y-205.)/4.)
	for i in 4:
		var spec:Array=RAILS[i]
		slider(spec[0],spec[1],draft[spec[0]],spec[2],spec[3],Rect2(main.position.x,main.position.y+i*length,main.size.x,length))
	var y:=main.position.y+4.*length+8
	var col:=(main.size.x-16.)/3.
	if preview:
		text("Изменения видны только в примере.\nКасания не передаются герою.",Rect2(main.position.x,y+28,main.size.x,86),18,T.MUTED,true)
		return
	for i in 3:
		btn("assist"+str(i),["Прицел выкл.","Помощь","Полный"][i],Rect2(main.position.x+i*(col+8),y,col,55),i==draft.assist)
	for i in 3:
		var k:String=["invert","autosprint","left"][i]
		btn(k,["Инверсия Y","Автобег","Левша"][i]+flag(k),Rect2(main.position.x+i*(col+8),y+62,col,55),draft[k]!=0)
	btn("preview","Предпросмотр HUD" if not boot_only() else "Предпросмотр в игре",Rect2(main.position.x,y+124,col*2+8,55),true,not boot_only())
	btn("analog","Руль"+flag("analog"),Rect2(main.position.x+2*(col+8),y+124,col,55))

func flag(key:String) -> String:
	return "  ·  вкл" if draft[key] else "  ·  выкл"

func general():
	var names:=["Шрифт","Контраст","Субтитры","Меньше движения","Меньше вспышек","Вибрация","По курсу","Не беспокоить"]
	var w:=(main.size.x-14.)*.5
	var rh:=minf(92.,(main.size.y-44.)/4.)
	for i in 8:
		var k:String=AREA.general[i]
		var val:String=["Обычный","Крупнее","Крупный"][draft[k]] if k in ["text_scale","subtitle"] else flag(k)
		var supported:bool=k!="flashes" and (k!="haptic" or OS.has_feature("mobile"))
		btn(k,names[i]+("  ·  " if k in ["text_scale","subtitle"] else "")+(val if supported else "  ·  недоступно"),Rect2(main.position.x+i%2*(w+14),main.position.y+floori(i/2.)*rh,w,rh-11.),false,supported)

func graphics_cards():
	var fwd:=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("--touch")
	var q:int=draft.quality
	if q<0:q=preload("../../morozov_visual_profile.gd").selected() if h.field else h.game.quality
	var cw:=(main.size.x-24.)/3.
	var ch:=(main.size.y-15.)/2.
	var cards:Array[Rect2]=[]
	for i in 6:cards.append(Rect2(main.position.x+i%3*(cw+12),main.position.y+floori(i/3.)*(ch+15),cw,ch))
	for i in 3:
		var p:Rect2=cards[i]
		var id:int=[2,0,1][i]
		glass_card(p)
		var title_copy:String=["Низкий","Баланс","PC Ultra" if fwd else "Mobile High"][i]
		var choice:=skin_button("quality"+str(id),title_copy,p,false,q==id)
		choice.text=""
		choice.accessibility_name=title_copy
		var glyph:=TextureRect.new()
		glyph.texture=preload("../symbols.gd").get_icon("picture")
		glyph.modulate=T.GOLD if q==id else T.MUTED
		glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(glyph)
		glyph.position=p.position+Vector2(18,15)
		glyph.size=Vector2(36,32)
		var heading:=text(title_copy,Rect2(p.position.x+18,p.position.y+49,cw-36,35),22,T.GOLD if q==id else T.PAPER)
		var caption:String=["80% · без теней","85% · лимит 30" if O.Profile.mobile() else "100% · MSAA 2×","100% · MSAA 4×"][i]
		text(caption,Rect2(p.position.x+18,p.end.y-63,cw-36,55),17,T.MUTED,true)
	for i in range(3,6):glass_card(cards[i])
	var distance:Rect2=cards[3]
	text("Дальность",Rect2(distance.position+Vector2(13,8),Vector2(cw-26,42)),20)
	horizontal_rail("range",Rect2(distance.position.x+15,distance.end.y-61,cw-30,44),draft.range,45,100,1,"Дальность прорисовки")
	slider_labels.range=text(range_label(draft.range),Rect2(distance.position.x+14,distance.position.y+49,cw-28,29),17,T.GOLD)
	var fps:Rect2=cards[4]
	text("Кадры 30 / 60",Rect2(fps.position+Vector2(13,8),Vector2(cw-26,42)),20)
	var rate:int=int(ProjectSettings.get_setting_with_override("application/run/max_fps")) if draft.fps==0 else O.RATE[draft.fps]
	segmented(Rect2(fps.position.x+12,fps.end.y-66,cw-24,55),["fps1","fps2"],["30","60"],[30,60].find(rate))
	text("Лимит: "+(str(rate)+" FPS" if rate>0 else "Системный"),Rect2(fps.position.x+13,fps.position.y+49,cw-26,29),16,T.MUTED)
	var weather:Rect2=cards[5]
	text("Погода и дымка",Rect2(weather.position+Vector2(13,8),Vector2(cw-26,42)),20)
	var rh:=maxf(36.,minf(47.,(ch-47)*.5))
	toggle_art("atmosphere","Осадки",Rect2(weather.position.x+10,weather.position.y+51,cw-20,rh),bool(draft.atmosphere))
	toggle_art("haze","Атмосфера",Rect2(weather.position.x+10,weather.position.y+51+rh,cw-20,rh),bool(draft.haze))

func graphics():
	var fwd:=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("--touch")
	var q:int=draft.quality
	if q<0: q=preload("../../morozov_visual_profile.gd").selected() if h.field else h.game.quality
	var col:=(main.size.x-24.)*.5
	var rh:=(main.size.y-28.)/3.
	var cards:=[]
	for i in 6: cards.append(Rect2(main.position.x+i%2*(col+24),main.position.y+floori(i/2.)*(rh+14),col,rh))
	var titles:=["Пресет качества","Дальность прорисовки","Кадры в секунду","Качество теней","Масштаб рендера","Погода и дымка"]
	for i in 6: card_title(cards[i],titles[i])
	var first:Rect2=cards[0]
	segmented(Rect2(first.position.x+18,first.end.y-69,first.size.x-36,60),["quality2","quality0","quality1"],["Низкие","Баланс","PC Ultra" if fwd else "Mobile High"],[2,0,1].find(q))
	var distance:Rect2=cards[1]
	horizontal_rail("range",Rect2(distance.position.x+22,distance.end.y-62,distance.size.x-158,49),draft.range,45,100,1,"Дальность прорисовки")
	slider_labels.range=text(range_label(draft.range),Rect2(distance.end.x-127,distance.end.y-62,110,49),18,T.GOLD)
	slider_labels.range.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	slider_labels.range.add_theme_font_size_override("font_size",21)
	var fps:Rect2=cards[2]
	var rate:int=Engine.max_fps if draft.fps==0 else O.RATE[draft.fps]
	segmented(Rect2(fps.position.x+18,fps.end.y-69,fps.size.x-36,60),["fps1","fps2"],["30 FPS","60 FPS"],[30,60].find(rate))
	var shadow:Rect2=cards[3]
	segmented(Rect2(shadow.position.x+6,shadow.end.y-69,shadow.size.x-12,60),["no_shadow","shadow0","shadow1","shadow2"],["Выкл","Низкое","Среднее","Высокое"],0 if draft.shadow==1 or (draft.shadow==0 and q==2) else draft.shadow_grade+1)
	var render:Rect2=cards[4]
	horizontal_rail("render_slider",Rect2(render.position.x+22,render.end.y-62,render.size.x-148,49),roundi(O.RES[draft.render]*100),70,100,5,"Масштаб рендера")
	var percent:=skin_button("render","%d%%"%roundi(O.RES[draft.render]*100),Rect2(render.end.x-112,render.end.y-62,94,49))
	percent.add_theme_color_override("font_color",T.GOLD)
	percent.add_theme_font_size_override("font_size",21)
	slider_labels.render=percent
	var weather:Rect2=cards[5]
	var half:=(weather.size.x-52.)*.5
	toggle_art("atmosphere","Осадки",Rect2(weather.position.x+15,weather.end.y-65,half,53),bool(draft.atmosphere))
	toggle_art("haze","Атмосфера",Rect2(weather.position.x+half+36,weather.end.y-65,half,53),bool(draft.haze))

func range_label(v:int)->String:
	return "Высокая" if v>=85 else "Средняя" if v>=65 else "Низкая"

func render_index(value:float)->int:
	var closest:=0
	for i in O.RES.size():
		if absf(O.RES[i]*100.-value)<absf(O.RES[closest]*100.-value): closest=i
	return closest

func audio():
	var rh:=minf(75.,(main.size.y-48.)/5.)
	for i in 5:
		var k:String=AREA.sound[i]
		var line:String=["Общая громкость","Музыка","Эффекты","Голоса","Радио"][i]
		var box:=Rect2(main.position.x,main.position.y+i*rh,main.size.x,rh)
		if boot_only() or i==0 or AudioServer.get_bus_index(k.capitalize())>0:
			slider(k,line,draft[k]*25 if i==0 else draft[k],0,100,box)
			if i==0: rails[k].step=25
		else: btn(k,line+"   ·   Канал недоступен",box.grow(-4.),false,false)

func world_ops():
	var copy:=["Сохранить точку","Вернуться к контрольной точке","Откатить сектор","Эхо   ·   Только просмотр","Макро-Откат   ·   Не подключён"]
	var rh:=minf(78.,(main.size.y-64.)/5.)
	for i in 5:
		btn(["checkpoint","restore","sector","echo","macro"][i],copy[i],Rect2(main.position.x,main.position.y+i*rh,main.size.x,rh-9.),false,(i==3 and not boot_only()) or (h.field and not h.host.chart.aboard and i<3))
	text("Возврат и Откат требуют подтверждения. Просмотр Эха не меняет мир.",Rect2(main.position.x,main.end.y-50,main.size.x,38),16,T.MUTED,true)

func _draw():
	if not preview:
		if header_bar.has_area():
			draw_line(Vector2(header_bar.position.x,header_bar.end.y),Vector2(header_bar.end.x,header_bar.end.y),Color("c6d1db66"),1.,true)
			draw_line(Vector2(footer_bar.position.x,footer_bar.position.y),Vector2(footer_bar.end.x,footer_bar.position.y),Color("c6d1db66"),1.,true)
			draw_arc(compass_at,22.,0.,TAU,64,T.GOLD,1.5,true)
			for i in 4:
				var v:=Vector2.from_angle(i*PI*.5)
				draw_colored_polygon(PackedVector2Array([compass_at+v*31.,compass_at+v.orthogonal()*5.,compass_at-v*2.,compass_at-v.orthogonal()*5.]),T.GOLD)
			draw_circle(compass_at,4.,T.GOLD)
		return
	var region:=Rect2(area.position,Vector2(left-22,area.size.y))
	var d:=float(draft.button_scale)*.01
	var q:=region.position+Vector2(25,20)
	var point:=region.end-Vector2(109,125)
	var origin:=Vector2(region.position.x+139,point.y)
	if draft.left:
		var swap:=point.x
		point.x=origin.x
		origin.x=swap
	var tint:=Color(T.GOLD,.84)
	if not h.field:
		preload("../hud/readout.gd").courier(self,q,h.game,panel_source.radar if panel_source else null)
	else:
		Glass.player(self,q,"Курьер",clampf((h.game.mission.stage+1)/4.,0.,1.),h.host.chart.goal_name,h.host.chart.chapter)
	if region.size.x>600.:
		var map=h.host.chart if h.field else (panel_source.radar if panel_source else null)
		if map: map.draw(self,q+Vector2(489,82),80.,map.eye,map.span)
	Glass.stick(self,origin,94*d,Vector2.ZERO)
	Glass.disc(self,point,115*d,"jump",false,true)
	for at in [origin,point]:
		var box:=Rect2(at-Vector2.ONE*107*d,Vector2.ONE*214*d)
		for i in 4:
			var a:=box.position+box.size*Vector2([0,1,1,0][i],[0,0,1,1][i])
			var b:=box.position+box.size*Vector2([1,1,0,0][i],[0,1,1,0][i])
			draw_dashed_line(a,b,tint,2.,9.)
		Glass.text(self,at-Vector2(125,132),("Движение" if at==origin else "Действие")+"   ·   %d %%"%draft.button_scale,250,18,T.GOLD,true)

func preview_scale() -> void:
	var chosen:int=draft.quality
	if chosen<0: chosen=O.Profile.selected() if h.field else h.game.quality
	var factor:=1. if boot_only() or chosen!=O.QUALITY.FAST else .8
	get_viewport().scaling_3d_scale=factor*O.RES[draft.render]

func slide(key:String,value:float):
	if key=="render_slider":
		draft.render=render_index(value)
		if rails.has(key):
			rails[key].set_value_no_signal(roundi(O.RES[draft.render]*100))
		preview_scale()
		if slider_labels.has("render"): slider_labels.render.text="%d%%"%roundi(O.RES[draft.render]*100)
	elif key=="range":
		draft.range=roundi(value)
		if slider_labels.has("range"): slider_labels.range.text=range_label(draft.range)
	else: draft[key]=roundi(value/25.) if key=="audio" else roundi(value)
	if preview:
		self_modulate.a=draft.opacity*.01
		queue_redraw()
	if message: message.text="Есть несохранённые изменения" if draft!=saved else ""
	if items.has("apply"):items.apply.disabled=draft==saved

func select(next:String):
	active=next
	rebuild()

func save() -> bool:
	O.values=draft.duplicate()
	if not O.persist():
		O.values=saved.duplicate()
		status="Не удалось записать настройки"
		return false
	saved=draft.duplicate()
	h.apply()
	if boot_only(): O.prepare_mobile(get_viewport())
	previous_scale=get_viewport().scaling_3d_scale
	status="Сохранено"
	return true

func undo():
	O.values=saved.duplicate()
	draft=saved.duplicate()
	get_viewport().scaling_3d_scale=previous_scale
	status="Изменения отменены"

func leave(next:String):
	if next=="resume" and h.root_page=="title":
		h.go("title")
		return
	if next=="resume" and h.root_page!="title":
		h.close()
		if h.field and h.host.sheet!="": h.host.close()
	elif next=="back": close()
	else: select(next)

func handle(e:InputEvent)->bool:
	if reporting and is_instance_valid(report_scroll):
		if e is InputEventScreenTouch:
			if e.index==scroll_id and (not e.pressed or e.canceled):
				scroll_id=-1
				return true
			if scroll_id<0 and e.pressed and not e.canceled and report_scroll.get_global_rect().has_point(e.position):
				scroll_id=e.index
				return true
		elif e is InputEventScreenDrag and e.index==scroll_id:
			report_scroll.get_v_scroll_bar().value-=e.relative.y
			return true
	return super.handle(e)

func suspend():
	scroll_id=-1
	super.suspend()

func back():
	if reporting:
		reporting=false
		report_text=""
		status=""
		rebuild()
	elif confirm!="":
		confirm=""
		rebuild()
	elif preview:
		preview=false
		rebuild()
	elif active!="general": choose("general")
	else: choose("back")

func choose(key:String):
	status=""
	if key in ["diagnostics","refresh_report"]:
		reporting=true
		report_text=O.Diagnostics.report()
		rebuild()
		return
	if reporting:
		if key=="copy_report" and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(report_text)
			message.text="Скопировано"
		else: back()
		return
	if key=="back" and (preview or active!="general" or confirm!=""):
		back()
		return
	if key in SECTIONS or key in ["back","resume"]:
		if key==active: return
		if draft!=saved:
			confirm="discard"
			destination=key
			rebuild()
		else: leave(key)
		return
	match key:
		"accept","discard":
			if key=="accept":
				if not save(): rebuild(); return
			else: undo()
			confirm=""
			leave(destination)
			return
		"apply": save()
		"undo": undo()
		"stay","keep": confirm=""
		"reset":
			var initial:=O.defaults()
			for k in AREA[active]: draft[k]=initial[k]
			if active=="picture":
				preview_scale()
			if active=="controls":
				for k in ["x","y","invert","camera_sense"]: O.values[k]=draft[k]
			status="Стандартные значения до применения"
		"no_shadow": draft.shadow=1
		"graphics_more": detailed_graphics=not detailed_graphics
		"preview":
			if not boot_only():preview=not preview
		"checkpoint","restore","sector":
			destination=key
			confirm={"checkpoint":"Заменить контрольную точку текущим состоянием?","restore":"Вернуть состояние предметов к записанной точке?","sector":"Отменить все изменения предметов сектора после контрольной точки?"}[key]
		"danger":
			confirm=""
			if not h.field or h.host.chart.aboard: return
			var field=h.host
			var op:String={"checkpoint":"SAVE","restore":"RESTORE","sector":"SECTOR"}[destination]
			h.close()
			field.choose(op)
			if op!="SAVE": field.choose("YES")
			return
		"echo":
			h.go("echo")
			return
		"range": draft.range=45 if draft.range>=100 else mini(100,draft.range+15)
		"fps": draft.fps=(draft.fps+1)%3
		"quality":
			var q:int=draft.quality
			if q<0: q=preload("../../morozov_visual_profile.gd").selected() if h.field else h.game.quality
			O.preset(draft,(q+1)%3)
		"render":
			draft.render=(draft.render+1)%O.RES.size()
			preview_scale()
		_:
			if key.begins_with("quality") and key.length()==8:
				O.preset(draft,key.right(1).to_int())
				preview_scale()
			elif key.begins_with("fps") and key.length()==4: draft.fps=key.right(1).to_int()
			elif key.begins_with("shadow") and key.length()==7:
				draft.shadow_grade=key.right(1).to_int()
				draft.shadow=2
			elif key.begins_with("assist"): draft.assist=key.right(1).to_int()
			elif draft.has(key): draft[key]=(draft[key]+1)%O.maximum(key)
			if key=="invert": O.values.invert=draft.invert
	rebuild()

func dispose():
	undo()
	super.dispose()
