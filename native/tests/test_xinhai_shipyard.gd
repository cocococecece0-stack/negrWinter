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
	assert(cell.get_node("DockCrane").mesh==port.meshes.crane)
	assert(cell.get_node("DockCrane").mesh.get_aabb().position.y>11.31)
	var elevations := 0
	for part in cell.get_meta("outside"):
		if part is MeshInstance3D and part.mesh in [port.meshes.office,port.meshes.fabrication]:
			elevations += 1
	assert(elevations==4 and port.tools.size()==4)
	var cached = port.meshes.shed
	assert(yard.machine.get_node("TravellingCrane").material_override==port.finish)
	var pendant := yard.get_node("Pendant") as MeshInstance3D
	assert(pendant.mesh.get_surface_count()==1)
	var mobile: bool = city.Visual.mobile()
	assert(pendant.mesh==port.close_mesh)
	assert(pendant.mesh.surface_get_array_index_len(0)==(9692 if mobile else 18764)*3)
	assert(pendant.get_node("Lens").mesh.surface_get_array_index_len(0)==(12 if mobile else 24)*3)
	assert(port.distant_mesh.surface_get_array_index_len(0)==2056*3)
	assert(pendant.mesh.get_aabb().size.distance_to(Vector3(2.249,1.585,.882))<.012)
	var controls := pendant.material_override as ShaderMaterial
	for slot in ["steel","steel_n","steel_arm","legends"]:
		var map := controls.get_shader_parameter(slot) as Texture2D
		assert(map and map.get_width()==(1024 if mobile else 2048))
	for slot in ["mill","mill_n","mill_arm"]:
		assert(controls.get_shader_parameter(slot) is Texture2D)
		assert(controls.get_shader_parameter(slot)==port.finish.get_shader_parameter(slot))
	yard.refresh(2,0)
	assert(controls.get_shader_parameter("powered") and not controls.get_shader_parameter("travelling"))
	yard.refresh(2,2)
	assert(controls.get_shader_parameter("travelling"))
	yard.refresh(0,0)
	assert(not controls.get_shader_parameter("powered"))
	assert(port.finish.get_shader_parameter("steel_n") is Texture2D)
	assert(port.finish.get_shader_parameter("slab_arm") is Texture2D)
	for mode in [1,3,2,0]:
		city.line.sky.select(mode)
		await process_frame
		await process_frame
		assert(port.finish.get_shader_parameter("wet")==(mode==3))
		assert(port.lights.size()==2 and port.lights[0].visible==(mode==0 or mode==1))
	p.position = Vector3(11983,1,296)
	await process_frame
	await process_frame
	for item in port.tools: assert(item.visible)
	assert(pendant.mesh==port.distant_mesh)
	await _visit(0.)
	assert(not port.finish and port.lights.is_empty())
	await _visit(300.)
	assert(port.lights.size()==2 and port.finish and port.meshes.shed==cached)
	assert(pendant.mesh==port.close_mesh)
	assert(city.travel(8))
	clear_slot()
	print("PASS: south shipyard streaming, surface bindings, sky and isolation")
	quit()
