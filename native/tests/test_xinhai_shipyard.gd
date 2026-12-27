extends "res://native/tests/test_aurelia.gd"
## Use the real district manager and its transient QA slot.
func _visit(z: float):
	p.position = Vector3(12024,1,z)
	city.stream(p.position)
	await process_frame
	await process_frame

func _run():
	clear_slot()
	enter()
	demo.world.progress["aurelia_stage"] = 3
	demo.world.progress["aurelia_ending"] = "send"
	assert(city.travel(9))
	var yard = city.line.yards[1]
	var port = yard.get_node("Shipyard")
	assert(yard.bit==2 and yard.workers.size()==2)
	assert(not city.line.yards[0].has_node("Shipyard"))
	await _visit(300.)
	var cell = city.tiles[port.CELL]
	var street = cell.get_node("CanalStreet")
	assert(street.multimesh.instance_count+22==cell.get_meta("distant_street").size()/20)
	assert(cell.get_node("GantryWalk/LoadingBay").mesh.get_surface_count()==1)
	assert(yard.machine.get_node("TravellingCrane").material_override==port.finish)
	assert(port.finish.get_shader_parameter("steel_n") is Texture2D)
	assert(port.finish.get_shader_parameter("slab_arm") is Texture2D)
	for mode in [1,3,2,0]:
		city.line.sky.select(mode)
		await process_frame
		await process_frame
		assert(port.finish.get_shader_parameter("wet")==(mode==3))
		assert(port.lights.size()==2 and port.lights[0].visible==(mode==0 or mode==1))
	await _visit(0.)
	assert(not port.finish and port.lights.is_empty())
	await _visit(300.)
	assert(port.lights.size()==2 and port.finish)
	assert(city.travel(8))
	clear_slot()
	print("PASS: south shipyard streaming, surface bindings, sky and isolation")
	quit()
