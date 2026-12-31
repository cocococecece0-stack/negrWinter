extends SceneTree
const Plan=preload("res://native/environment/synoptic.gd")
const Air=preload("res://native/environment/air_mass.gd")
const Clock=preload("res://native/life/clock.gd")
const Ledger=preload("res://native/core/causal_v4/ledger.gd")
const Light=preload("res://native/rendering/v4/light.gd")
const EXAMPLES=[
	[0,3,179,"aurora"],[1,1,0,"sunshower"],[1,0,125,"eclipse"],[1,2,3,"storm"],
	[2,2,18,"held_rain"],[3,3,0,"chrono_storm"],[0,2,10,"blizzard"]]

func run72(key:int,restart:bool)->Array:
	var plan=Plan.new()
	var air=Air.new()
	var clock=Clock.new()
	var db=Ledger.new()
	var data:Dictionary={"front_seed":key}
	air.bind(data)
	clock.bind(data,air)
	clock.timeline=db
	var rows:=[]
	var wet_tail:=false
	var max_ice:=0.
	var max_snow:=0.
	for quarter in range(1,8641):
		var band:int=(quarter/431)%4
		# Only tests advance this ledger directly. Air still subdivides to 60 Hz.
		db.advance(.25)
		plan.sample(data.front_seed,float(db.tick)/60.)
		air.chart=plan
		clock.worker.chart=plan
		clock.advance(air,band,false,.25)
		for z in 4:
			if z!=band:air.records[z].mode=plan.switch_for(z)
		air.step(band,plan.switch_for(band),.25)
		assert(is_equal_approx(clock.seconds,float(quarter)*.25))
		if air.rainfall<.001 and air.wetness>.15 and air.wet_seconds==0.:wet_tail=true
		max_ice=maxf(max_ice,air.ice)
		max_snow=maxf(max_snow,air.snow_cover)
		if quarter%120==0:
			var names:=[]
			for j in 6:names.append(plan.cells[j].id)
			rows.append([clock.seconds,band,names,snappedf(air.wetness,.0001),snappedf(air.ice,.0001),snappedf(air.snow_cover,.0001)])
			if quarter%480==0 and not restart:print("FORECAST ",rows[-1])
		if restart and quarter%743==0:
			data=JSON.parse_string(JSON.stringify(data))
			air=Air.new()
			air.bind(data)
			clock=Clock.new()
			clock.bind(data,air)
			clock.timeline=db
			plan=Plan.new()
	for z in 4:assert(absf(air.records[z].elapsed+clock.pending[z]-2160.)<.0001)
	print("WATER ",wet_tail," ice ",max_ice," snow ",max_snow)
	assert(wet_tail and max_snow>0. and max_ice>0.)
	return rows

func _initialize():
	var plan=Plan.new()
	var found:={}
	for zone in 6:
		for slot in 48:
			for key in 64:
				var id:=Plan.choose(key,zone,slot)
				var preset:Dictionary=plan.catalog.table[id]
				assert(Plan.PLACES[zone] in plan.catalog.GROUPS[preset.area].split(" "),str([zone,id]))
				found[id]=true
	for fixture in EXAMPLES:
		var z:int=fixture[0]
		var at:float=fixture[1]*Plan.WINDOW+90.
		plan.sample(fixture[2],at)
		var r:Dictionary=plan.cells[z]
		assert(r.id==fixture[3],str([fixture,r.id]))
		var air=Air.new()
		air.bind({"front_seed":fixture[2]})
		air.chart=plan
		var flash:=0.
		var power:=0.
		for step in 165:
			plan.sample(fixture[2],at-18.+step*.2)
			air.step(z,plan.switch_for(z),.2)
			flash=maxf(flash,air.lightning)
			power=maxf(power,air.rainfall)
		if r.id in ["storm","chrono_storm"]:assert(flash>.21 and power>.81)
		if r.id=="aurora":assert(air.temperature< -8. and air.cloud<.3)
		if r.id=="sunshower":assert(power>.4 and air.cloud<.6)
		if r.id=="eclipse":assert(air.cloud<.4 and Plan.hour(at)>10.)
		if r.id=="held_rain":assert(power>.45)
		print("SEED ",fixture," s ",at," rain ",power," flash ",flash)
	var a:=run72(179,false)
	var b:=run72(179,true)
	assert(a==b and found.size()>=28)
	print("SYNOPTIC_PASS 72h, 11 reloads, ",found.size()," reachable ",found.keys())
	quit()
