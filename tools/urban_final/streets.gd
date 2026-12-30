extends "res://native/tests/test_morozov_districts.gd"
## No player transforms or collision substitutions. Start at the same travel
## points used by the touch map and steer with a held screen touch.
var city
var p
var touch
var walked := 0.
var sections := 0
var home: Vector3

func _select(index: int):
	if not demo.transit.opened: demo.transit.toggle()
	assert(demo.transit.opened)
	demo.transit.choose(index)
	assert(city.district==index and not demo.transit.opened)
	home = city.point(index) if index!=10 else city.night_city.HUB
	await process_frame
	await process_frame

func _walk(x: float,z: float):
	var at := home+Vector3(x,0,z)
	var screen := root.get_visible_rect().size
	var press := InputEventScreenTouch.new()
	press.index = 4
	press.position = touch.stick_center(screen)
	press.pressed = true
	assert(touch.handle_touch(press) and touch.stick_index==4)
	var drag := InputEventScreenDrag.new()
	drag.index = press.index
	var old: Vector3 = p.position
	var last := INF
	for i in 2200:
		var gap: Vector3 = at-p.position
		gap.y = 0
		if gap.length()<.23: break
		var local: Vector3 = p.global_basis.inverse()*gap.normalized()
		drag.position = press.position+Vector2(local.x,local.z)*touch.stick_radius(screen)
		assert(touch.handle_touch(drag) and touch.stick_index==4)
		await physics_frame
		if i%75==0:
			assert(gap.length()<last-.1,str("Blocked ",p.position," -> ",at," ",p.velocity))
			last = gap.length()
	press.pressed = false
	assert(touch.handle_touch(press))
	await physics_frame
	var end: Vector3 = p.position
	assert(Vector2(end.x-at.x,end.z-at.z).length()<.4 and p.is_on_floor(),str(end,at))
	walked += old.distance_to(end)
	print("STREET ",end," floor ",p.is_on_floor())

func _section(key: String, legs: Array):
	print("BEGIN ",key," ",p.position)
	for leg in legs: await _walk(leg[0],leg[1])
	sections += 1
	print("FINISH ",key," ",p.position)

func _run():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	demo = Demo.instantiate()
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
	if args.has("--all") or args.has("--winter"):
		await _select(0)
		await _section("North",[[-7,19],[-7,-7],[-7,-26],[0,-40],[0,-100],[100,-100],[110,-91.4],[112,-79],[111,-54]])
		await _select(2)
		await _section("Mill",[[0,100],[10,108.6],[28,109],[45,109]])
	if args.has("--all") or args.has("--exchange"):
		await _select(8)
		await _section("Exchange",[[0,5],[100,5],[100,12],[87,12],[69,12]])
		await _select(8)
		await _section("Station",[[0,26],[-10,26],[0,26],[0,6],[-12,6],[-10,14],[0,14],[0,-94]])
	if args.has("--all") or args.has("--quay"):
		await _select(9)
		await _section("Market",[[0,14],[0,-16],[-30,-16],[-23,-16],[-23,-21.7],[-23,-16],[0,-16],[0,14],[49,14],[49,56],[49,96]])
		await _section("Quay",[[49,100],[49,200],[0,200],[-100,200],[-100,300],[-144,300],[-144,308]])
	if args.has("--all") or args.has("--spire"):
		await _select(10)
		city.night_city.visit(0)
		await _section("Lantern",[[9,33],[9,70],[0,70],[0,88],[0,70]])
		city.night_city.visit(1)
		await _walk(100,21.5)
		await _walk(146,21.5)
		tap(root.get_visible_rect().size*touch.ACTIONS["USE"])
		assert(city.night_city.tower.riding)
		for i in 380: await physics_frame
		assert(not city.night_city.tower.riding and p.position.y>32. and p.is_on_floor())
		await _section("Belfry",[[146,15],[150,15],[150,-42.5],[150,15],[146,15],[146,21.5]])
	if args.has("--all"):
		assert(sections==8)
		await _select(0)
		await _walk(0,31)
	assert(sections>=2)
	demo.queue_free()
	# Fixed simulation steps finish before the audio mixer consumes stop.
	await process_frame
	OS.delay_msec(125)
	for i in 4: await process_frame
	print("STREETS_PASS sections=",sections," metres=",walked)
	quit()
