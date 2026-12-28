extends SceneTree
const Air = preload("res://native/environment/air_mass.gd")
func _initialize():
	var air := Air.new()
	var peak := 0.
	var flash := 0.
	var first := 0.
	for n in 420:
		air.step(Air.Region.COAST,1,.1)
		if n==9: first = air.wetness
		peak = maxf(peak,air.rain_mm_h)
		flash = maxf(flash,air.lightning)
		assert(air.wind_velocity.length()<=18.01)
	assert(peak>33. and flash>.89 and first<.3 and air.wetness>.93)
	air.step(Air.Region.COAST,0,.1)
	assert(air.wetness>.9 and air.rainfall>.7)
	for n in 1000: air.step(Air.Region.COAST,0,.1)
	assert(air.wetness<.41 and air.rainfall<.001)
	air.step(Air.Region.CANAL,3,.1)
	assert(air.humidity>.95 and air.rain_mm_h>=13.)
	air.step(Air.Region.CHASM,0,.1)
	assert(air.rainfall==0. and air.snowfall==0.)
	for n in 420: air.step(Air.Region.CHASM,0,.1)
	assert(air.rain_mm_h>9. and air.mist>.69)
	air.step(Air.Region.NORTH,2,.1)
	var fresh := air.snow_cover
	for n in 310: air.step(Air.Region.NORTH,2,.1)
	assert(air.snow_cover>fresh+.08 and air.rainfall==0.)
	var peak_snow := air.snow_cover
	for n in 870: air.step(Air.Region.NORTH,0,.1)
	assert(air.snow_cover<peak_snow and air.wetness>.53)
	print("PASS climate storm mm/h=",peak," peak flash=",flash," first second film=",first," thaw=",air.wetness)
	quit()
