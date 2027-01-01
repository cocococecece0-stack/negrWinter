extends "res://tools/flight/pilot.gd"
## Player controls only, including the touch WING action. The two observation
## planes lie over different branches of the chasm, south of the guilds.
var held:={}
func bank_key(code:int,down:bool):
	if held.get(code,false)==down: return
	held[code]=down
	key(code,down)

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	assert(scene_id==10 and game.districts.country.frame==3)
	var hub:Vector3=game.districts.night_city.HUB+Geo.SHIFT[3]
	launch()
	var slices:=[]
	var last_x:=INF
	for j in 28*hz:
		var spot:=at()-hub
		if j%hz==0: print("RIFT_WING ",j/hz," ",spot," bearing ",f.heading)
		if spot.x< -80.: break
		var aim:=Vector2(221.,137.) if spot.z<102. and spot.x>185. else Vector2(spot.x-52.,121.)
		var delta:=aim-Geo.xz(spot)
		var error:=angle_difference(f.heading+f.turn_rate*.143,atan2(-delta.x,-delta.y))
		bank_key(KEY_A,error>.035)
		bank_key(KEY_D,error<-.035)
		bank_key(KEY_SPACE,spot.y<(41. if spot.z<96. else 13.))
		bank_key(KEY_W,absf(error)<.62)
		if last_x>spot.x:
			for x in [150.,50.,0.]:
				if last_x>x and spot.x<=x:
					slices.append(spot)
					check(spot.z>103. and spot.z<145. and spot.y>5. and spot.y<54.,"over gorge")
		last_x=spot.x
		await process_frame
		sample()
		if not air(): break
	for code in held.keys(): bank_key(code,false)
	print("RIFT_SECTIONS ",slices)
	check(slices.size()==3 and air() and max_step<80./hz+.08,"continuous flight")
	if air(): await land()
	await finish()
