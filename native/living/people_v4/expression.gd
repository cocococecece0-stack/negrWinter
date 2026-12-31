extends RefCounted
## Local PR88 clock is restored by plaza replay. No timers or save events.
var last := Vector4.ZERO
var bound_core:=-1
var morphs:=[]
var physical_blink:=false
var physical_jaw:=false

func invalidate():
	bound_core=-1
	morphs.clear()

# The close GLBs include actual Blink/AA targets and a distinct eyelash/
# waterline mesh. Cache their indices on mesh changes rather than scanning
# every nearby actor's rig on every frame. Legacy citizens still use UV2.
func _bind(actor)->bool:
	var id:int=actor.garment.mesh.get_instance_id() if actor.garment.mesh else -1
	if bound_core==id:return false
	bound_core=id
	morphs.clear()
	physical_blink=false
	physical_jaw=false
	for part in actor.rig.get_children():
		if not part is MeshInstance3D or not part.mesh: continue
		var blink:int=part.find_blend_shape_by_name(&"Blink")
		var jaw:int=part.find_blend_shape_by_name(&"AA")
		if blink<0 and jaw<0:continue
		morphs.append([part,blink,jaw])
		if part==actor.garment:
			physical_blink=blink>=0
			physical_jaw=jaw>=0
	return true

func sample(actor, distance: float, gaze: Vector3):
	var value := Vector4.ZERO
	if distance<6. and not actor.dormant:
		var t: float = actor.acting.elapsed
		var seed: int = actor.acting.index+actor.person_id*17
		var period := 3.13+.29*posmod(seed,9)
		var phase := fposmod(t+.541*seed+1.2,period)
		var blink := smoothstep(0.,.071,phase)*(1.-smoothstep(.087,.202,phase))
		var speaking: bool = actor.acting.action in [&"chat",&"talk"] and (actor.speaking or actor.seated)
		var jaw := 0.
		if speaking:
			jaw = (.5+.5*sin(t*19.3+sin(6.4*t)))*smoothstep(-.73,.45,sin(t*3.4))
		var eye_turn := 0.
		var elevation := 0.
		if actor.engaged:
			eye_turn = clampf(atan2(-gaze.x,-gaze.z)-actor.looking,-.18,.18)
			elevation = clampf(atan2(gaze.y-1.63,-gaze.z),-.21,.21)
		# Brief fixations rather than continuous eye movement.
		var glance := smoothstep(.52,.61,phase)*(1.-smoothstep(1.09,1.18,phase))
		eye_turn += glance*(.037 if seed%2 else -.047)
		value = Vector4(blink,jaw*.103,eye_turn*.17,elevation*.14)*(1.-smoothstep(4.5,6.,distance))
	var rebound:=_bind(actor)
	if rebound or not last.is_equal_approx(value):
		# Use one deformation path per facial surface, never both. AA was
		# authored at .88 of the legacy displacement, so keep the old
		# mouth range while the morph synchronizes the face and eyelashes.
		for track in morphs:
			var part=track[0]
			if not is_instance_valid(part): continue
			if track[1]>=0:part.set_blend_shape_value(track[1],value.x)
			if track[2]>=0:part.set_blend_shape_value(track[2],value.y/.88)
		var shader_pose:=value
		if physical_blink:shader_pose.x=0.
		if physical_jaw:shader_pose.y=0.
		actor.garment.set_instance_shader_parameter(&"expression",shader_pose)
		last = value
