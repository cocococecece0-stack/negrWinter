extends "res://tools/interior_world/routes.gd"
## Reuse the production entrance walks and threshold checks from PR95.
## This test writes the title's disposable slot. Require explicit opt-in.
var scenario := {"stage":2}
var carried := {}
var solved := 0

func launch():
	root.disable_3d = true
	change_scene_to_file("res://native/main.tscn")
	await process_frame
	await process_frame
	if not current_scene.music.stream_paused: current_scene.command(KEY_K)
	current_scene.music.stop()
	OS.delay_msec(120)
	current_scene.ui.touch.press(KEY_M)
	current_scene.ui.touch.press(KEY_8)
	await process_frame
	await process_frame
	demo = current_scene
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	p = demo.player
	city = demo.districts
	stream = p.interior_world
	touch = demo.get_node("TouchControls")
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)

func press(key: String, down: bool):
	var e := InputEventScreenTouch.new()
	e.index = 5
	e.position = root.get_visible_rect().size*touch.ACTIONS[key]
	e.pressed = down
	touch.handle_touch(e)

func act(f, i: int, reverse: bool):
	aim_at(f.to_global(f.point(i)))
	await ticks(3)
	check(f.aim(p)==i,"aim "+str(i))
	tap("REWIND" if reverse else "USE")
	await ticks(35)
	check(f.target[i]!=reverse,"switch "+str(i))
	actions+=1

func inspect(expected: String):
	visited.append(expected)
	check(stream.zone==expected and stream.inside,"walk "+expected)
	if not stream.active: return
	var f = stream.active
	var life = p.life
	print("ROOM ",expected," ",f.item[1]," ",p.position)
	aim_at(f.to_global(f.point(2)))
	await ticks(2)
	press("USE",true)
	await ticks(61)
	press("USE",false)
	check(life.grip.held,"hold "+f.item[1])
	if life.grip.held:
		var before: Vector3 = f.prop.global_position
		p.camera.rotate_y(.29)
		await ticks(18)
		check(f.prop.global_position.distance_to(before)>.08,"hand travel")
		carried[f.item[1]] = true
		tap("REWIND")
	else:
		aim_at(f.to_global(f.point(2)))
		keyboard(KEY_R)
	await ticks(33)
	check(not life.grip.held and not f.target[2],"release")
	var r: Array = life.echoes.RULES.get(expected,[])
	if r.is_empty(): return
	await act(f,r[2],false)
	await act(f,r[1],false)
	await act(f,r[2],true)
	check(not f.target[r[3]],"out of order")
	await act(f,r[2],false)
	check(life.echoes.primed(f,r),"ready")
	await act(f,r[2],true)
	check(f.target[r[3]] and life.echoes.points.has(expected),"visible consequence")
	await act(f,r[3],true)
	await act(f,r[1],true)
	check(not f.target.has(true),"clear")
	solved+=1

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--life-test"):
		quit(2)
		return
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(4)
	check(p.is_physics_processing(),"atlas restored control")
	var j = p.life.climate.journal
	check(j.bind_scenario("fixture",func(): return scenario,func(saved): scenario=saved),"bind")
	demo.world.create_checkpoint()
	var t: float = p.life.climate.clock.seconds
	scenario.stage = 6
	check(j.commit_decision("fixture","fixed"),"decision")
	await ticks(12)
	demo.world.restore_checkpoint()
	check(scenario.stage==2 and is_equal_approx(t,p.life.climate.clock.seconds),"checkpoint clock")
	check(not j.commit_decision("fixture","new"),"fixed")
	await morozov()
	await aurelia()
	await xinhai()
	await noctis()
	check(city.travel(0),"return")
	await ticks(10)
	check(solved==8 and p.life.echoes.poi().size()==8,"eight locations")
	demo.world.transient = false
	check(demo.world.save_world(),"disk write")
	p.life.echoes.points = {}
	check(demo.world.load_world() and p.life.echoes.poi().size()==8,"reload")
	print("EXPEDITION ",visited.size()," rooms ",actions," actions ",solved," echoes ",carried.keys()," checks ",checks," issues ",issues.size())
	quit(int(not issues.is_empty()))
