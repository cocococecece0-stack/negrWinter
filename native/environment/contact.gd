extends RefCounted
## Movement observer, not a second character or vehicle controller.
signal footfall(material: StringName, point: Vector3, force: float)
var prints := preload("res://native/environment/prints.gd").new()
var wakes := preload("res://native/environment/wakes.gd").new()
var previous := Vector3.INF
var region := -1
var boot := 0 # baked winter boot, 1 selects the work sole
var pulse := Vector4.ZERO
var stride := 0.
var left := false
var impacts := 0
var grounded := false

func reset():
	pulse = Vector4.ZERO
	stride = 0.
	previous = Vector3.INF
	grounded = false
	left = false

func surface(p: Vector3, climate) -> StringName:
	var air = climate.state
	var sheltered: bool = climate.canopy.covers_step(climate.scene,p)
	match region:
		0:
			if sheltered:
				return &"wood" if climate.canopy.hall(p) else &"stone"
			if p.y>.41: return &"stone"
			if air.ice>.24 and air.snow_cover<.51: return &"ice"
			if air.slush>.35: return &"wet"
			return &"snow"
		1:
			if sheltered: return &"stone"
			return &"wet" if air.wetness>.38 else &"stone"
		2:
			var cell := Vector2(wrapf(p.x,-50.,50.),p.z)
			if p.y<-.31 and absf(cell.y)<10.: return &"water"
			if p.y>3.2 and absf(cell.x+26.)<10. and absf(absf(cell.y)-20.)<2.: return &"wood"
			if absf(cell.x-32.)<7. and absf(absf(cell.y+300.)-7.)<1.72: return &"wood"
			return &"wet" if not sheltered and air.wetness>.4 else &"stone"
	return &"stone" if sheltered or air.wetness<.68 else &"wet"

# Query side of the vehicle adapter. Read-only even for a high-rate caller.
# Components are loose cover, slush, ice and retained film.
var pack := Vector4.ZERO

func surface_profile(p: Vector3, normal := Vector3.UP) -> Vector4:
	if region!=0 or absf(p.y)>.245 or normal.y<.81 or not p.is_finite(): return Vector4.ZERO
	if preload("res://native/environment/canopy.gd").hall(p): return Vector4.ZERO
	return pack

func on_struck(_kind: String, p: Vector3, energy: float):
	# At plant height only. An overhead pendant must not flatten the grass.
	if p.y<previous.y-.14: brush(p,energy*.81)

func brush(p: Vector3, weight: float):
	if previous.distance_squared_to(p)>36. or not p.is_finite(): return
	pulse = Vector4(p.x,p.y+.28,p.z,clampf(weight,.0,1.))

func wheel_contact(p: Vector3, direction: Vector2, load_factor: float):
	var surface := surface_profile(p)
	if surface==Vector4.ZERO or direction.length_squared()<.01: return
	brush(p,load_factor)
	prints.contact(Vector2(p.x,p.z),direction,load_factor*(1.-.48*surface.z),true)

func update(climate, dt: float):
	var scene = climate.scene
	var city = scene.districts
	# A travel can retire the old line between a render and a physics tick.
	var zone := 3 if city.night_city else (2 if city.xinhai else (1 if city.aurelia else 0))
	if zone!=climate.state.region: return
	pulse.w = maxf(0.,pulse.w-dt*2.7)
	pack = Vector4(climate.snow_cover,climate.state.slush,climate.state.ice,climate.wetness)
	var player = scene.player
	var p: Vector3 = player.global_position
	if region!=climate.state.region or previous.distance_squared_to(p)>9.:
		if region==0: prints.clear()
		if region==2: wakes.clear(city.canal.water)
		reset()
		region = climate.state.region
	var delta := p-previous if previous.is_finite() else Vector3.ZERO
	previous = p
	var travel := Vector2(delta.x,delta.z)
	var speed := travel.length()/maxf(.001,dt)
	var floor_contact: bool = player.is_on_floor() and player.is_physics_processing()
	if not floor_contact or speed<.13 or speed>13.:
		stride = 0.
	else:
		stride += travel.length()
	var landing := floor_contact and not grounded and delta.y<-.027
	if landing or stride>.565+.23*smoothstep(2.,8.,speed):
		stride = 0.
		var heading := travel.normalized() if speed>.14 else Vector2(-player.global_basis.z.x,-player.global_basis.z.z).normalized()
		var foot := p+Vector3.DOWN*.9+Vector3(-heading.y,0,heading.x)*(.096 if left else -.096)
		left = not left
		var type := surface(foot,climate)
		var power := 1. if landing else clampf(.41+.067*speed,.42,1.)
		if region==0 and type in [&"snow",&"ice",&"wet"]:
			var substrate := surface_profile(foot,player.get_floor_normal())
			if substrate!=Vector4.ZERO:
				var side := 1. if left else -1.
				var toe := heading.rotated(.092*side)
				var bearing := clampf(.81+.33*substrate.x-.51*substrate.z,.27,1.)
				prints.contact(Vector2(foot.x,foot.z),toe,(power+.19)*bearing,false,side,boot)
		if type==&"water": wakes.hit(Vector2(foot.x-12000.,foot.z),power)
		footfall.emit(type,foot,power)
		impacts += 1
	grounded = floor_contact
	if region==0: prints.publish(scene,climate.state,Vector2(p.x,p.z),dt)
	elif region==2: wakes.update(city,p,dt)
