extends SceneTree
## Original house, world history and input ray, including an occupied restore.
func _initialize(): call_deferred("run")
func run():
	assert("--disposable" in OS.get_cmdline_user_args())
	var d=load("res://native/morozov_destructible_demo.tscn").instantiate()
	d.save_slot="wave5_panels"
	root.add_child(d)
	for i in 6: await physics_frame
	var s=d.structure
	var f=d.facades
	var w=d.world
	var host:String=s.sections[0]
	var id:=host+"/window"
	var unit:Dictionary=f.fittings[id]
	assert(f.fittings.size()==25)
	var normal:int=f.detail.visible_count
	var pose:Vector3=unit.panel.global_position
	var player=d.player
	player.position=pose+Vector3(0,-.62,-2.35)
	player.rotation.y=PI
	for i in 4: await physics_frame
	player.camera.look_at(pose)
	await physics_frame
	print("PANE ",pose," from=",player.camera.global_position," target=",player.aimed_id())
	assert(player.aimed_id()==id and player.damage_aimed())
	assert(not unit.panel.visible and not unit.panel.collision_layer and unit.stub.visible)
	assert(not w.states[host].destroyed and s.bodies.is_empty())
	assert(w.events.back().has("causal_event"))
	assert(w.save_world() and w.load_world())
	assert(unit.stub.visible and not unit.panel.collision_layer)
	player.position=pose
	assert(not s.rewind_section(id))
	player.position=pose+Vector3.FORWARD*2.3
	assert(s.rewind_section(id))
	assert(unit.panel.visible and unit.panel.collision_layer==1 and not unit.stub.visible)
	for name_key in f.fittings:
		var row:Dictionary=f.fittings[name_key]
		s.damage_section(name_key,31.)
		assert(row.fracture.visible and row.panel.collision_layer==1)
		s.damage_section(name_key,100.)
		assert(row.stub.visible and not row.panel.collision_layer)
		assert(w.rewind_object(name_key) and row.fracture.visible)
		assert(w.rewind_object(name_key) and row.panel.visible and not row.fracture.visible)
	assert(f.detail.visible_count==normal)
	s.damage_section(host)
	var active:=0
	for b in s.bodies:
		if not b.freeze: active+=1
	assert(s.bodies.size()==30 and active==18 and not unit.panel.collision_layer)
	s.rewind_all()
	assert(s.bodies.is_empty() and unit.panel.collision_layer==1 and unit.panel.visible)
	print("FACADE_PASS components=",f.fittings.size()," active=",active," visible_instances=",normal)
	d.queue_free()
	for i in 7: await process_frame
	quit()
