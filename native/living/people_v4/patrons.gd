extends RefCounted
## At most one local customer. It belongs to the real streamed tile/court,
## never to an invisible global crowd. No interaction, inventory or save keys.
const Walker = preload("res://native/aurelia_walker.gd")
var actor: Walker
var anchor := Vector3.ZERO
var axis := Vector3.ZERO
var counter := Vector3.ZERO
var side := 1.
var travel := 0.
var dwell := 0.
var pace := 0.
var probe := PhysicsRayQueryParameters3D.new()
var delay := 0.
var blocked := false
var location := -1
var reserve := 0.
var invitation := 0.
var evening := false
var previous_side := 1.

func request_end(wish:float):
	if invitation==wish: return
	if invitation==0.: previous_side=side
	invitation=wish
	side=previous_side if wish==0. else wish
	delay=0.
	dwell=0.
	blocked=false

func clear():
	if is_instance_valid(actor): actor.queue_free()
	actor=null
	invitation=0.
	location=-1

func update(city, player: Vector3, dt: float):
	if is_instance_valid(actor) and (not actor.is_inside_tree() or player.distance_squared_to(anchor)>42.*42.):
		clear()
	if not is_instance_valid(actor):
		reserve-=dt
		if reserve>0.: return
		reserve=.24
		var parent: Node3D
		var tea: bool = city.xinhai
		if tea:
			parent=city.tiles.get(Vector2i(120,-3))
			if not parent or not parent.has_node("BambooWalk"): return
			# Front of the three tea trays, clear of the west-east public aisle.
			anchor=parent.to_global(Vector3(-20.,-.09,4.71))
			axis=Vector3.RIGHT
			counter=Vector3.BACK
			location=3
		elif city.night_city:
			parent=city.night_city.streets
			location=clampi(roundi((player.x-16000.)/100.),0,2)
			var bank := -1. if location==1 else 1.
			anchor=parent.to_global(Vector3(100.*location+16.39*bank,-.09,78.+location*8.))
			axis=Vector3.BACK
			counter=Vector3.RIGHT*bank
		else: return
		if player.distance_squared_to(anchor)>36.*36. or player.distance_squared_to(anchor)<1.44: return
		probe.collision_mask=1
		var space := parent.get_world_3d().direct_space_state
		probe.from=anchor+Vector3.UP*.48
		probe.to=anchor-Vector3.UP*.28
		var support := space.intersect_ray(probe)
		if support.is_empty() or support.normal.y<.8 or absf(support.position.y-anchor.y)>.095: return
		anchor.y=support.position.y
		actor=Walker.new()
		actor.name="TeaVisitor" if tea else "MarketVisitor"
		parent.add_child(actor)
		actor.setup(Color("486360") if tea else Color("684141"),location+4,"Dock" if tea else "Guild")
		actor.global_position=anchor
		actor.rotation.y=atan2(-counter.x,-counter.z)
		actor.acting.activity.context=&"tea" if tea else &"book"
		actor.acting.late=not tea
		side=1.
		travel=0.
		pace=0.
		delay=0.
		blocked=false
		dwell=4.6
	var gap := player-actor.global_position
	# During a shared walk the guest may pass beside the player but never
	# through them. The old conversation radius covered the entire aisle.
	var near := gap.length_squared()<1.82*1.82
	if invitation!=0.:
		var along:=gap.dot(axis)*side
		near = gap.length_squared()<.9*.9 or (along>0. and along<1.15 and absf(gap.dot(counter))<.82 and absf(gap.y)<2.)
	if not near: dwell=maxf(0.,dwell-dt)
	var goal := anchor+axis*side*1.28
	var remaining := actor.global_position.distance_to(goal)
	var look := gap if near else (counter if dwell>0. else axis*side)
	if Vector2(look.x,look.z).length_squared()>.01:
		actor.rotation.y=rotate_toward(actor.rotation.y,atan2(-look.x,-look.z),dt*3.1)
	delay-=dt
	if delay<=0. and dwell<=0.:
		delay=.18
		probe.from=actor.global_position+Vector3.UP*.76
		probe.to=probe.from+axis*side*minf(.83,remaining+.28)
		blocked=not actor.get_world_3d().direct_space_state.intersect_ray(probe).is_empty()
		if blocked:
			if invitation==0.: side*=-1.
			dwell=1.5
	actor.speaking=near
	actor.busy=not near and dwell>.24
	var turning := -actor.global_basis.z.normalized().dot(axis*side)<.96
	var wait := actor.life_pause or near or dwell>0. or turning or blocked
	pace=move_toward(pace,0. if wait else minf(.94,sqrt(4.*remaining)),dt*3.)
	var step := 0. if wait else minf(remaining,dt*pace)
	if step>0.:
		actor.global_position=actor.global_position.move_toward(goal,step)
		travel+=step
		if actor.global_position.distance_squared_to(goal)<.000001:
			dwell=(6.2 if location==3 and evening else 3.8)+location*.46
			if invitation==0.: side*=-1.
			pace=0.
	actor.pose(travel,step/maxf(dt,.0001))
