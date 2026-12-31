extends "res://tools/urban_final/streets.gd"
const G = preload("res://native/country/geo.gd")
const Sites = preload("res://native/world/details/sites.gd")

func arrive(zone:int, start:Vector3):
	if city.aurelia and zone==8: assert(city.travel(0))
	assert(city.travel(zone,start))
	home=Vector3.ZERO
	for i in 32: await physics_frame
	print("Arrival ",p.position," enabled ",p.is_physics_processing()," on floor ",p.is_on_floor()," sector ",demo.get_node("WorldDetail").loaded.keys())

func _run():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	city = demo.districts
	p = demo.player
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_belfry":7},true)
	await process_frame
	await process_frame
	var args := OS.get_cmdline_user_args()
	await _select(0)
	if "--30" in args: Engine.physics_ticks_per_second=30
	if "--all" in args or "north" in args:
		await _select(0)
		await _section("north",[[-7,19],[-7,-7],[-7,-26],[0,-40],[0,-61]])
	if "--all" in args or "mill" in args:
		await _select(2)
		await _section("mill",[[0,100],[10,108.6],[28,109],[45,109]])
	if "--all" in args or "pier" in args:
		await arrive(8,Vector3(6956,1,258))
		await _section("pier",[[6956,292],[6956,309],[6956,370],[6956,389]])
	if "--all" in args or "cafe" in args:
		await arrive(8,Vector3(8326,1,9.5))
		city.chapter.set_rain(true,false)
		await _section("cafe",[[8371,9.5],[8371,15.2],[8371,9.5],[8430,9.5]])
	if "--all" in args or "canal" in args:
		await arrive(9,Vector3(11954,1,14))
		await _section("canal",[[12000,14],[12049,14]])
		city.line.sky.select(3)
		await _walk(12000,14)
		assert(demo.get_node("WorldDetail").wet)
	if "--all" in args or "stalls" in args:
		await arrive(9,Vector3(11954,1,-16))
		await _section("stalls",[[11977,-16],[11977,-21.7],[11977,-16],[12000,-16],[12046,-16]])
	if "--all" in args or "market" in args:
		await _select(10)
		city.night_city.visit(0)
		await _section("market",[[9,33],[9,70],[0,70],[0,88],[0,70]])
	if "--all" in args or "archive" in args:
		if city.district!=10: await _select(10)
		city.night_city.visit(1)
		await _walk(100,21.5)
		await _walk(146,21.5)
		tap(root.get_visible_rect().size*touch.ACTIONS["USE"])
		assert(city.night_city.tower.riding)
		for i in 380: await physics_frame
		assert(not city.night_city.tower.riding and p.position.y>32. and p.is_on_floor())
		await _section("Belfry",[[146,15],[150,15],[150,-42.5],[150,15],[146,15],[146,21.5]])
	G.prepare()
	for r in Sites.ROWS:
		if r.size()<5 or not ("--all" in args or r[0] in args): continue
		var line:PackedVector3Array=G.tracks[r[4]]
		await arrive(0,line[-21]+Vector3.UP)
		var pts: Array=[]
		for i in range(-19,-1,2): pts.append([line[i].x,line[i].z])
		pts.append([line[-1].x,line[-1].z])
		await _section(r[0],pts)
		assert(city.country.outside)
	assert(sections>0)
	if "--all" in args: assert(sections==12)
	print("V4_PASS ",sections," metres ",walked)
	demo.queue_free()
	await process_frame
	OS.delay_msec(125)
	for i in 4: await process_frame
	quit()
