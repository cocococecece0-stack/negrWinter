extends "res://tools/m1/qualify.gd"
## Play the actual Field car, with one temporary edge collider at the near plane.
## Identical probes before and after. Use --observe only for recording the old SHA.
func go():
	seed(7301)
	var hz:=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	if not await start(): return
	await mount(51,1)
	var t=w.tour
	var cam:Camera3D=t.camera
	t.car.cockpit=false
	t._pose()
	var home:float=t.boom
	var rail:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(.044,.48,.07)
	col.shape=box
	rail.add_child(col)
	d.add_child(rail)
	rail.global_transform=cam.global_transform.translated_local(Vector3(.075,0,-.078))
	await wait(4)
	var clipped:float=home-t.boom
	rail.queue_free()
	var biggest:=0.
	for i in hz:
		var prev:float=t.boom
		await physics_frame
		biggest=maxf(biggest,t.boom-prev)
	var restored:float=home-t.boom
	t.car.velocity=.25
	var reported:bool=t.car.status().can_exit
	var moving:bool=t.leave()
	t.car.velocity=0.
	if not moving: assert(t.leave())
	await wait(hz+6)
	assert(t.board())
	var halfway:bool=t.leave()
	if not halfway:
		await wait(hz+6)
		assert(t.leave())
	print("W11_CLEARANCE ",JSON.stringify({"hz":hz,"lane":51,"arm":home,"retract":clipped,"remainder":restored,"max_extension":biggest,"status":reported,"moving":moving,"swing_exit":halfway,"walk":p.driver==null}))
	var ok:bool=clipped>.12 and absf(restored)<.015 and biggest<.15 and not reported and not moving and not halfway and p.driver==null and p.collision_layer==2
	if ok: print("W11_CLEARANCE_PASS ",hz)
	quit(0 if ok or "--observe" in args else 1)
