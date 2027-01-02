extends Control
const O=preload("res://native/interface/options.gd")
const S=preload("res://native/interface/session.gd")
const T=preload("res://native/interface/theme/graphite.gd")
const Glass=preload("res://native/mobile/skin.gd")
const Entry=preload("entry.gd")
var shell
var preview_world:Node3D
var surface:Control
var root_page:="title"
var page:="title"
var buttons:={}
var field:=false
var game
var host
var touch=null
var quality:=0
var background:ColorRect
var face:Control
var notice:Label
var selected_slot:=-1
var status_text:=""
var touch_id:=-1
var touch_key:=""
var touch_origin:=Vector2.ZERO
var active_record:={}
var fade_gradient:TextureRect

func _ready():
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    mouse_filter=MOUSE_FILTER_PASS
    game=self
    host=self
    O.load_once()
    quality=O.values.quality if O.values.quality>=0 else preload("res://native/morozov_visual_profile.gd").selected()
    if not OS.get_cmdline_user_args().has("--no-title-3d"):
        # Dynamic load after the first painted BootShell. No heavy imports in
        # the startup PackedScene closure and no dependency on gameplay.
        preview_world=load("res://native/core/boot/title_preview.gd").new()
        preview_world.name="TitleScenicSet"
        if shell and shell.delivery:
            preview_world.plates=preload("../packs/plates.gd").pair(shell.delivery.store)
        add_child(preview_world)
        if shell and shell.delivery and shell.delivery.store.state=="verify" and shell.delivery.store.candidate.get("plates",false):
            shell.delivery.changed.connect(_on_plates)
    background=ColorRect.new()
    background.color=Color.TRANSPARENT
    background.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    face=Control.new()
    face.mouse_filter=MOUSE_FILTER_PASS
    add_child(face)
    face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    resized.connect(_layout)
    apply()
    go("title")

# Never delay the title for verification. Only rebind this scene's own
# bundled pair, and only if both verified plates are available together.
func _on_plates(dto:Dictionary):
    if not is_inside_tree() or not is_instance_valid(preview_world):return
    if dto.state not in ["active","failed","unavailable"]:return
    shell.delivery.changed.disconnect(_on_plates)
    if dto.state!="active":return
    var pair:=preload("../packs/plates.gd").pair(shell.delivery.store,preview_world.terrain)
    if pair.is_empty():return
    preview_world.plates=pair
    preview_world.terrain.set_shader_parameter("grit",pair.color)
    preview_world.terrain.set_shader_parameter("grit_normal",pair.normal)

func apply():
    quality=O.values.quality if O.values.quality>=0 else preload("res://native/morozov_visual_profile.gd").selected()
    Engine.max_fps=int(ProjectSettings.get_setting_with_override("application/run/max_fps")) if O.values.fps==0 else O.RATE[O.values.fps]
    AudioServer.set_bus_mute(0,O.values.audio==0)
    AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.001,O.values.audio*.25)))
    # This scenic set stays light; quality/shadow/streaming get their normal
    # application at the next actual world entry, not by spawning that world.
    if preview_world and preview_world.snow:
        preview_world.snow.visible=bool(O.values.atmosphere)
    get_viewport().scaling_3d_scale=O.RES[O.values.render]

func _active()->Dictionary:
    var header=Entry.active_header()
    if header.error!=OK:return {"state":"blocked"}
    return S.inspect(header.slot)

func go(next:String):
    if is_instance_valid(surface):
        surface.dispose()
        surface=null
    touch_key=""
    touch_id=-1
    page=next
    face.visible=next!="settings"
    background.color=Color.TRANSPARENT
    if next=="settings":
        surface=load("res://native/interface/settings/workbench.gd").new()
        surface.mount(self,"picture")
    else: _layout()

func close():go("title")

func _layout():
    if not face or page=="settings":return
    for child in face.get_children():
        face.remove_child(child)
        child.queue_free()
    buttons.clear()
    var safe:=Glass.bounds(size)
    var x:=safe.position.x+safe.size.x*.055
    var y:=safe.position.y+safe.size.y*.218
    var w:=minf(safe.size.x*.39,540.)
    var unit:=clampf(safe.size.y/700.,.79,1.15)
    var ramp:=Gradient.new()
    ramp.offsets=PackedFloat32Array([0.,.47,1.])
    ramp.colors=PackedColorArray([Color("111b29f1"),Color("1421309f"),Color("101c2900")])
    var tex:=GradientTexture2D.new()
    tex.gradient=ramp
    tex.width=384
    tex.height=2
    fade_gradient=TextureRect.new()
    fade_gradient.texture=tex
    fade_gradient.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    fade_gradient.mouse_filter=MOUSE_FILTER_IGNORE
    face.add_child(fade_gradient)
    fade_gradient.position=Vector2.ZERO
    fade_gradient.size=Vector2(size.x*.72,size.y)
    line("negrWinter",Rect2(x,y-41*unit,w,91*unit),clampi(int(76*unit),54,90),T.PAPER)
    var rule:=ColorRect.new()
    rule.color=T.GOLD
    rule.mouse_filter=MOUSE_FILTER_IGNORE
    face.add_child(rule)
    rule.position=Vector2(x,y+47*unit)
    rule.size=Vector2(w*.89,2*unit)
    var at:=y+76*unit
    var step:=54*unit
    active_record=_active()
    if shell and shell.launcher.blocked():
        var action:String=shell.launcher.action()
        line("Морозов",Rect2(x,at,w,step),26,T.GOLD)
        status_text=shell.launcher.message()
        notice=line(status_text,Rect2(x,at+step,w,step),18,T.PAPER)
        item("download",action,Rect2(x,at+step*2,w,step),not action.is_empty())
        return
    if page=="title":
        item("continue","Продолжить",Rect2(x,at,w,step),active_record.state=="ok")
        item("new","Новая игра",Rect2(x,at+step,w,step))
        item("settings","Настройки",Rect2(x,at+step*2,w,step))
        if not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("--touch"):
            item("exit","Выход",Rect2(x,at+step*3,w,step))
        var small:=item("slots","Сохранения   ·   Другие разделы",Rect2(x,safe.end.y-80*unit,w,40*unit))
        small.add_theme_font_size_override("font_size",17)
    elif page=="new":
        selected_slot=S.vacant() if selected_slot<0 else selected_slot
        line("Новая история",Rect2(x,at,w,step),28,T.GOLD)
        line("Отдельный слот %02d"%(selected_slot+1) if selected_slot>=0 else "Нет свободных слотов",Rect2(x,at+step,w,step),20,T.PAPER)
        item("confirm","Начать",Rect2(x,at+step*2,w,step),selected_slot>=0)
        item("back","Назад",Rect2(x,at+step*3,w,step))
    elif page=="slots":
        for i in S.MAX_SLOTS:
            var rec:=S.inspect(i)
            var label_text: String={"ok":rec.city,"empty":"Свободен","backup":"Резервная копия","broken":"Повреждён","incompatible":"Другая версия"}.get(rec.state,"")
            var row_h:=38*unit
            var b:=item("slot"+str(i),"%02d   ·   %s"%[i+1,label_text],Rect2(x,at+i*row_h,w,row_h),rec.state in ["ok","empty","backup"])
            b.add_theme_font_size_override("font_size",21)
        item("legacy","Другие разделы игры",Rect2(x,safe.end.y-72*unit,w,35*unit)).add_theme_font_size_override("font_size",17)
        item("back","Назад",Rect2(x,safe.end.y-108*unit,w,36*unit)).add_theme_font_size_override("font_size",19)
    elif page=="backup":
        line("Резервная копия",Rect2(x,at,w,step),26,T.GOLD)
        line("Оригинал останется в своём слоте",Rect2(x,at+step,w,step),18,T.PAPER)
        item("recover","Восстановить копию",Rect2(x,at+step*2,w,step),S.vacant()>=0)
        item("back","Назад",Rect2(x,at+step*3,w,step))
    var version:String=str(ProjectSettings.get_setting("application/config/version",""))
    line("Версия "+version,Rect2(x,safe.end.y-37*unit,w,32*unit),15,T.MUTED)
    notice=line(status_text,Rect2(x,safe.end.y-136*unit,w,43*unit),17,T.GOLD)
    for b in buttons.values():
        if not b.disabled:b.grab_focus();break

func line(copy:String,r:Rect2,px:int,tint:Color)->Label:
    var b:=T.label(face,copy,px,tint)
    b.position=r.position
    b.size=r.size
    return b

func item(id:String,copy:String,r:Rect2,enabled:=true)->Button:
    var b:=Button.new()
    b.text=copy
    b.name="Title_"+id
    b.alignment=HORIZONTAL_ALIGNMENT_LEFT
    b.clip_text=true
    b.disabled=not enabled
    b.focus_mode=Control.FOCUS_ALL
    b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    b.add_theme_font_size_override("font_size",clampi(int(30.*r.size.y/52.),19,32))
    var empty:=StyleBoxFlat.new()
    empty.bg_color=Color.TRANSPARENT
    var focus:=empty.duplicate() as StyleBoxFlat
    focus.border_color=T.GOLD
    focus.border_width_bottom=2
    focus.content_margin_left=0.
    for state in ["normal","pressed","hover","disabled","hover_pressed","focus"]: b.add_theme_stylebox_override(state,focus if state in ["focus","hover","pressed"] else empty)
    b.add_theme_color_override("font_color",T.PAPER)
    b.add_theme_color_override("font_hover_color",T.GOLD)
    b.add_theme_color_override("font_pressed_color",T.GOLD)
    b.add_theme_color_override("font_focus_color",T.GOLD)
    b.add_theme_color_override("font_disabled_color",Color("87939d"))
    b.pressed.connect(choose.bind(id))
    face.add_child(b)
    b.position=r.position
    b.size=r.size
    buttons[id]=b
    return b

func error(copy:String):
    status_text=copy
    if notice:notice.text=copy

func update_download():
    if not buttons.has("download"):return
    if not shell.launcher.blocked():
        status_text=""
        go("title")
        return
    error(shell.launcher.message())
    var b:Button=buttons.download
    b.text=shell.launcher.action()
    b.disabled=b.text.is_empty()

func choose(key:String):
    if key=="download":
        shell.launcher.press()
        update_download()
        return
    if key=="settings":go("settings")
    elif key=="continue":
        var h=Entry.active_header()
        if h.error==OK and h.state=="ok":shell.enter_menu_slot(h.slot,false)
        else:error("Сохранение недоступно")
    elif key=="new":
        selected_slot=S.vacant()
        go("new")
    elif key=="confirm" and selected_slot>=0:shell.enter_menu_slot(selected_slot,true)
    elif key=="slots":go("slots")
    elif key=="back":go("title")
    elif key=="exit":
        if not OS.has_feature("mobile"):get_tree().quit()
    elif key=="legacy":shell.enter_legacy_title()
    elif key=="recover":
        var target:=S.recover(S.inspect(selected_slot))
        if target>=0:shell.enter_menu_slot(target,false)
        else:error("Копия не восстановлена")
    elif key.begins_with("slot"):
        selected_slot=key.substr(4).to_int()
        var rec=S.inspect(selected_slot)
        if rec.state=="ok":shell.enter_menu_slot(selected_slot,false)
        elif rec.state=="empty":go("new")
        elif rec.state=="backup":go("backup")

func _input(event):
    if not visible:return
    if surface:
        if surface.handle(event):get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and page!="title":
        go("title"); get_viewport().set_input_as_handled();return
    if event is InputEventScreenTouch:
        # Confirm and Continue may detach this title synchronously.
        get_viewport().set_input_as_handled()
        if event.pressed and not event.canceled and touch_id<0:
            for key in buttons:
                var b:Button=buttons[key]
                if not b.disabled and b.get_global_rect().has_point(event.position):
                    touch_id=event.index;touch_key=key;touch_origin=event.position;b.grab_focus();break
        elif event.index==touch_id:
            var key:=touch_key
            touch_id=-1;touch_key=""
            if not event.canceled and buttons.has(key) and buttons[key].get_global_rect().has_point(event.position) and touch_origin.distance_to(event.position)<20.:choose(key)
    elif event is InputEventScreenDrag and event.index==touch_id and touch_origin.distance_to(event.position)>20.:
        touch_key=""
