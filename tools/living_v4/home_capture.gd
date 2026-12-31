extends "res://tools/living_v4/scene.gd"
## Detailed physical regression using an isolated copy of a slot from scene.gd.
## Do NOT use a normal save. There is no debug command to invent a household.
func _run():
	images=OS.get_environment("NW_LIVING_MEDIA")
	if not "--life-test" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty() or images.is_empty():
		quit(2)
		return
	await launch()
	manager=demo.causal.get_node_or_null("Neighborhood")
	if not manager or manager.life.event("alina","child").is_empty():
		print("FAIL: expected copy of completed disposable family fixture")
		quit(1)
		return
	root.disable_3d=false
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(15)
	check(city.travel(0),"city mounted")
	await spawn(Vector3(-15.,0.,-1.3))
	await ticks(36)
	check(stream.zone=="morozov/flat01" and stream.inside and is_instance_valid(manager.kitchen),"flat01 desk mounted")
	if not is_instance_valid(manager.kitchen):
		quit(1)
		return
	p.position=stream.active.to_global(Vector3(-.53,.99,1.15))
	await ticks(5)
	aim_at(manager.kitchen.cup.global_position+Vector3.UP*.044)
	await ticks(4)
	await shot("family_drawing")
	await detail_clip()
	print("LIVING_VISUAL_RETEST checks=",checks," failures=",issues)
	quit(0 if issues.is_empty() else 1)
