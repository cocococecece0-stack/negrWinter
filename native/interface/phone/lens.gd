extends RefCounted
## One borrowed view. No second World3D, gameplay camera mutation or time writes.
var saved:Camera3D
var view:Camera3D
var hidden:=[]
var anchor:=Vector3.ZERO
var pointer:=-1
var zoom:=0
var guides:=false
var controls_hidden:=false
var focal_mm:=0
var director
var photo_token:=0
var epoch:=0
var source_attrs:CameraAttributes
var private_attrs:CameraAttributesPractical
var base_exposure:=1.
var exposure_ev:=0.
var dof_percent:=0.
const FOCAL:=[24,35,50,85]
const WEATHER:={"clear":"Ясно","rain":"Дождь","blizzard":"Буран"}
const MAG:=[1.,1.5,2.]

func magnification()->float:
	if focal_mm>0 and is_instance_valid(saved) and is_instance_valid(view):
		return tan(deg_to_rad(saved.fov)*.5)/maxf(.001,tan(deg_to_rad(view.fov)*.5))
	return MAG[zoom]
func zoom_label()->String: return ["1×","1,5×","2×"][zoom]
func change_zoom():
	if not focal_available() or not is_instance_valid(saved): return
	focal_mm=0
	zoom=(zoom+1)%MAG.size()
	view.fov=rad_to_deg(2.*atan(tan(deg_to_rad(saved.fov)*.5)/magnification()))

func start(h)->bool:
	if view or not h.get_tree().paused: return false
	saved=h.get_viewport().get_camera_3d()
	if not saved: return false
	view=Camera3D.new()
	h.game.add_child(view)
	view.top_level=true
	view.global_transform=saved.global_transform
	anchor=view.global_position
	view.keep_aspect=saved.keep_aspect
	view.fov=saved.fov
	view.near=saved.near
	view.far=saved.far
	view.cull_mask=saved.cull_mask
	view.environment=saved.environment
	view.attributes=saved.attributes
	source_attrs=saved.attributes
	if not source_attrs: source_attrs=saved.get_world_3d().camera_attributes
	base_exposure=source_attrs.exposure_multiplier if source_attrs else 1.
	director=h.game.get_node_or_null("RenderV4")
	epoch+=1
	view.make_current()
	# RenderV4 cancels a token on camera-id change. Let it observe the
	# borrowed camera on the first process tick before acquiring its scope.
	_prime(h.get_tree(),epoch)
	if not h.field:
		for node in h.host.get_children():
			if node!=h and node is CanvasItem and node.visible:
				hidden.append(node)
				node.hide()
	else:
		var mission=h.game.get_node_or_null("MissionHUD")
		if mission and mission.visible:
			hidden.append(mission)
			mission.hide()
		h.host.queue_redraw()
	return true

func _prime(tree:SceneTree,t:int):
	await tree.process_frame
	await tree.process_frame
	if t==epoch and is_instance_valid(view) and tree.paused: _ensure_photo()

func _ensure_photo()->bool:
	if not is_instance_valid(director) or not is_instance_valid(view) or not view.current: return false
	if photo_token: return director.photo.token==photo_token
	if director.photo.token or director.last_cam!=view.get_instance_id(): return false
	if not view.get_tree().paused: return false
	# The hub already pauses the world. The optional chrono-drop
	# freeze is a separate visual effect; ordinary photography must
	# not create a golden rewind halo merely because a menu is open.
	photo_token=director.begin_photo({"blend":0.})
	return photo_token!=0

func weather_available()->bool:
	if not is_instance_valid(director) or not is_instance_valid(view) or not view.current: return false
	if photo_token: return director.photo.token==photo_token
	return director.photo.token==0 and director.light.catalog.table.has("clear")

func hour()->float:
	if not is_instance_valid(director): return -1.
	return director.light.hour if director.light.hour>=0. else director.light.star_hour

func clock_text(fallback:String)->String:
	var val:=hour()
	if val<0.: return fallback
	var mins:=roundi(val*60.)
	return "%02d:%02d"%[posmod(floori(mins/60.),24),posmod(mins,60)]

func weather_id()->String:
	if not is_instance_valid(director): return ""
	return director.light.forecast if director.light.forecast!="" else director.light.chosen

func set_weather(id:String)->bool:
	if not WEATHER.has(id) or not _ensure_photo(): return false
	return director.edit_photo(photo_token,{"preset":id,"blend":0.})

func set_hour(value:float)->bool:
	if not is_finite(value) or not _ensure_photo(): return false
	return director.edit_photo(photo_token,{"hour":clampf(value,0.,23.99),"blend":0.})

func focal_available()->bool:
	return is_instance_valid(view) and not source_attrs is CameraAttributesPhysical and view.projection==Camera3D.PROJECTION_PERSPECTIVE

func select_focal(mm:int)->bool:
	if not focal_available() or mm not in FOCAL: return false
	# Full-frame equivalent projection: vertical 24 mm or horizontal 36 mm
	# sensor according to Camera3D.keep_aspect. No fake magnification.
	focal_mm=mm
	zoom=0
	var half:=18. if view.keep_aspect==Camera3D.KEEP_WIDTH else 12.
	view.fov=rad_to_deg(2.*atan(half/float(mm)))
	return true

func optics_available()->bool:
	# 4.7 docs: DoF only on Forward+/Mobile; avoid simulated controls on
	# Compatibility. Physical attributes own the FOV and their own optics.
	return focal_available() and RenderingServer.get_current_rendering_method() in ["mobile","forward_plus"]

func _attributes()->bool:
	if not optics_available(): return false
	if not private_attrs:
		private_attrs=source_attrs.duplicate(true) if source_attrs is CameraAttributesPractical else CameraAttributesPractical.new()
		view.attributes=private_attrs
	return true

func set_exposure(value:float)->bool:
	if not is_finite(value) or not _attributes(): return false
	exposure_ev=clampf(value,-2.,2.)
	private_attrs.exposure_multiplier=base_exposure*pow(2.,exposure_ev)
	return true

func set_dof(value:float)->bool:
	if not is_finite(value) or not _attributes(): return false
	dof_percent=clampf(value,0.,100.)
	private_attrs.dof_blur_far_enabled=dof_percent>.0
	private_attrs.dof_blur_far_distance=8.
	private_attrs.dof_blur_far_transition=12.
	private_attrs.dof_blur_amount=dof_percent*.006
	return true

func capture_tags(data:Dictionary):
	# These tags describe the displayed override, never the civil clock.
	if photo_token and is_instance_valid(director) and director.photo.token==photo_token:
		if director.photo.data.has("hour"): data.clock=clock_text(str(data.get("clock","")))
		if director.photo.data.has("preset"): data.weather=WEATHER.get(weather_id(),data.get("weather",""))
	data.zoom=magnification()

func shift(axis:Vector3):
	if not is_instance_valid(view): return
	var goal:=view.global_position+view.global_basis*axis*.6
	view.global_position=anchor+(goal-anchor).limit_length(15.)

func turn(by:Vector2):
	var rot:=view.rotation
	rot.y-=by.x*.003
	rot.x=clampf(rot.x-by.y*.003,-1.49,1.49)
	view.rotation=rot

func input(e:InputEvent)->bool:
	if not is_instance_valid(view): return false
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		turn(e.relative)
		return true
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled and pointer<0: pointer=e.index
		elif e.index==pointer: pointer=-1
		return true
	if e is InputEventScreenDrag:
		if pointer==e.index: turn(e.relative)
		return true
	if e is InputEventKey and e.pressed:
		var steps:={KEY_W:Vector3.FORWARD,KEY_S:Vector3.BACK,KEY_A:Vector3.LEFT,KEY_D:Vector3.RIGHT,KEY_E:Vector3.UP,KEY_Q:Vector3.DOWN}
		if steps.has(e.keycode):
			shift(steps[e.keycode])
			return true
	return false

func stop():
	epoch+=1
	if photo_token and is_instance_valid(director): director.end_photo(photo_token)
	photo_token=0
	director=null
	pointer=-1
	zoom=0
	guides=false
	controls_hidden=false
	focal_mm=0
	exposure_ev=0.
	dof_percent=0.
	private_attrs=null
	source_attrs=null
	if is_instance_valid(view):
		if view.is_inside_tree() and view.current and is_instance_valid(saved) and saved.is_inside_tree(): saved.make_current()
		view.queue_free()
	view=null
	saved=null
	for node in hidden:
		if is_instance_valid(node): node.show()
	hidden.clear()
