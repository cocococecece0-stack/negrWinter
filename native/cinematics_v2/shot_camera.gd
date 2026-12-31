extends Node3D
## Manual animation clock. No methods on the animation timeline, so seeking cannot replay a cue.
var camera:=Camera3D.new()
var path:=Path3D.new()
var animator:=AnimationPlayer.new()
var book:=AnimationLibrary.new()
var elapsed:=0.
var previous: Camera3D
var last: Array=[]
var reduced:=false
var portrait:=false
var clipped:=0

func _ready():
	add_child(camera)
	camera.near=.055
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	add_child(path)
	path.curve=Curve3D.new()
	add_child(animator)
	animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.add_animation_library("",book)

func acquire(current: Camera3D, duration: float) -> bool:
	if not is_instance_valid(current) or not current.is_inside_tree() or current==camera: return false
	previous=current
	camera.far=current.far
	camera.global_transform=current.global_transform
	camera.fov=current.fov
	camera.make_current()
	last=[]
	elapsed=0.
	if book.has_animation("clock"): book.remove_animation("clock")
	var clock:=Animation.new()
	clock.length=duration
	var i:=clock.add_track(Animation.TYPE_VALUE)
	clock.track_set_path(i,NodePath(".:elapsed"))
	clock.track_insert_key(i,0.,0.)
	clock.track_insert_key(i,duration,duration)
	book.add_animation("clock",clock)
	animator.play("clock")
	animator.advance(0.)
	return true

func release():
	animator.stop(true)
	if camera.current:
		if is_instance_valid(previous) and previous.is_inside_tree(): previous.make_current()
		else: camera.clear_current()
	previous=null
	last=[]

func seek(seconds: float):
	animator.seek(seconds,true)
	elapsed=seconds

func point(values:Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])

func frame(shots: Array, at: Vector3, end: float, returning:=true):
	var index:=0
	for i in shots.size():
		if elapsed>=shots[i][0]: index=i
	var row:Array=shots[index]
	var stop:float=shots[index+1][0] if index+1<shots.size() else end
	var u:=smoothstep(row[0],stop,elapsed)
	if reduced: u=.4
	if last!=row:
		last=row
		path.curve.clear_points()
		var a:=point(row[2])
		var b:=point(row[3])
		var c:=point(row[4])
		path.curve.add_point(a,Vector3.ZERO,(b-a)*.666667)
		path.curve.add_point(c,(b-c)*.666667)
	var eye:=at+path.curve.sample(0,u)
	var focus:=at+point(row[5])+point(row[6])*u
	# Pull the lens toward the subject if solid geometry crosses the sightline.
	if eye.distance_squared_to(focus)<.012: return false
	var query:=PhysicsRayQueryParameters3D.create(focus,eye,1)
	query.hit_back_faces=false
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		eye=hit.position+hit.normal*.14
		clipped+=1
	var delta:=focus-eye
	if delta.length()<.11 or absf(delta.normalized().y)>.999: return false
	var pose:=Transform3D(Basis.looking_at(delta),eye)
	var back:=smoothstep(end-1.45,end,elapsed) if returning and not reduced else 0.
	camera.global_transform=pose.interpolate_with(previous.global_transform,back)
	var lens:=rad_to_deg(2.*atan((30. if portrait else 24.)/(2.*float(row[1]))))
	camera.fov=lerpf(lens,previous.fov,back)
	return true
