extends "res://tools/life/expedition.gd"

func _run():
	if not OS.get_cmdline_user_args().has("--life-test") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	await launch()
	demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(8)
	var world = demo.world
	var shell = demo.structure
	var id: String = shell.sections[0]
	var bay: StaticBody3D = shell.nodes[id]
	world.create_checkpoint()
	shell.damage_section(id)
	var n: int = world.events.size()
	check(n>1,"cascade")
	var safe: Vector3 = p.position
	p.position = bay.to_global(Vector3(-1.65,-.53,0))
	check(not shell.rewind_section(id) and world.events.size()==n,"blocked local group")
	shell.rewind_all()
	check(world.events.size()==n and shell.cascades.has(id),"blocked sector")
	world.restore_checkpoint()
	check(world.states[id].destroyed and bay.collision_layer==0,"blocked checkpoint")
	p.position = safe
	check(shell.rewind_section(id) and world.events.is_empty() and bay.collision_layer==1,"safe restore")
	# The same door ID cannot consume the previous district's history.
	var door := "morozov/north/demo/flat01/door"
	check(demo.interiors.interact(door),"door")
	check(city.travel(1),"leave")
	check(not world.rewind_object(door),"foreign object")
	world.rewind_sector()
	check(world.states[door].active and world.events.size()==1,"foreign sector")
	check(city.travel(0) and world.rewind_object(door),"home")
	print("CLEARANCE checks ",checks," issues ",issues.size())
	quit(int(not issues.is_empty()))
