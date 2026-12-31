extends "res://tools/living_v4/scene.gd"
## Launch the production title and use real actions in its disposable slot.
## Only time, travel, and a temporary blocked floor are test fixtures.
func _run():
	var storage:=OS.get_environment("XDG_DATA_HOME")
	if not OS.is_debug_build() or "--touch" not in OS.get_cmdline_user_args() or "--disposable" not in OS.get_cmdline_user_args() or not storage.get_file().begins_with("campaign-family-leases-") or not FileAccess.file_exists(storage+"/OWNED"):
		quit(2)
		return
	await launch()
	manager=demo.causal.get_node("Neighborhood")
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(20)
	demo.world.transient=false
	await meet("alina",Vector3.FORWARD*1.55)
	check(perform("alina","invite"),"first meeting")
	demo.causal.db.advance(30.)
	check(perform("alina","visit") or perform("alina","remote"),"talk in world")
	check(perform("alina","reply"),"reply")
	demo.causal.db.advance(181.)
	check(perform("alina","pair"),"voluntary relationship")
	await spawn(Vector3(-15.,0.,-1.3))
	await ticks(37)
	check(manager.context().home and stream.inside and is_instance_valid(manager.kitchen),"actual streamed kitchen")
	if not is_instance_valid(manager.kitchen): quit(1);return
	var k=manager.kitchen
	check(perform("alina","dinner"),"one dinner")
	demo.causal.db.advance(721.)
	check(perform("alina","home"),"agreed shared home")
	demo.causal.db.advance(721.)
	# Temporarily occupy all seven potential floor footprints at shin level.
	# Layer 32 is only seen by the kitchen's all-layer placement query:
	# it leaves the player's own motion, the fixture and real floor intact.
	var obstacle:=StaticBody3D.new()
	obstacle.collision_layer=1<<31
	obstacle.collision_mask=0
	var shape:=BoxShape3D.new()
	shape.size=Vector3(5.,.09,2.1)
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	obstacle.add_child(collider)
	stream.active.add_child(obstacle)
	obstacle.position=Vector3(0,.23,1.33)
	await ticks(3)
	check(perform("alina","child"),"open family chapter")
	var id:String=manager.ui_snapshot(manager.context()).house.child_id
	await ticks(36)
	check(not id.is_empty() and not is_instance_valid(k.relative.art),"logical child valid while floor is unavailable")
	obstacle.queue_free()
	await ticks(158)
	check(k.relative.stage=="infant" and is_instance_valid(k.relative.art),"occupant returns after clearance without another family action")
	var k_id=k.relative.art.get_instance_id() if is_instance_valid(k.relative.art) else -1
	check(perform("panel","coat"),"change only a coat")
	await ticks(36)
	check(is_instance_valid(k.relative.art) and k.relative.art.get_instance_id()==k_id,"coat does not recreate or teleport infant")
	for stage in ["child","teen","adult"]:
		check(perform("alina","age"),"advance to "+stage)
		await ticks(36)
		check(is_instance_valid(k.relative.art) and k.relative.stage==stage,"one age lease "+stage)
		if not is_instance_valid(k.relative.art): continue
		var body:Node3D=k.relative.art
		var dir:Vector3=k.cup.global_position-body.global_position
		dir.y=0.
		check((-body.global_basis.z).normalized().dot(dir.normalized())>.98,"face actual tea table "+stage)
		check(stream.active.find_children("Household"+stage.capitalize(),"Node3D",true,false).size()==1,"no duplicated "+stage)
		check(manager.ui_snapshot(manager.context()).house.child_id==id,"same child across chapter")
	var undo_age:String=manager.life.event("alina","age").event_id
	check(demo.world.save_world() and demo.world.load_world(),"disk roundtrip")
	await ticks(36)
	check(manager.ui_snapshot(manager.context()).house.child_id==id and k.relative.stage=="adult","save retains child identity and age")
	check(demo.causal.restore_id(undo_age,true).ok,"restore last family age action")
	await ticks(36)
	check(manager.ui_snapshot(manager.context()).house.child_id==id and k.relative.stage=="teen","restore reprojects previous lease and no sibling")
	print("FAMILY_LEASES checks=",checks," failures=",issues)
	quit(int(not issues.is_empty()))
