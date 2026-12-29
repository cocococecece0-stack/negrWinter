extends RefCounted
## Render-only response. The first-person eye, raycast and movement capsule
## retain their original transforms. The contact service still owns all audio.
var eye: Camera3D
var contacts
var query := PhysicsRayQueryParameters3D.new()
var last := Vector3.INF
var impact := 0.
var step := 0.
var bias := 0.
var close := Vector2.ZERO
var pulses := 0
var last_surface := &""

func bind(camera: Camera3D):
	eye=camera
	query.collision_mask=1
	query.hit_from_inside=true
	var game := eye.get_parent().get_parent()
	var weather := game.get_node_or_null("Climate") if game else null
	if weather:
		contacts=weather.contact
		contacts.footfall.connect(_contact)

func release():
	if contacts and contacts.footfall.is_connected(_contact):
		contacts.footfall.disconnect(_contact)
	contacts=null

func _contact(surface: StringName, _at: Vector3, force: float):
	last_surface=surface
	pulses+=1
	step=clampf(force,0.,1.)*(.56 if surface in [&"snow",&"wet"] else .88)

func advance(dt: float, hands):
	if not eye: return
	var pos := eye.global_position
	if last.distance_squared_to(pos)>4.:
		impact=0.
		close=Vector2.ZERO
		bias=0.
		step=0.
	last=pos
	# Camera offsets are in metres, no rotation or zoom. Keep inertial
	# feedback small and leave the targeting ray stable through a landing.
	step*=exp(-18.*dt)
	impact=lerpf(impact,-.013*hands.landing-.0028*step,1.-exp(-22.*dt))
	bias=lerpf(bias,-.034*hands.sway.x,1.-exp(-13.*dt))
	eye.v_offset=impact
	eye.h_offset=bias
	if not hands.visible: return
	var space := eye.get_world_3d().direct_space_state
	query.from=pos
	for i in 2:
		# Test the held hand separately from the lowered hand. Keep the
		# wrist inside the available interval, release with a short decay.
		var amount: float=hands.gestures[i]
		var endpoint := Vector3((2*i-1)*(.267-.1*amount),-.24+.16*amount,-.76-.154*amount)
		query.to=eye.to_global(endpoint)
		var hit := space.intersect_ray(query)
		var fold := 0.
		if hit:
			var z := -eye.to_local(hit.position).z
			fold=clampf((-endpoint.z-z)/.38,0.,1.)
		close[i]=maxf(fold,close[i]-dt*4.6)

func brace(arm: Node3D, i: int, gesture: float):
	var fold := close[i]
	if fold>0.:
		var s := 2*i-1
		arm.rotation.x+=.58*fold
		arm.rotation.y+=s*.71*fold
		arm.position+=Vector3(-s*.044,.038,.195+.15*gesture)*fold
	arm.position.y-=.007*step
