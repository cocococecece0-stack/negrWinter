extends SceneTree
## Existing progress uses JSON. A visit, a reload or a missed frame must not
## restart the storm, regenerate its flash, or transfer northern ice to the sea.
const Air = preload("res://native/environment/air_mass.gd")

func _simulate(fps: int) -> Dictionary:
	var air := Air.new()
	var progress := {}
	air.bind(progress)
	for i in 4*fps: air.step(1,0,1./fps)
	air.step(1,1,1./fps)
	assert(air.rainfall>0. and air.rainfall<.1 and air.wetness<.05)
	for i in 35*fps-1: air.step(1,1,1./fps)
	var age := air.age
	var rain := air.rain_mm_h
	assert(rain>34. and air.wetness>.85)
	for i in 82*fps: air.step(2,3,1./fps)
	assert(air.wind_velocity.length()>3. and air.humidity>.93)
	for i in 61*fps: air.step(3,0,1./fps)
	assert(air.phase=="Ночной шторм" and air.rain_mm_h>18.)
	for i in 80*fps: air.step(0,2,1./fps)
	var bank := air.snow_cover
	assert(air.visibility_m<140. and bank>.55 and air.ice>0.)
	for i in 80*fps: air.step(0,0,1./fps)
	assert(air.snow_cover<bank and air.slush>.5)
	for i in 70*fps: air.step(0,1,1./fps)
	assert(air.ice>.34 and air.slush==0.)
	var restored := Air.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(progress,"",false,true))
	restored.bind(saved)
	assert(restored.preset_for(2)==3)
	restored.step(1,1,0.)
	assert(absf(restored.age-age)<.00001 and absf(restored.rain_mm_h-rain)<.00001)
	assert(restored.ice==0. and restored.snow_cover==0.)
	for i in 130*fps:
		air.step(1,0,1./fps)
		restored.step(1,0,1./fps)
		assert(air.wind_velocity.is_equal_approx(restored.wind_velocity))
	assert(restored.rainfall<.001 and restored.wetness<.3)
	return saved

func _initialize():
	var a := _simulate(30)
	var b := _simulate(60)
	for i in 4:
		for key in a[Air.KEY][i]:
			assert(absf(a[Air.KEY][i][key]-b[Air.KEY][i][key])<.00001,key)
	var legacy := {"climate_v2":[null,{},{"age":"bad"},{}],"weather":2}
	var air := Air.new()
	air.bind(legacy)
	air.step(0,legacy.weather,.05)
	assert(air.mode==2 and air.phase=="Метель")
	print("PASS four fronts, thaw, ice, 30/60 Hz, interleaved trips and serialized continuation")
	quit()
