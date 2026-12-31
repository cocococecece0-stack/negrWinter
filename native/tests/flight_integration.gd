extends SceneTree
## Exercise the actual world controller with its native touch input. Smoke
## mode prevents loading/saving profiles and automatic physics: we step it.
const Main=preload("res://native/main.tscn")
const Controls=preload("res://native/interface/options.gd")

var failed: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(result: bool, label: String) -> void:
	if not result:
		failed.append(label)


func button(touch, key: int) -> Vector2:
	for b in touch.buttons:
		if b[1] == key:
			return b[0].get_center()
	push_error("missing button: "+str(key))
	return Vector2(-1,-1)


func run() -> void:
	var game = Main.instantiate()
	game.args = PackedStringArray(["--smoke","--touch"])
	game.mobile = true
	root.add_child(game)
	check(game.ready_to_play and game.has_node("TitanSurround"),"main scene and authored forge")
	var dt := 1.0/60.0
	var touch = game.ui.touch
	game.travel(0)
	game.hero.position = Vector3(677,89,693)
	game.vel = Vector3(9,-13,-6)
	for i in 20:
		game.move(dt)
	check(game.flying and game.auto_glide,"roof-height fall opens the physical glider")
	var altitude: float = game.hero.position.y
	for i in 75:
		game.move(dt)
	check(game.hero.position.y<altitude-5.0 and game.vel.y<0,"glider descends; not a hover toggle")
	var base: Vector3 = game.hero.position+Vector3.UP*1.24
	var planar := Vector3(game.vel.x,0,game.vel.z)
	check((game.cam.position-base).dot(planar)<-10,"camera behind real direction of travel")
	check(absf(angle_difference(game.hero.rotation.y,atan2(-planar.x,-planar.z)))<.1,"courier faces its path")
	# Free flight steers with the camera. Orbit is reserved for a tether.
	# One drag must reach the configured axes once, leaving the stick intact.
	touch.simulate(1,touch.center-Vector2(0,83),true)
	touch.simulate(2,touch.size*.5,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.relative = Vector2(85,-42)
	var expected:=Vector2(game.yaw,game.pitch)-drag.relative*Controls.axis()*.0043
	var heading_before: float = game.flight.heading
	touch.handle(drag)
	check(absf(angle_difference(game.flight.heading,expected.x))<.001 and absf(angle_difference(game.flight.heading,heading_before))>.05,"flight controller receives drag steering exactly once")
	check(game.flight.look.x==0. and absf(game.flight.look.y)>.01,"view pitch belongs to the flight lens, not rope orbit")
	check(Vector2(game.yaw,game.pitch).is_equal_approx(expected),"single flight camera owner")
	check(game.chase.look_offset.length()<.001 and touch.held(-2),"no competing tether orbit during flight")
	touch.simulate(2,Vector2.ZERO,false)
	check(touch.held(-2),"moving finger survives look release")
	game.move(dt)
	check(absf(angle_difference(game.flight.heading,expected.x))<.001,"steering survives following physics tick")
	for i in 130:
		game.move(dt)
	check(game.chase.look_offset.length()<.001,"recentres unassisted during travel")
	touch.simulate(1,Vector2.ZERO,false)
	game.command(KEY_V)
	for i in 15:
		game.move(dt)
	check(not game.flying and game.chase.cancel_until_ground,"explicitly folding glider wins over automatic opening")
	game.travel(0)
	game.move(dt)
	touch.simulate(7,button(touch,KEY_R),true)
	game.move(dt)
	check(game.anchor!=null and game.cord.visible,"web held in real plaza")
	touch.simulate(3,touch.center-Vector2(0,65),true)
	touch.simulate(8,button(touch,KEY_SPACE),true)
	touch.simulate(7,Vector2.ZERO,false)
	game.move(dt)
	check(game.anchor==null and not game.cord.visible and touch.held(KEY_SPACE) and touch.held(-2),"only the released web is cleared")
	touch.reset()
	game.travel(0)
	touch.update_state()
	touch.press(KEY_E)
	check(game.car.swinging!=0,"reserved approach")
	for tick in 140: game.move(1./60.)
	check(game.car.occupied and not game.hero.visible,"touch door opens on foot")
	touch.update_state()
	var exposes_brake := false
	var exposes_web := false
	for b in touch.buttons:
		exposes_brake = exposes_brake or (b[1]==KEY_SPACE and b[2]=="Тормоз")
		exposes_web = exposes_web or b[1]==KEY_R
	check(exposes_brake and not exposes_web,"driving shows relevant controls only")
	# PR99 split throttle and steering. Keep checking actual acceleration.
	touch.simulate(1,button(touch,touch.GAS),true)
	check(touch.held(touch.GAS) and touch.pad.y<-.99,"throttle pedal owns the accelerating finger")
	for i in 24:
		game.move(dt)
	check(absf(game.car.velocity)>2.0,"touch acceleration drives coupe")
	touch.simulate(1,Vector2.ZERO,false)
	touch.simulate(2,button(touch,KEY_SPACE),true)
	for i in 120:
		game.move(dt)
	touch.simulate(2,Vector2.ZERO,false)
	check(absf(game.car.velocity)<=.12,"pedal reaches safe exit speed")
	touch.update_state()
	touch.press(KEY_E)
	for tick in 60: game.move(1./60.)
	check(not game.car.occupied and game.hero.visible,"brake then exit from native touch controls")
	game.free()
	if failed.is_empty():
		print("NATIVE FLIGHT PASS: falling / auto-glide / actual chase / look and move / hold-to-web / independent release / coupe controls")
	else:
		push_error(str(failed))
	quit(0 if failed.is_empty() else 1)
