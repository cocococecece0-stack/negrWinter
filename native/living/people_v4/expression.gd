extends RefCounted
## Local PR88 clock is restored by plaza replay. No timers or save events.
var last := Vector4.ZERO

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
	if not last.is_equal_approx(value):
		actor.garment.set_instance_shader_parameter(&"expression",value)
		last = value
