extends "res://tools/life/expedition.gd"
## Actual central berth (index 1), not a mocked route or free camera.
func _run():
	assert(OS.get_cmdline_user_args().has("--disposable") and not OS.get_environment("XDG_DATA_HOME").is_empty())
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(9)
	await ticks(8)
	assert(city.xinhai)
	city.canal.visit(city,1)
	await ticks(4)
	var port=city.canal.port(city)
	assert(is_instance_valid(port) and port.index==1)
	p.position=port.global_position+Vector3(.4,.92,port.bank*12.)
	p.velocity=Vector3.ZERO
	await ticks(6)
	var from:Vector3=p.global_position
	tap("USE")
	await ticks(12)
	assert(port.aboard and not p.is_physics_processing())
	for i in 700:
		await physics_frame
		if p.is_physics_processing(): break
	await ticks(8)
	assert(p.is_physics_processing() and p.is_on_floor() and not port.aboard)
	assert(absf(p.position.z-from.z)>18.)
	print("XH_FERRY_PASS actual central berth ",from," -> ",p.position)
	quit()
