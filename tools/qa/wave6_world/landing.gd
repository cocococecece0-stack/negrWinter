extends "res://tools/qa/world_detail_v4/routes.gd"
const Landing=preload("res://native/world/streets/landing.gd")
func _run():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size=Vector2i(1559,720)
	demo=Demo.instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	city=demo.districts
	p=demo.player
	touch=demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send"},true)
	await process_frame
	await _select(0)
	await arrive(8,Vector3(6955.,1.,Landing.Z))
	var deck:=demo.find_child("WestLanding",true,false) as StaticBody3D
	assert(deck and deck.get_shape_owners().size()==4)
	var world:=p.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for j in 42:
		var at:=deck.global_position+Vector3(-j-.5,0,0)
		var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1)
		var hit:=world.intersect_ray(ray)
		assert(not hit.is_empty() and hit.collider==deck and absf(hit.position.y-Landing.TOP)<.01,str([at,hit]))
	await _section("WestLanding",[[6951.,Landing.Z],[6929.,Landing.Z],[6909.3,Landing.Z],[6928.,Landing.Z],[6954.,Landing.Z]])
	assert(walked>88. and city.district==8 and not city.country.outside)
	print("LANDING_PASS ",walked," m both directions, 42 rays")
	demo.queue_free()
	for i in 4: await process_frame
	quit()
