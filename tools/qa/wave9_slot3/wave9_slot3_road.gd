extends "res://tools/m1/stop.gd"
## Run the original lay-by and the unmodified test's real touch commands.
## A metric covers adjacent simulation ticks only. Menus, cuts and reloads
## cannot count as chase jitter.
var stamp := 0
var previous_tick := -2
var last_offset := Vector3.ZERO
var last_view := false
var frames := PackedInt64Array()
var shake := PackedFloat32Array()
var step_max := 0.
var pool := {}
var poses := {}
var peak_nodes := 0
var peak_memory := 0
var directions := {}
var min_gap := INF
var max_rpm := 0.
var gears := {}
var pulses := 0
var children_peak := 0

func observe():
	super.observe()
	var t = w.tour
	var fleet = w.coast_traffic
	var now := Time.get_ticks_usec()
	var consecutive := Engine.get_physics_frames()==previous_tick+1
	var view:bool = t.car.cockpit
	var offset:Vector3 = t.to_local(t.camera.global_position)
	if consecutive:
		frames.append(now-stamp)
		if view==last_view and not view:
			shake.append(offset.distance_to(last_offset)*1000.)
	stamp = now
	previous_tick = Engine.get_physics_frames()
	last_offset = offset
	last_view = view
	max_rpm = maxf(max_rpm,t.car.handling.rpm)
	gears[t.car.handling.gear] = true
	if previous_tick%hz==0:
		peak_nodes = maxi(peak_nodes,get_node_count())
		peak_memory = maxi(peak_memory,OS.get_static_memory_usage())
	var shown := {}
	for i in fleet.vans.size():
		var v = fleet.vans[i]
		if not v.visible: continue
		pool[v.get_instance_id()] = true
		shown[i] = v.position
		if consecutive and poses.has(i):
			step_max = maxf(step_max,v.position.distance_to(poses[i]))
		if v.position.distance_squared_to(t.position)<95.*95.:
			directions[signi(int(roundf(t.global_basis.z.dot(v.global_basis.z))))] = true
		for j in i:
			if shown.has(j):
				min_gap = minf(min_gap,v.position.distance_to(shown[j]))
	poses = shown
	children_peak = maxi(children_peak,fleet.get_child_count())
	pulses += 1

func brake():
	await super.brake()
	frames.sort()
	shake.sort()
	assert(not frames.is_empty() and not shake.is_empty())
	print("ROAD_METRICS ",JSON.stringify({"hz":hz,"pulses":pulses,"metres":w.tour.metres,
		"peak_speed":limit,"gear":gears.keys(),"rpm_max":max_rpm,"lateral_m":wide,"grade_gap_m":gap_max,
		"peak_nodes":peak_nodes,"peak_static":peak_memory,"bodies":pool.size(),"children":children_peak,
		"seen_directions":directions.keys(),"min_pair_m":min_gap,"max_agent_step_m":step_max,"min_driver_m":nearest,
		"step_p50_us":frames[frames.size()/2],"step_p95_us":frames[int(frames.size()*.95)],
		"step_p99_us":frames[int(frames.size()*.99)],"max_us":frames[-1],
		"chase_step_p95_mm":shake[int(shake.size()*.95)],"chase_step_max_mm":shake[-1]}))
	assert(pool.size()<=6 and children_peak==6)
	assert(step_max<20./hz and min_gap>3.8)
	assert(is_finite(max_rpm) and max_rpm>0.)

func post():
	await super.post()
	for value in args:
		if not value.begins_with("--at-gap="): continue
		# Wait for an actual following driver, never set their position.
		var gap:float=value.trim_prefix("--at-gap=").to_float()
		var ahead:=forward_at_bay()
		for i in hz*115:
			for van in w.coast_traffic.vans:
				if not van.visible or -van.basis.z.dot(ahead)<.85: continue
				var m:float=(w.tour.position-van.position).dot(ahead)
				if m<=gap and m>=gap-1.:
					print("MERGE_START gap=",m," wait_s=",float(i)/hz)
					return
			await physics_frame
		assert(false,"no vehicle reached the merge window")

func go():
	seed(7301)
	await super.go()
