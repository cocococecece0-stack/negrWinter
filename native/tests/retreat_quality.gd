extends SceneTree
class TestWorld extends "res://native/main.gd":
	func checks():
		pass
var failures: Array[String] = []
func _initialize():
	call_deferred("run")
func check(ok: bool, name: String):
	if not ok:
		failures.append(name)
func run():
	var game := TestWorld.new()
	game.args = PackedStringArray(["--smoke","--touch"])
	game.mobile = true
	root.add_child(game)
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,1.0),"initial native resolution")
	game.quality=0
	game.apply_quality()
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,1.0),"Sharp full buffer")
	game.quality=1
	game.apply_quality()
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,1.0),"Ultra full buffer")
	game.quality=2
	game.apply_quality()
	check(game.get_viewport().scaling_3d_scale < 1.0,"Fast explicitly reduced")
	game.travel(6)
	check(game.hero.position.distance_to(game.retreat.BATH_ENTRANCE)<.1,"bath atlas arrival")
	check(not game.retreat.player_inside(game.hero.position),"outside sauna entrance")
	game.hero.position = game.retreat.BATH_CENTER+Vector3(0,0,2)
	game.retreat.tick(.16,game.hero.position,game.cam,true,true)
	check(game.retreat.inside and game.retreat.steam.emitting,"inside bath activates steam")
	game.hero.position = game.retreat.BATH_ENTRANCE
	game.retreat.tick(.16,game.hero.position,game.cam,true,true)
	check(not game.retreat.inside and not game.retreat.steam.emitting,"exit disables steam")
	# Verify the native reflection camera uses the real world, excludes its own
	# pane, and schedules only when viewed nearby. Headless dummy cannot render pixels.
	game.cam.global_position=game.retreat.MIRROR_CENTER+Vector3(0,.3,3.6)
	game.cam.look_at(game.retreat.MIRROR_CENTER,Vector3.UP)
	game.retreat.tick(.18,game.hero.position,game.cam,true,false)
	check(game.retreat.reflection_frames>0,"in-view mirror update")
	check(game.retreat.mirror_view.world_3d==game.get_world_3d(),"shared real world")
	check(game.retreat.mirror_camera.cull_mask==1,"mirror pane excluded")
	var previous: int = game.retreat.reflection_frames
	game.cam.global_position=Vector3(100,100,100)
	game.retreat.tick(.24,game.hero.position,game.cam,true,false)
	check(game.retreat.reflection_frames==previous,"far mirror no extra pass")
	game.travel(0)
	var face_found := false
	for entry in game.city.solids:
		var box: AABB = entry[0]
		if box.size.y < 10 or box.size.z < 2 or not is_instance_valid(entry[1]) or not entry[1].visible:
			continue
		game.hero.position = Vector3(box.position.x-.39,box.position.y+.5,box.get_center().z)
		if not game.wall_near():
			continue
		game.use_wall()
		if game.wallwalk.active:
			face_found=true
			break
	check(face_found,"attach real building face")
	if face_found:
		var before: Vector3=game.hero.position
		for i in range(30):
			game.climb(1.0/60.0,Vector3(0,0,-1),false)
		check(game.hero.position.y>before.y+2.0,"vertical traversal")
		game.use_wall()
		check(not game.wallwalk.active,"detach on command")
	if game.retreat.audio_available:
		check(game.retreat.sound.stream is AudioStreamMP3 and game.retreat.sound.stream.loop,"optional local loop")
	game.free()
	if failures.is_empty():
		print("NATIVE RETREAT QUALITY PASS: native buffer presets / bath map and doorway state / local steam / real shared-world mirror request / wall climb and detach / optional local loop")
	else:
		push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
