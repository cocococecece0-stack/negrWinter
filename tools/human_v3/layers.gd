extends SceneTree
## Exercise interruptions on a live Walker. The test owns the root and
## compares angular changes in local space so turns do not hide pops.
const Walker = preload("res://native/aurelia_walker.gd")
const DT := 1./60.
func _initialize(): call_deferred("_run")

func _advance(actor: Walker, frames: int):
	for i in frames: actor._process(DT)

func _joints(actor: Walker):
	var pose: Array[Quaternion] = []
	for j in actor.joints:
		var q := actor.rig.get_bone_pose_rotation(j)
		assert(q.is_finite() and q.is_normalized())
		pose.append(q)
	return pose

func _step(actor: Walker) -> float:
	var before: Array[Quaternion] = _joints(actor)
	var root_pose := actor.global_transform
	actor._process(DT)
	assert(root_pose.is_equal_approx(actor.global_transform))
	var after: Array[Quaternion] = _joints(actor)
	var peak := 0.
	for k in before.size():
		peak = maxf(peak,before[k].angle_to(after[k]))
	return peak

func _run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0.,1.5,-4.)
	cam.look_at(Vector3.UP)
	var w := Walker.new()
	root.add_child(w)
	w.setup(Color.WHITE,0,"Guild")
	w.set_process(false)
	w.busy = true
	var actions := {}
	for i in 360:
		w._process(DT)
		actions[w.acting.action]=true
	assert(actions.has(&"reach") and actions.has(&"lift"))
	w.acting.elapsed=1.35
	_advance(w,2)
	cam.position = Vector3(.85,1.5,-1.3)
	w.speaking=true
	var peak := 0.
	for i in 50: peak=maxf(peak,_step(w))
	print("Interrupt peak degrees/frame ",rad_to_deg(peak))
	assert(peak<.25 and w.acting.action==&"talk" and w.work<.001)
	assert(w.engaged and w.looking<-.44)
	w.speaking=false
	w.busy=false
	cam.position = Vector3(0.,1.5,-4.)
	w.acting.late=true
	_advance(w,130)
	assert(w.acting.action==&"wait" and absf(w.looking)<.001)
	var edge := 0.
	for i in 109:
		w.sit_fraction=smoothstep(0.,54.,minf(i,108-i))
		var delta := _step(w)
		if i in [1,108]: edge=maxf(edge,delta)
		if i==25: assert(w.acting.action==&"sit")
		if i==54: assert(w.acting.action in [&"rest",&"chat"])
		if i==80: assert(w.acting.action==&"rise")
	print("Seat boundary degrees/frame ",rad_to_deg(edge))
	assert(edge<.12)
	for sign_dir in [1.,-1.]:
		for turn in [PI*.5,PI]:
			var target: float = w.rotation.y+sign_dir*turn
			for j in 60:
				w.rotation.y=rotate_toward(w.rotation.y,target,4.*DT)
				_step(w)
			assert(absf(angle_difference(w.rotation.y,target))<.001 and absf(w.lag)<.01)
	for speed in [1.23,3.8,6.8,0.]:
		for i in 40:
			w.pose(w.stride+speed*DT,speed)
			_step(w)
		assert(absf(w.blend-float(speed>0.))<.005)
	cam.position.z=-35.
	_advance(w,17)
	assert(w.rig_size==11 and not w.feet.active)
	var count := w.pose_updates
	cam.rotation.y=0.
	_advance(w,45)
	assert(w.pose_updates==count)
	cam.position.z=-3.
	cam.look_at(Vector3.UP)
	_advance(w,3)
	assert(w.rig_size==13 and w.pose_updates>count and w.person_id==12)
	w.free()
	print("PASS work interruption, gaze, seat, 90/180 turns, gait, sleep and wake")
	quit()
