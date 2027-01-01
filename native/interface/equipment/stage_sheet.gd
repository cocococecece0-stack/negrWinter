extends "../theme/sheet.gd"
## Presentation camera only. The visible actor/chassis is the resident world
## instance, not a duplicate scene or a new vehicle/inventory owner.
const LEASE:="equipment_view"
var motion
var camera:Camera3D
var prior:Camera3D
var entity:Node3D
var inspect_rect:=Rect2()
var orbit_fingers:={}
var mouse_orbit:=false
var yaw:=.42
var pitch:=.12
var distance:=3.5
var near_dist:=1.8
var far_dist:=6.
var view_fov:=43.
var bias:=0.
var pivot_height:=.9
var camera_exclude:Array[RID]=[]
var hidden_nodes:=[]
var changed_parts:=[]
var actor_visible:=true
var reveal_actor:Node3D
var notice:=""
var leased:=false

func mount(hub,initial:String):
	motion=hub.game.get_node_or_null("MotionV2")
	super(hub,initial)
	# One short reveal per entry. Do not restart on tab changes or animate
	# the global camera. The modal stays responsive even when the game pauses.
	if not O.values.calm:
		modulate.a=.68
		create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true).tween_property(self,"modulate:a",1.,.115).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func plate(r:Rect2,bg:=Color("1b242ce9"),edge:=Color("aeb8bf3e"),rad:=8,line:=1):
	var panel:=Panel.new()
	panel.mouse_filter=MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",T.box(bg,edge,rad,line))
	add_child(panel)
	panel.position=r.position
	panel.size=r.size

func fit(copy:String,r:Rect2,px:int,color:=T.PAPER,center:=false)->Label:
	var label:=text(copy,r,px,color)
	var font:=label.get_theme_font("font")
	while px>12 and font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-4.:
		px-=1
	label.add_theme_font_size_override("font_size",px)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	return label

func cell(key:String,copy:String,r:Rect2,selected:=false,enabled:=true,gold:=false)->Button:
	var b:=btn(key,copy,r,selected,enabled)
	b.custom_minimum_size=Vector2(0,minf(54.,r.size.y))
	b.position=r.position
	b.size=r.size
	var px:=clampi(floori(r.size.y*.43),14,21+2*O.values.text_scale)
	var font:=b.get_theme_font("font")
	while px>12 and font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-18.:px-=1
	b.add_theme_font_size_override("font_size",px)
	var color:=Color("d8b46c") if gold and enabled else Color("514838e9") if selected else Color("20292fef")
	var border:=T.GOLD if selected or gold else Color("96a3ac54")
	# Match the font-width budget above to the actual content margins;
	# inherited 14px margins crop Cyrillic labels in narrow touch tabs.
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var style:=T.box(color.lightened(.07) if state=="hover" else color,border,7,2 if selected or state=="focus" else 1)
		style.content_margin_left=8.
		style.content_margin_right=8.
		if state=="focus":style.draw_center=false
		b.add_theme_stylebox_override(state,style)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,Color("1d1b17") if gold and enabled else T.GOLD if selected else T.PAPER)
	return b

func picture(tex:Texture2D,r:Rect2,tint:=Color.WHITE):
	if tex==null:return
	var node:=TextureRect.new()
	node.mouse_filter=MOUSE_FILTER_IGNORE
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture=tex
	node.modulate=tint
	add_child(node)
	node.position=r.position
	node.size=r.size

func _hide(node):
	if is_instance_valid(node):
		hidden_nodes.append([node,node.visible])
		node.hide()

func _reveal(actor:Node3D):
	reveal_actor=actor
	actor_visible=actor.visible
	expose_actor()

func expose_actor():
	if not is_instance_valid(reveal_actor):return
	reveal_actor.show()
	for part in reveal_actor.find_children("*","MeshInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			changed_parts.append([part,part.cast_shadow])
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _exclude(node:Node):
	if node is CollisionObject3D:
		camera_exclude.append(node.get_rid())
	for child in node.find_children("*","CollisionObject3D",true,false):
		camera_exclude.append(child.get_rid())

func lease(node:Node3D,collider:Node,actor:=false)->bool:
	if leased:return true
	if not is_instance_valid(node) or not is_instance_valid(motion) or not motion.has_method("borrow_camera"):return false
	prior=get_viewport().get_camera_3d()
	if not is_instance_valid(prior) or not motion.borrow_camera(LEASE):return false
	entity=node
	camera_exclude.clear()
	if collider:_exclude(collider)
	if actor:_reveal(node)
	if h.field:
		_hide(h.game.get_node_or_null("MissionHUD"))
		if is_instance_valid(h.game.player.viewmodel):_hide(h.game.player.viewmodel)
	else:
		for child in h.host.get_children():
			if child==h or child==h.host.touch or child==h.host.panel:continue
			if child is CanvasItem:_hide(child)
	camera=Camera3D.new()
	camera.name="EquipmentView"
	camera.near=.07
	camera.far=prior.far
	camera.cull_mask=prior.cull_mask
	camera.environment=prior.environment
	camera.fov=view_fov
	h.game.add_child(camera)
	leased=true
	# Prefer the authored frontal angle; try safe alternative angles rather
	# than forcing a camera through a wall or vehicle collision volume.
	var initial=yaw
	for offset in [0.,.55,-.55,1.15,-1.15,PI]:
		yaw=initial+offset
		if pose(true):
			camera.make_current()
			return true
	unlease()
	notice="В этом месте нет свободного обзора"
	return false

func pose(initial:=false)->bool:
	if not leased or not is_instance_valid(entity) or not is_instance_valid(camera):return false
	var target:=entity.global_position+Vector3.UP*pivot_height
	var angle:=entity.global_rotation.y+yaw
	var ray_dir:=Vector3(sin(angle)*cos(pitch),sin(pitch),-cos(angle)*cos(pitch))
	var want:=target+ray_dir*distance
	var ray:=PhysicsRayQueryParameters3D.create(target,want,1,camera_exclude)
	ray.hit_from_inside=true
	var obstruction:=entity.get_world_3d().direct_space_state.intersect_ray(ray)
	if not obstruction.is_empty():
		var length:=target.distance_to(obstruction.position)-.35
		if length<near_dist:return false
		want=target+ray_dir*minf(distance,length)
	camera.position=Vector3.ZERO
	camera.global_position=want
	camera.fov=clampf(view_fov*distance/maxf(.1,target.distance_to(want)),view_fov,70.)
	camera.look_at(target,Vector3.UP)
	var shift:=camera.global_basis.x*bias*target.distance_to(want)
	camera.look_at(target-shift,Vector3.UP)
	camera.force_update_transform()
	if not initial and not camera.current:camera.make_current()
	return true

func unlease():
	if not leased:return
	leased=false
	for item in changed_parts:
		if is_instance_valid(item[0]):item[0].cast_shadow=item[1]
	changed_parts.clear()
	if is_instance_valid(reveal_actor):reveal_actor.visible=actor_visible
	reveal_actor=null
	for item in hidden_nodes:
		if is_instance_valid(item[0]):item[0].visible=item[1]
	hidden_nodes.clear()
	if is_instance_valid(camera):
		# The parent can already be removing its children during scene teardown.
		camera.queue_free()
		camera=null
	if is_instance_valid(motion):motion.release_camera(LEASE)
	if is_instance_valid(prior) and prior.is_inside_tree():prior.make_current()
	prior=null
	entity=null
	camera_exclude.clear()

func backdrop():
	h.background.color=Color("09101538") if leased else Color("131b22ed")

func rotate(v:Vector2):
	if not leased:return
	var old_yaw=yaw
	var old_pitch=pitch
	yaw=wrapf(yaw+v.x*.007,-PI,PI)
	pitch=clampf(pitch+v.y*.004,-.07,.5)
	if not pose():
		yaw=old_yaw
		pitch=old_pitch

func zoom(f:float):
	if not leased:return
	var previous=distance
	distance=clampf(distance*f,near_dist,far_dist)
	if not pose():distance=previous

func handle(e:InputEvent)->bool:
	# A button over the live image (for example, the cabin switch) owns
	# its touch before orbit starts, including the matching cancellation.
	if e is InputEventScreenTouch and fingers.has(e.index):return super(e)
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		for b in items.values():
			if b.get_global_rect().has_point(e.position):return super(e)
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled and inspect_rect.has_point(e.position) and leased:
			if orbit_fingers.size()<2:orbit_fingers[e.index]=e.position
			return true
		if orbit_fingers.has(e.index):
			orbit_fingers.erase(e.index)
			return true
	elif e is InputEventScreenDrag and orbit_fingers.has(e.index):
		if orbit_fingers.size()==2:
			var other:int=orbit_fingers.keys()[0] if orbit_fingers.keys()[0]!=e.index else orbit_fingers.keys()[1]
			var old:float=orbit_fingers[e.index].distance_to(orbit_fingers[other])
			var current:float=e.position.distance_to(orbit_fingers[other])
			if old>13. and current>13.:zoom(old/current)
		else:rotate(e.relative)
		orbit_fingers[e.index]=e.position
		return true
	elif e is InputEventMouseButton:
		if not e.pressed and mouse_orbit:
			mouse_orbit=false
			return true
		if e.pressed and inspect_rect.has_point(e.position) and leased:
			if e.button_index==MOUSE_BUTTON_LEFT or e.button_index==MOUSE_BUTTON_RIGHT:
				mouse_orbit=true
				return true
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				zoom(.89 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.13)
				return true
	elif e is InputEventMouseMotion and mouse_orbit:
		rotate(e.relative)
		return true
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_A,KEY_D]:
		rotate(Vector2(30 if e.keycode==KEY_D else -30,0))
		return true
	return super(e)

func clear():
	super()
	orbit_fingers.clear()
	mouse_orbit=false

func suspend():
	super()
	orbit_fingers.clear()
	mouse_orbit=false

func dispose():
	unlease()
	super()

func _exit_tree():
	unlease()
