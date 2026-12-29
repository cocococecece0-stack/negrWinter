extends RefCounted
## The two PR92 through passengers keep their seats. The third traveller
## waits for the next departure after getting off. Position depends on the
## reversible station clock, including when the train is out of view.
const Walker = preload("res://native/aurelia_walker.gd")
const K = preload("res://native/architecture_mesh.gd")
const PLATFORM := Vector3(-3.54,-1.651,-1.85)
const THRESHOLD := Vector3(-2.45,-1.651,-.29)
const AISLE := Vector3(.56,-1.36,-.29)
const ROW := Vector3(.56,-1.36,-1.62)
const IVORY := Color("cfddd7")
const BRASS := Color("d8a74e")
const INK := Color("223640")
var rider := Walker.new()
var seat := Vector3(1.337,-.887,-1.62)
var marker: MeshInstance3D

func install(coach: Node3D, material: Material):
	rider.name = "ExchangeTraveller"
	rider.setup(Color("4b6764"),6,"Office")
	seat.y -= .454*rider.scale.y
	coach.add_child(rider)
	var trim := K.new()
	for s: float in [-1.,1.]:
		# Six suspended handles per rail. Leave the vestibule clear.
		for z: float in [-3.93,-2.61,-1.94,1.94,2.61,3.93]:
			var top := Vector3(.962*s,1.013,z)
			var l := top+Vector3(0,-.227,-.086)
			var r := top+Vector3(0,-.227,.086)
			trim.beam(top,l,.021,.021,INK)
			trim.beam(top,r,.021,.021,INK)
			trim.beam(l,r,.033,.032,IVORY)
			trim.taper(top-Vector3.UP*.053,.082,.037,.035,BRASS,K.METAL)
		for end in [-1.,1.]:
			var at := Vector3(s*1.96,-.386,end*2.94)
			trim.box(at,Vector3(.028,.044,3.86),INK,K.METAL)
			trim.box(at+Vector3(-.064*s,1.289,0),Vector3(.033,.038,3.86),INK,K.METAL)
			for joint in [1.86,3.96]:
				trim.box(Vector3(1.963*s,-.86,joint*end),Vector3(.017,.87,.024),INK,K.METAL)
	# A schematic of the actual turnbacks, rather than invented stops.
	trim.box(Vector3(0,.93,4.738),Vector3(1.86,.031,.009),BRASS,K.LIGHT)
	for x in [-.91,.128,.91]:
		trim.box(Vector3(x,.93,4.727),Vector3(.062,.11,.012),IVORY,K.LIGHT)
	var fittings := K.place(coach,trim.bake(),"SaloonFittings",34.)
	fittings.material_override = material
	fittings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cursor := K.new()
	cursor.box(Vector3.ZERO,Vector3(.089,.148,.019),Color("58edce"),K.LIGHT)
	marker = K.place(coach,cursor.bake(),"Position",14.)
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update(dt: float, clock: float, cycle: float, z: float):
	marker.position = Vector3(lerpf(-.91,.91,(z+215.)/392.),.93,4.705)
	var phase := fposmod(clock,cycle*2.)
	var inbound := phase<cycle
	# The player disembarks before 1.67 s and boards after 4.21 s.
	# Use the opposite half of the platform while either path is active.
	var t := phase if inbound else 6.-(phase-cycle)
	var previous := rider.position
	var p := PLATFORM.lerp(THRESHOLD,smoothstep(1.22,2.09,t))
	p = p.lerp(AISLE,smoothstep(2.09,3.5,t))
	p.y = lerpf(PLATFORM.y,AISLE.y,smoothstep(-2.39,-1.46,p.x))
	p = p.lerp(ROW,smoothstep(3.5,4.32,t))
	var sit := smoothstep(4.52,5.39,t)
	p = p.lerp(seat,sit)
	if t<1.22: p.z -= z-14.
	rider.position = p
	rider.sit_fraction = sit
	rider.seated = sit>=1.
	var along := -PI*.5 if inbound else PI*.5
	var facing := along*(1.-smoothstep(3.29,3.71,t))
	if not inbound: facing = lerp_angle(along,PI,smoothstep(3.29,3.71,t))
	facing = lerp_angle(facing,PI*.5,smoothstep(4.12,4.59,t))
	rider.rotation.y = lerp_angle(-PI*.5,facing,smoothstep(.76,1.23,t))
	if dt>0. and (t>.72 or rider.pace>0.):
		var speed := minf(3.4,previous.distance_to(p)/dt) if t>1.22 else 0.
		var path := 1.9*smoothstep(1.22,2.09,t)+3.01*smoothstep(2.09,3.5,t)+1.33*smoothstep(3.5,4.32,t)
		rider.pose(path if inbound else 12.48-path,speed)
