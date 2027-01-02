extends "res://tools/m1/drive.gd"
## Short measured steering pulse on the existing north approach. No grip override.
func go():
	seed(7301)
	hz=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	if not await start(): return
	Options.values.analog=1
	await mount(27,1)
	pad=d.get_node("TouchControls")
	pad.overlay.layout()
	var t=w.tour
	var car=t.car
	var start:Vector3=t.position
	var peak:=0.
	var head:=0.
	var onset:=0.
	var overshoot:=0.
	var neutral:=0.
	var contact:={}
	var error:=0.
	var samples:=PackedFloat32Array()
	button("GAS",4,true)
	for k in 4*hz:
		if k==hz: steer(.24)
		if k==hz+hz/2:
			button("STEER",2,false)
			head=car.heading
		if k==hz*2:
			button("GAS",4,false)
			button("BRAKE",3,true)
		await physics_frame
		contact[car.road_contact]=true
		peak=maxf(peak,absf(car.velocity))
		if k>=hz and k<hz+hz/2:
			samples.append(absf(car.handling.yaw_rate))
			if not onset and samples[-1]>.02:onset=float(k-hz+1)/hz
		if k>=hz+hz/2:
			overshoot=maxf(overshoot,absf(angle_difference(head,car.heading)))
			if not neutral and absf(car.handling.yaw_rate)<.02: neutral=float(k-(hz+hz/2)+1)/hz
		if car.cockpit:error=maxf(error,t.camera.global_position.distance_to(car.to_global(car.spec.eye)))
		if k>hz*2 and car.velocity<.05:break
	button("BRAKE",3,false)
	print("W11_WINTER ",JSON.stringify({"hz":hz,"pos":str(start),"peak":peak,"surface":contact.keys(),"onset_s":onset,"neutral_s":neutral,"tail_deg":rad_to_deg(overshoot),"yaw_100ms":samples[hz/10-1],"peak_yaw":Array(samples).max(),"eye_error_m":error,"metres":start.distance_to(t.position),"stopped":car.velocity}))
	var ok:bool=contact.has(car.Handling.Road.SNOW) and onset>0. and neutral>0. and peak>3. and absf(car.velocity)<.08 and error<.004
	if ok: print("W11_WINTER_PASS ",hz)
	quit(int(not ok))
