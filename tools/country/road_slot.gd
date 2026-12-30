extends SceneTree
## Persistent slot round trip. Never open a developer or player save.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/interface/session.gd")
func _initialize(): call_deferred("go")
func wait_scene():
	for i in 16: await physics_frame
func go():
	if not "--disposable" in OS.get_cmdline_user_args() or FileAccess.file_exists(S.INDEX) or S.inspect(0).state!="empty":
		printerr("Requires a clean XDG_DATA_HOME and --disposable --touch")
		quit(2)
		return
	assert(S.select(0))
	assert(S.expedition(self)==OK)
	await wait_scene()
	var d=current_scene
	d.mission._set_stage(3)
	d.player.position=Vector3(0,1,19)
	d.mission._process(.016)
	assert(d.mission.completed)
	d.transit.toggle()
	d.transit.choose(0)
	d.districts.signals=255
	d.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7,"xinhai_canal":3,"lightwatch_v1":true,"echo_v1":true},true)
	G.prepare()
	var point:=G.tracks[0][106]
	d.player.position=point+Vector3.UP*.95
	d.player.rotation.y=PI
	await wait_scene()
	for vehicle in [false,true]:
		var w=d.districts.country
		if vehicle:
			assert(w.call_car())
			assert(d.player.interact_aimed() and w.driving())
			d.player.toggle_view()
		assert(d.world.save_world() and d.world.progress.has(w.SLOT))
		var before:Vector3=w.current()
		assert(S.inspect(0).region==0)
		assert(S.expedition(self)==OK)
		await wait_scene()
		d=current_scene
		w=d.districts.country
		assert(w.outside and w.driving()==vehicle,str([w.current(),w.frame,w.outside,w.driving()]))
		assert(w.current().distance_to(before)<.66 and d.world.progress.get("echo_v1",false))
		if vehicle: assert(w.tour.car.cockpit and w.tour.leave())
		assert(d.world.save_world())
		var record=d.world._read_valid_save(d.world._save_path())
		assert(record.progress.has(w.SLOT) and record.progress.lightwatch_v1 and record.progress.relays==255)
		print("RESUMED ",vehicle," ",before," -> ",w.current())
	assert(d.districts.travel(0))
	await wait_scene()
	assert(d.world.save_world() and not d.world.progress.has("open_road_v1"))
	assert(S.expedition(self)==OK)
	await wait_scene()
	assert(not current_scene.districts.country.outside and current_scene.world.progress.echo_v1)
	current_scene.queue_free()
	for i in 6: await process_frame
	print("ROAD SLOT PASS")
	quit()
