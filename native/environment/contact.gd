extends RefCounted
## Movement observer, not a second character or vehicle controller.
signal footfall(material: StringName, point: Vector3, force: float)
var prints := preload("res://native/environment/prints.gd").new()
var wakes := preload("res://native/environment/wakes.gd").new()
var previous := Vector3.INF
var region := -1
var stride := 0.
var left := false
var impacts := 0
var grounded := false

func reset():
	stride = 0.
	previous = Vector3.INF
	grounded = false
	left = false

func surface(p: Vector3, climate) -> StringName:
	var air = climate.state
	match region:
		0:
			if climate.indoors: return &"wood"
			if p.y>.41: return &"stone"
			if air.ice>.24 and air.snow_cover<.51: return &"ice"
			if air.slush>.35: return &"wet"
			return &"snow"
		1:
			if climate.canopy.blocked: return &"stone"
			return &"wet" if air.wetness>.38 else &"stone"
		2:
			var cell := Vector2(wrapf(p.x,-50.,50.),p.z)
			if p.y<-.31 and absf(cell.y)<10.: return &"water"
			if p.y>3.2 and absf(cell.x+26.)<10. and absf(absf(cell.y)-20.)<2.: return &"wood"
			if absf(cell.x-32.)<7. and absf(absf(cell.y+300.)-7.)<1.72: return &"wood"
			return &"wet" if not climate.canopy.blocked and air.wetness>.4 else &"stone"
	return &"stone" if climate.canopy.blocked or air.wetness<.68 else &"wet"

# Optional adapter for an existing wheel contact event. No vehicle polling.
func wheel_contact(p: Vector3, direction: Vector2, load_factor: float):
	if region==0 and absf(p.y)<.32:
		prints.contact(Vector2(p.x,p.z),direction,load_factor,true)

func update(climate, dt: float):
	var scene = climate.scene
	var city = scene.districts
	# A travel can retire the old line between a render and a physics tick.
	var zone := 3 if city.night_city else (2 if city.xinhai else (1 if city.aurelia else 0))
	if zone!=climate.state.region: return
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
		var heading := travel.normalized() if speed>.14 else Vector2.RIGHT
		var foot := p+Vector3.DOWN*.9+Vector3(-heading.y,0,heading.x)*(.096 if left else -.096)
		left = not left
		var type := surface(foot,climate)
		var power := 1. if landing else clampf(.41+.067*speed,.42,1.)
		if region==0 and absf(foot.y)<.31 and not climate.canopy.blocked:
			prints.contact(Vector2(foot.x,foot.z),heading,power)
		if type==&"water": wakes.hit(Vector2(foot.x-12000.,foot.z),power)
		footfall.emit(type,foot,power)
		impacts += 1
	grounded = floor_contact
	if region==0: prints.publish(scene,climate.state,Vector2(p.x,p.z),dt)
	elif region==2: wakes.update(city,p,dt)
