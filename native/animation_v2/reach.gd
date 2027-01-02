extends RefCounted
## Read-only target queries. M10 and No.14 are set dressing in this revision.
const POWER:="morozov/north/demo/power/main"
var active:={}
var elapsed:=0.
var issued:=false
var suppressed:=false
var ray:=PhysicsRayQueryParameters3D.new()
var clearance:=INF
var registered:={}
var extent:=AABB()
var arc_gap:=INF

func bind_socket(id:StringName,node:Node3D,point:Vector3,normal:Vector3):
	if node and point.is_finite() and normal.is_normalized():
		registered[id]=[weakref(node),point,normal]

func socket(node:Node3D,point:Vector3,normal:Vector3,id:StringName,offset:=0.) -> Dictionary:
	# The visual skin inside an interaction proxy can lie several cm behind
	# its hit slab. Keep the gameplay ray on the authorised side of the slab.
	return {"id":id,"node":weakref(node),"point":node.to_global(point+normal*offset),
		"proxy":node.to_global(point),
		"normal":(node.global_basis.inverse().transposed()*normal).normalized()}

func targets(p) -> Array:
	var found:=[]
	var game=p.get_parent()
	var door:MeshInstance3D=p.interiors.cabinet_door
	if is_instance_valid(door):
		if absf(door.rotation.y)<.6:
			var box:=door.get_aabb()
			found.append(socket(door,box.position+box.size*Vector3(.79,.51,1.),Vector3.BACK,&"panel_lid"))
		else:
			found.append(socket(p.interiors.visuals[POWER],Vector3(.09,.015,.211),Vector3.BACK,&"panel_switch",-.084))
	for key in [&"M10",&"Severny14"]:
		var fixture=game.find_child(key,true,false)
		if fixture:
			var spot:=Vector3(1.4,1.52,3.201) if key==&"M10" else Vector3(.12,1.49,.40)
			found.append(socket(fixture,spot,Vector3.BACK,key,-.042 if key==&"M10" else -.010))
	for id in registered:
		var data:Array=registered[id]
		var node=data[0].get_ref()
		if node: found.append(socket(node,data[1],data[2],id))
	return found

func allowed(p,ref:Dictionary) -> bool:
	var node=ref.node.get_ref()
	if not node or not node.is_visible_in_tree(): return false
	var eye:Camera3D=p.camera
	var proxy:Vector3=ref.get("proxy",ref.point)
	var v:Vector3=proxy-eye.global_position
	var shoulder:Vector3=p.global_transform*Vector3(.18,.47,-.055)
	if v.length()<.235 or v.length()>.91 or shoulder.distance_to(proxy)>.79: return false
	if v.normalized().dot(-eye.global_basis.z)<.83 or v.normalized().dot(-ref.normal)<.46: return false
	ray.collision_mask=1
	ray.from=shoulder
	ray.to=proxy+ref.normal*.027
	var barrier:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(ray)
	return barrier.is_empty() or barrier.position.distance_to(proxy)<.048

func start(p) -> bool:
	if active: return false
	suppressed=false
	for ref in targets(p):
		if p.camera.global_position.distance_to(ref.point)>2.4: continue
		suppressed=true
		if not allowed(p,ref): continue
		# Includes the articulated glove, sleeve and trim. Compute once
		# per accepted gesture, in the actual current costume.
		var wrist:Node3D=p.viewmodel.arms[1]
		var first:=true
		for child in wrist.get_children():
			if not child is MeshInstance3D or not child.mesh:continue
			var bounds:AABB=child.transform*child.get_aabb()
			extent=bounds if first else extent.merge(bounds)
			first=false
		if first:continue
		active=ref
		elapsed=0.
		issued=false
		return true
	return false

func stop():
	active={}
	suppressed=true
	issued=false
	clearance=INF
	arc_gap=INF

# The imported door rotates while a USE gesture is still extending.
# Project its current box into the panel frame and keep the palm outside the
# swept leaf for as long as they overlap. No collision shape or tween edits.
func _leaf(p,frame:Transform3D,envelope:AABB)->float:
	if active.id not in [&"panel_lid",&"panel_switch"]:return 0.
	var lid:MeshInstance3D=p.interiors.cabinet_door
	if not is_instance_valid(lid):return 0.
	var local:=frame.affine_inverse()*lid.global_transform
	var leaf:AABB=local*lid.get_aabb()
	var separation:=Vector3.ZERO
	for axis in 3:
		separation[axis]=maxf(0.,maxf(envelope.position[axis]-leaf.end[axis],leaf.position[axis]-envelope.end[axis]))
	if separation.x>0. or separation.y>0. or leaf.position.z>envelope.end.z:
		arc_gap=separation.length()
		return 0.
	arc_gap=envelope.position.z-leaf.end.z
	return maxf(0.,.009-arc_gap)

func update(p,dt:float,first:bool,eye_offset:Vector3) -> Dictionary:
	var arms:Array=p.viewmodel.arms
	var native_action:String=p.viewmodel.action
	if native_action=="": suppressed=false
	for arm in arms: arm.visible=first and native_action!="" and not suppressed and active.is_empty()
	if not active: return {}
	elapsed+=dt
	if elapsed>.67 or not allowed(p,active):
		stop()
		return {}
	var weight:=smoothstep(0.,.3,elapsed)*(1.-smoothstep(.39,.665,elapsed))
	var arm:Node3D=arms[1]
	arm.visible=first and weight>.015
	var normal:Vector3=active.normal
	var basis:=Basis.looking_at(-normal,Vector3.UP if absf(normal.y)<.96 else Vector3.FORWARD)
	# Solve the arm toward the real right shoulder rather than down the
	# camera axis. A square reach otherwise puts the eye inside the cuff.
	# Keep the tip centred on the same interaction socket. The swept lid
	# and clearance tests still run in panel space, including the tilt.
	var shoulder:Vector3=p.global_transform*Vector3(.204,.39,-.055)
	var back:Vector3=basis.transposed()*(shoulder-active.point)
	var axis:=Vector2(back.x,back.y)/maxf(.36,back.z)
	axis=axis.limit_length(.68)
	var tilt:=Basis(Quaternion(Vector3.BACK,Vector3(axis.x,axis.y,1.).normalized()))
	var bounds:=Transform3D(tilt,Vector3.ZERO)*extent
	var tip:=basis*(tilt*Vector3(0.,-.014,extent.position.z))
	var goal:Vector3=active.point-tip.slide(normal)+normal*(.009-bounds.position.z)
	var start_point:Vector3=p.camera.to_global(Vector3(.285,-.54,-.243))+eye_offset
	var wrist:=start_point.lerp(goal,weight)
	clearance=normal.dot(wrist-active.point)+bounds.position.z
	wrist+=normal*maxf(.009-clearance,0.)
	arc_gap=INF
	var shift:=_leaf(p,Transform3D(basis,wrist),bounds)
	wrist+=normal*shift
	arc_gap+=shift
	# If the moving leaf takes the entire free space, withdraw the limb
	# rather than showing the cuff inside the eye. Keep cue ownership.
	if (p.camera.global_position-wrist).dot(normal)<.066:arm.visible=false
	arm.global_transform=Transform3D(basis*tilt,wrist)
	clearance=normal.dot(wrist-active.point)+bounds.position.z
	if not issued and elapsed>=.3:
		issued=true
		return active
	return {}
