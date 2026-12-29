extends "res://tools/interior_world/routes.gd"
## Isolate guest seating, fit at both update rates and re-enter the vertical rooms.
var guests:=0
func inspect(expected: String):
	var f=stream.active
	var s=f.stock
	if not s.extra: return
	var a=s.extra
	var at: Vector3=a.global_position
	var toward: Vector3=-a.global_basis.z
	await spawn(at+toward*1.43)
	await go(at+toward*1.22)
	var x: Vector3=p.position
	var before: int=demo.world.events.size()
	aim_at(at+Vector3.UP*.34)
	await ticks(2)
	print("GUEST ",expected," seat ",at," start ",x," eye ",p.camera.global_position)
	check(f.aim(p)==6 and stream.hint.visible,"guest aim")
	tap("USE")
	await ticks(36)
	check(a.sitting and a.fraction==1. and p.camera.position.y<.33,"guest sitting")
	check(Vector2(p.position.x-at.x,p.position.z-at.z).length()<.04,"cushion")
	keyboard(KEY_X)
	await ticks(18)
	if p.camera.current:
		# Against a wall the production camera returns to the eye. Turn towards
		# open space and require the actual third-person camera to take over.
		check(p.shoulder.enabled and p.shoulder.reach<.31,"camera obstruction")
		p.camera.rotation.y=PI
		await ticks(22)
	check(p.shoulder.enabled and p.shoulder.view.current,"third person")
	tap("USE")
	await ticks(37)
	check(not a.user and p.position.distance_to(x)<.13,"guest clear exit")
	keyboard(KEY_X)
	check(p.camera.current and demo.world.events.size()==before,"guest no history")
	guests+=1
func _run():
	Engine.physics_ticks_per_second=30 if "--30" in OS.get_cmdline_user_args() else 60
	demo=Demo.instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	p=demo.player
	city=demo.districts
	stream=p.interior_world
	touch=demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
			"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	for id in [0,8,9,10]:
		check(city.travel(id),"travel")
		var desks: Array
		match id:
			0: desks=[Vector3(-13,0,-2.9),Vector3(-13,0,6.1)]
			8: desks=[Vector3(7971,0,38.36),Vector3(8368,0,24.94)]
			9: desks=[Vector3(11980,0,-303.68)]
			10: desks=[Vector3(16003.9,0,82.66),Vector3(16203.9,0,82.66)]
		for k in desks.size():
			if id==8: city.chapter.visit(k)
			if id==10: city.night_city.visit(2*k)
			await spawn(desks[k])
			check(stream.active!=null,"entry")
			if stream.active: await inspect(stream.zone)
		if id==10:
			city.night_city.visit(1)
			var tower=city.night_city.tower
			for room in [tower.ARCHIVE,tower.DOME,tower.ROOF]:
				await spawn(tower.to_global(room+Vector3(3.,0.,0.)))
				check(stream.zone in ["noctis/archive","noctis/dome","noctis/crown"],"tower")
				var s=stream.active.stock
				await preload("audit.gd").cases(self,stream.zone)
				print("UPPER ",stream.zone," center ",s.global_position," displays ",s.pieces.mesh.get_aabb())
				var z: float=signf(s.pieces.mesh.get_aabb().get_center().z)
				await go(s.to_global(Vector3(3.,0,5.5*z)))
				await go(s.to_global(Vector3(3.,0,0.)))
				var old: WeakRef=weakref(s)
				await spawn(tower.to_global(tower.BELL))
				check(not old.get_ref(),"upper released")
		check(city.travel(0),"return")
		await ticks(18)
		check(stream.active==null,"retention")
	check(guests==7,"guest count")
	print("GUEST_VISITS guests=",guests," checks=",checks," fails=",issues.size())
	demo.free()
	quit(0 if issues.is_empty() else 1)
