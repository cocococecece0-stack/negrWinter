extends SceneTree
const Clock = preload("res://native/life/clock.gd")
const Air = preload("res://native/environment/air_mass.gd")

func trial(hz: int) -> Array:
	var data := {"weather":2,"aurelia_rain":true}
	var air := Air.new()
	var clock := Clock.new()
	air.bind(data)
	clock.bind(data,air)
	for i in 63*hz:
		var zone := 2 if i<53*hz+hz/2 else 0
		clock.advance(air,zone,false,1./hz)
		air.step(zone,air.preset_for(zone),1./hz)
		if i==16*hz+hz/2-1:
			data = JSON.parse_string(JSON.stringify(data))
			air = Air.new()
			air.bind(data)
			clock = Clock.new()
			clock.bind(data,air)
	assert(is_equal_approx(clock.seconds,63.))
	for i in 4: assert(is_equal_approx(air.records[i].elapsed+clock.pending[i],63.))
	assert(air.records[1].film>.05 and air.records[3].rain_mm_h>10.)
	assert(air.mode==2 and air.age>62.99)
	return air.records

func _initialize():
	var a := trial(30)
	var b := trial(60)
	for i in 4:
		for k in a[i]: assert(is_equal_approx(a[i][k],b[i][k]))
	print("PASS four reservoirs, inactive storm, fractional transfer, JSON restart, 30/60 Hz")
	quit()
