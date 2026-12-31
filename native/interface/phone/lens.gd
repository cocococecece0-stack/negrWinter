extends RefCounted
## One borrowed view. No second World3D, gameplay camera mutation or time writes.
var saved:Camera3D
var view:Camera3D
var hidden:=[]
var anchor:=Vector3.ZERO
var pointer:=-1
var zoom:=0
var guides:=false
const MAG:=[1.,1.5,2.]

func magnification()->float: return MAG[zoom]
func zoom_label()->String: return ["1×","1,5×","2×"][zoom]
func change_zoom():
	if not is_instance_valid(view) or not is_instance_valid(saved): return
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
	view.fov=saved.fov
	view.near=saved.near
	view.far=saved.far
	view.cull_mask=saved.cull_mask
	view.environment=saved.environment
	view.attributes=saved.attributes
	view.make_current()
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
	pointer=-1
	zoom=0
	guides=false
	if is_instance_valid(view):
		if view.is_inside_tree() and view.current and is_instance_valid(saved) and saved.is_inside_tree(): saved.make_current()
		view.queue_free()
	view=null
	saved=null
	for node in hidden:
		if is_instance_valid(node): node.show()
	hidden.clear()
