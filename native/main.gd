extends Node3D
const Profiles=preload("interface/session.gd")
const InterfaceOptions=preload("interface/options.gd")
var city = preload("res://native/city.gd").new()
var hero = preload("res://native/actors/traveller.gd").new()
var car = preload("res://native/coupe.gd").new()
var retreat = preload("res://native/retreat.gd").new()
var whale = preload("res://native/leviathan.gd").new()
var cam = Camera3D.new()
var sky = ShaderMaterial.new()
var env = Environment.new()
var sun = DirectionalLight3D.new()
var rain = GPUParticles3D.new()
var weather_fill: DirectionalLight3D
var weather_material: ShaderMaterial
var args = OS.get_cmdline_user_args()
var mobile = OS.get_name() == "iOS" or args.has("--touch")
var graphics = preload("res://native/quality.gd").new()
var chase = preload("res://native/chase.gd").new()
var wallwalk = preload("res://native/wallwalk.gd").new()
var focus:=preload("unified/focus.gd").new()
var auto_glide = false
var camera_ready = false
var causal
var quality: int = 0 if mobile else 1
var music = AudioStreamPlayer.new()
# With no cleared stream, AudioStreamPlayer.stream_paused always reads false.
# Persist the user's choice independently of a playing voice.
var music_paused:=false
var start = Vector3(0, 0, 20)


func _ready():
	ready.connect(preload("res://native/core/boot/live.gd").mount.bind(self), CONNECT_ONE_SHOT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var world = WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky.shader = load("res://native/sky.gdshader")
	sky.set_shader_parameter("pano", load("res://assets/venice_sunset.hdr"))
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = .58
	env.ambient_light_sky_contribution = .95
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .88
	env.fog_enabled = true
	env.fog_light_color = Color("707b86")
	env.fog_density = .0024
	env.fog_sky_affect = .14
	env.fog_height = 7.
	env.fog_height_density = .012
	env.fog_aerial_perspective = .12
	env.glow_enabled = true
	env.glow_intensity = .25
	env.glow_bloom = .015
	env.glow_hdr_threshold = 1.65
	add_child(sun)
	sun.rotation_degrees = Vector3(-25, -14, 0)
	sun.light_angular_distance = .65
	sun.shadow_bias = .055
	sun.shadow_normal_bias = .9
	sun.light_color = Color("ffd69d")
	sun.light_energy = .82
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 72. if mobile else 124.
	add_child(city)
	add_child(car)
	car.configure(city)
	car.convoy = preload("res://native/transport/boulevard.gd").new()
	add_child(car.convoy)
	add_child(retreat)
	retreat.configure(city)
	add_child(hero)
	hero.position = start
	add_child(whale)
	add_child(cam)
	cam.fov = 59
	cam.near = .12
	cam.far = 4200
	cam.position = Vector3(.85, 1.79, 24.55)
	cam.look_at(Vector3(0, 12, -60))
	hero.animate(.016, Vector3.ZERO, false, false, 0.)
	setup()
	preload("res://native/animation_v2/director.gd").mount(self,false)
	apply_quality()
	atmosphere()
	if args.has("--photo-day"):
		day=true
		weather=1
		atmosphere()
	elif args.has("--photo-storm"):
		weather=2
		atmosphere()
	if args.has("--garden"):
		travel(3)
		flying = true
		hero.position.y = 7.
		pitch = .19
	if args.has("--show-map"):
		ui.toggle("map")
	if args.has("--motion-demo"):
		await capture_motion_demo()
		return
	if args.has("--photo"):
		if args.has("--photo-clean"):
			ui.hide()
		await get_tree().create_timer(.6).timeout
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame = (
			"atlas" if args.has("--show-map") else ("flight" if args.has("--garden") else "avenue")
		)
		if args.has("--photo-day"): frame += "-day"
		if args.has("--photo-storm"): frame += "-storm"
		if args.has("--photo-clean"): frame += "-clean"
		if args.has("--photo-4k"): frame += "-4k"
		var vp=get_viewport()
		var statistics={
			"renderer":RenderingServer.get_current_rendering_method(),
			"mode":quality_name(),
			"resolution":str(vp.get_texture().get_size()),
			"visible_primitives_counter":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			"shadow_primitives_counter":vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			"visible_draw_calls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"visible_objects":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
			"global_total_primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"snapshot":frame,
			"note":"Single actual viewport render; primitive counters are backend-specific, not world mesh totals or physical-device FPS."
		}
		var log=FileAccess.open("/tmp/"+frame+".json",FileAccess.WRITE)
		if log:
			log.store_string(JSON.stringify(statistics,"  "))
			log.close()
		print("FRAME METRICS ",JSON.stringify(statistics))
		vp.get_texture().get_image().save_png("/tmp/" + frame + ".png")
		get_tree().quit()



# Render-only QA capture. The normal move() and real animation controller are
# driven by the same touch pad and jump action used by actual gameplay. No
# player account save is written; the movie is encoded silently by CI.
func capture_motion_demo():
	if not mobile:
		push_error("Motion capture requires --touch.")
		get_tree().quit(1)
		return
	travel(0)
	day = true
	weather = 1
	atmosphere()
	ui.hide()
	var folder="/tmp/negrwinter-motion"
	DirAccess.make_dir_recursive_absolute(folder)
	var samples: Array = []
	var move_start=hero.position
	for frame in range(48):
		# Four seconds: idle, moderate walk, fast run, ordinary jump / recovery.
		var magnitude=0.0 if frame<6 or frame>=43 else (.50 if frame<19 else 1.0)
		ui.touch.pad=Vector2(0,-magnitude)
		if frame==32:
			command(KEY_SPACE)
		for tick in range(5):
			move(1.0/60.0)
		await RenderingServer.frame_post_draw
		var im=get_viewport().get_texture().get_image()
		if im.save_png(folder+"/%04d.png"%frame)!=OK:
			push_error("Could not save motion demo frame")
			get_tree().quit(1)
			return
		samples.append({"frame":frame,"position":str(hero.position),"velocity":str(vel),"grounded":grounded})
	ui.touch.pad=Vector2.ZERO
	var report=FileAccess.open(folder+"/motion.json",FileAccess.WRITE)
	if report:
		report.store_string(JSON.stringify({"fps":12,"frames":48,"travel_m":hero.position.distance_to(move_start),"samples":samples},"  "))
		report.close()
	print("MOTION_DEMO PASS frames=48 travel=",hero.position.distance_to(move_start))
	get_tree().quit(0)




var ui = preload("res://native/hud.gd").new()
var chapters = [
	"ПОСЫЛКА ИЗ ЗАВТРА",
	"ОБРАТНЫЙ ХОД",
	"БЕЛЫЙ ШУМ",
	"СТРАЖ",
	"САД ПАМЯТИ",
	"ОКО РАССВЕТА",
	"ПОСЛЕДНИЙ ВЕЧЕР",
	"ЭПИЛОГ"
]
var letters = [
	"Я исчезла семь лет назад. По моим часам прошла минута. Видишь светящийся циферблат? Осмотри спуск часов на площади. Башня не выдержит ещё одного удара. Город пуст. Все люди сейчас между двумя ударами часов.",
	"За обломками видна наша кухня. Ты всё ещё завариваешь две кружки? Верни башню Откатом. В щели между секундами я успею передать координаты.",
	"Я шла за Оррой. Этот кит пробил пять окон во льду. Пролети через них по порядку, за их краями ещё осталось немного настоящего времени.",
	"В кузне завели Стража. Он каждый вечер сбрасывает часы на 22:37. С площади видны восемь стопоров. Отпускай их по одному.",
	"Я забыла, как мы смеялись. Собери три голоса в саду. Если на последней записи услышишь папу, спроси, сколько раз он уже меня хоронил.",
	"Это папа. Две тысячи пятьсот пятьдесят семь раз я просил часы вернуть её. Останься внутри Ока на двенадцать секунд и услышь её сам.",
	"Братик, мне страшно. Рассвет разобьёт часы и вернёт городу завтра. Вечер оставит нас вдвоём на один и тот же вечер. Есть ещё третья частота. Её слышит только Орра."
]
var endings = [
	"22:38. Стрелка сдвинулась. В пустой квартире остывают две чашки. В дверь стучат.",
	"Ты открываешь дверь. Лика заваривает чай. «Семь минут, — говорит она. — Давай на этот раз потанцуем».",
	"Шесть голосов сливаются в один. Орра несёт Лику над крышами. На ладони у тебя билет на завтра."
]
var kit=preload("res://native/arsenal/kit.gd").new()
var names:Array:
	get:return kit.labels(self)
var locations = [
	"Часовая площадь", "Ледяной собор", "Кузня титанов", "Сад левиафана", "Око рассвета"
]
var points = [
	start, Vector3(-84, 0, -782), Vector3(806, 0, -92), Vector3(-818, 0, 206), Vector3(102, 0, 854)
]
var ice = [
	Vector3(-84, 9, -795),
	Vector3(-84, 16, -811),
	Vector3(-78, 23, -827),
	Vector3(-70, 34, -845),
	Vector3(-68, 49, -868)
]
var voices = [Vector3(-825, 5, 191), Vector3(-832, 12, 168), Vector3(-802, 20, 160)]
var stage = 0
var step = 0
var xp = 0
var seals = []
var hp = 100.
var ending = 0
# Shortcut compatibility only. Ownership comes from the causal inventory.
var weapon:int:
	get:return kit.slot
	set(value):kit.select(self,value)
var cool = 0.
var surge = 0.
var vel = Vector3.ZERO
var yaw = 0.
var pitch = .12
const AirSlot=preload("flight/continuation.gd")
const FlightBounds=preload("flight/atlas.gd")
var flight:=preload("flight/controller.gd").new()
var flying = false
var grounded = true
var anchor = null
var rope = 0.
var cord
var mark
var boss
var boss_hp = 8
var enemy_time = 1.8
var shots = []
var drones = []
var seconds = 0.
var hold = 0.
var weather = 0
var day = false
var light
var ready_to_play = false
var entering_morozov := false
var time_since_hit = 0.
var smoke = false
var clockpoint = Vector3(0, 22, -54)
var profile = ConfigFile.new()
var target_hp = {}
var next_gate = 0
var wave = 0
var route_time = 0.
var best = 0.
var route = []
var skyflash = 0.


func level():
	return 1 + mini(19, xp / 100)


func letter():
	return letters[stage] if stage < 7 else endings[ending]


func _notification(what):
	if what not in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]: return
	if not ready_to_play or not mobile or smoke or entering_morozov: return
	ui.touch.reset()
	if ui.menu=="":
		ui.toggle("pause")
		ui.interrupted=true
	if what==NOTIFICATION_APPLICATION_PAUSED and not car.swinging and not (ui.hub.visible and ui.hub.root_page=="title"):
		save_game()


func save_game()->bool:
	if smoke: return true
	for key in ["stage", "xp", "seals", "ending", "best"]:
		profile.set_value("run", key, get(key))
	profile.set_value("run", "day", day)
	profile.set_value("run", "weather", weather)
	profile.set_value("run", "pacific", car.checkpoint())
	if flying and not car.occupied and not car.swinging:
		var air_row:={}
		AirSlot.write(air_row,hero.position,vel,yaw,-1)
		profile.set_value("run",AirSlot.KEY,air_row)
	elif profile.has_section_key("run",AirSlot.KEY):
		profile.erase_section_key("run",AirSlot.KEY)
	if not causal: return Profiles.write(profile)
	if not causal.save_journey(profile):
		Profiles.error="Не удалось сохранить состояние мира"
		return false
	return true


func setup():
	smoke = args.has("--smoke") or args.has("--motion-demo")
	if not smoke and Profiles.load_profile(profile):
		quality = clampi(int(profile.get_value("graphics", "quality", quality)), 0, 2)
		for key in ["stage", "xp", "seals", "ending", "best"]:
			set(key, profile.get_value("run", key, get(key)))
		day = profile.get_value("run", "day", day) == true
		var saved_weather = profile.get_value("run", "weather", weather)
		if saved_weather is int and saved_weather in [0,1,2]:
			weather = saved_weather
		for legacy in ["weapon","weapon_id"]:
			if profile.has_section_key("run",legacy):profile.erase_section_key("run",legacy)
	add_child(music)
	# No cleared music assigned for this mix.
	music.volume_db = -10.
	if music.stream and not smoke and not args.has("--mesh-inventory"):
		music.play()
	music_paused = profile.get_value("audio", "paused", false) == true
	music.stream_paused=music_paused
	light = OmniLight3D.new()
	add_child(light)
	light.omni_range = 7.5
	light.light_energy = .34
	light.light_color = Color("b5c5d4")
	light.position = start + Vector3(1, 4, 1)
	weather_fill = DirectionalLight3D.new()
	add_child(weather_fill)
	weather_fill.rotation_degrees = Vector3(-32, 148, 0)
	weather_fill.light_energy = .13
	weather_fill.light_color = Color("aebaca")
	var rainmat = ParticleProcessMaterial.new()
	rainmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rainmat.emission_box_extents = Vector3(15, 1, 15)
	rainmat.direction = Vector3(-.14, -1, 0)
	rainmat.spread = 3.
	rainmat.initial_velocity_min = 18
	rainmat.initial_velocity_max = 25
	rainmat.gravity = Vector3(0, -10, 0)
	rain.process_material = rainmat
	rain.amount = 1600 if mobile else 3600
	rain.local_coords = false
	rain.preprocess = 1.2
	rain.lifetime = 1.28
	rain.visibility_aabb = AABB(Vector3(-24, -44, -24), Vector3(48, 50, 48))
	var drop = QuadMesh.new()
	drop.size = Vector2(.027, .46)
	weather_material=ShaderMaterial.new()
	weather_material.shader=load("res://native/rain_streak.gdshader")
	drop.material=weather_material
	rainmat.angle_min= -6.
	rainmat.angle_max= 6.
	rainmat.scale_min=.6
	rainmat.scale_max=1.5
	rain.draw_pass_1 = drop
	add_child(rain)
	rain.position = start + Vector3.UP * 14
	cord = city.box(Vector3.ZERO, Vector3.ONE, city.aqua)
	cord.hide()
	mark = city.hoop(Vector3.ZERO, 4, city.aqua)
	for pos in ice:
		route.append(city.hoop(pos, 4, city.flame))
	boss = Node3D.new()
	add_child(boss)
	boss.position = city.sites[1] + Vector3.UP * 15
	spawn_drones()
	if stage==1:city.shatter(city.clock)
	add_child(ui)
	for k in 6:
		if k not in seals:
			next_gate = k
			break
	if not mobile:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if stage in [2, 3, 4, 5]:
		travel(stage - 1)
	kit.clear()
	if stage == 7:
		final_sky()
	if not smoke and not args.has("--mesh-inventory") and car.restore(profile.get_value("run","pacific",{})):
		hero.position = car.position
		hero.hide()
		flying = false
		yaw = car.heading
		camera_ready = false
	elif not smoke and not args.has("--mesh-inventory"):
		AirSlot.atlas(self,profile.get_value("run",AirSlot.KEY,{}))
	causal=preload("core/causal_v4/runtime.gd").new()
	causal.install(self,true)
	kit.connect_scene(self)
	var render_observer=preload("res://native/rendering/v4/director.gd").new()
	render_observer.name="RenderV4"
	add_child(render_observer)
	# Script-only controller probes do not instantiate main.tscn children.
	if smoke and not has_node("TitanSurround"):
		var surround=load("res://native/world/details/forge.tscn").instantiate()
		surround.name="TitanSurround"
		add_child(surround)
	causal.bind_visuals($TitanSurround.facings,render_observer)
	ready_to_play = true
	if smoke and not args.has("--motion-demo"):
		call_deferred("checks")


func objective():
	if kit.locker:return "Ловец   ·   Взять из багажника" if kit.locker=="take" else "Ловец   ·   Вернуть на хранение"
	match stage:
		0:
			return "F   ·   Осмотри часы у башни"
		1:
			return "4  →  F   ·   Восстанови башню"
		2:
			return "M → Собор    •    Кольца %d/5   %.1f с" % [step, route_time]
		3:
			return "M → Кузня    •    Стопоры Стража   %d / 8" % boss_hp
		4:
			return "M → Сад    •    Голоса  %d / 3" % step
		5:
			return "M → Око    •    Удерживай  %.1f с" % (12. - hold)
		6:
			return "3 Рассвет   4 Вечер   5 Частота   → F"
	return ["Первый рассвет", "Вечер на двоих", "Третья частота"][ending]


func goal():
	match stage:
		0, 1, 6:
			return clockpoint
		2:
			return ice[step]
		3:
			return boss.position
		4:
			return voices[step]
		5:
			return city.sites[3] + Vector3.UP * 12
	return null


func travel(n):
	kit.clear()
	focus.clear()
	car.park()
	hero.show()
	var p = retreat.BATH_ENTRANCE if n == 6 else (points[n] if n < 5 else city.gates[next_gate] + Vector3(0, 1, 7))
	hero.position = p
	city.rim.last_safe = p
	yaw = 0.
	pitch = .02 if n == 6 else (.12 if n == 0 else .32)
	cam.basis=Basis.from_euler(Vector3(pitch,yaw,0))
	cam.position=p+Vector3.UP*1.24+cam.basis*Vector3(.85,.91,4.45)
	flying = false
	flight.fold(true)
	auto_glide = false
	chase.reset()
	wallwalk.reset()
	if hero.motion and not hero.motion.joints.is_empty(): hero.motion.reset()
	camera_ready = false
	vel = Vector3.ZERO
	anchor = null
	grounded = false
	enemy_time = 2.
	shots_clear()


func advance():
	stage += 1
	step = 0
	hold = 0.
	xp += 85
	kit.clear()
	if stage == 6:
		weapon = 3
		city.restore()
	if stage == 7:
		final_sky()
	save_game()


func final_sky():
	if ending == 0 and city.clock.visible:
		city.clock.hide()
	day = ending == 0
	weather = 1 if day else (0 if ending == 1 else 2)
	city.clock.rewind = ending == 1
	atmosphere()


func atmosphere():
	rain.emitting = weather != 1
	rain.amount_ratio = .57 if weather == 0 else 1.
	weather_material.set_shader_parameter("streak_tint", Color(.67,.78,.88,.45 if weather==0 else .7))
	sky.set_shader_parameter("storm", [.55, .12, .94][weather])
	sky.set_shader_parameter("dawn", 1. if day else 0.)
	city.pavement.set_shader_parameter("wet", [.89, .08, 1.][weather])
	env.fog_density = [.00235, .00073, .0043][weather]
	env.fog_light_color = Color("9fa5aa") if day else Color("52616d")
	env.fog_height_density = .0025 if weather==1 else .007
	sun.light_energy = 1.12 if day else (.43 if weather==2 else .72)
	sun.light_color = Color("ffe6cc") if day else Color("c9c4b8")
	env.ambient_light_energy = .32 if day else .34
	env.tonemap_exposure = .86 if day else (.84 if weather==2 else .96)
	weather_fill.light_energy = .095 if day else .08
	if city.has_method("set_daylight"): city.set_daylight(day)
	env.volumetric_fog_density = [.0038, .001, .0078][weather]


func quality_name() -> String:
	return graphics.NAMES[quality]


func apply_quality():
	var renderer = RenderingServer.get_current_rendering_method()
	var spec = graphics.preset(quality, mobile, renderer)
	var view = get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = spec.scale
	view.msaa_3d = spec.msaa
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	sun.shadow_enabled = spec.shadow
	sun.directional_shadow_max_distance = spec.shadow_distance
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	env.glow_enabled = spec.glow
	env.ssao_enabled = spec.ssao
	env.ssil_enabled = spec.ssil
	env.ssr_enabled = spec.ssr
	env.volumetric_fog_enabled = spec.volume
	env.volumetric_fog_length = 160.
	env.volumetric_fog_detail_spread = 2.
	env.ssao_radius = 1.65
	env.ssao_intensity = 1.8
	env.ssil_radius = 3.4
	env.ssil_intensity = .7
	print("NATIVE GRAPHICS ", quality_name(), " scale=", view.scaling_3d_scale, " renderer=", renderer)


func cycle_quality():
	quality = (quality + 1) % graphics.NAMES.size()
	apply_quality()
	if not smoke:
		profile.set_value("graphics", "quality", quality)
		Profiles.write(profile)


## Atlas has one input owner. A free-flight drag steers the pilot's heading;
## vertical look belongs to the flight camera. The rope's orbit is separate.
func apply_camera_drag(delta: Vector2) -> void:
	if not flying and anchor != null and Vector2(vel.x, vel.z).length_squared() > 9.0:
		chase.nudge(delta)
		return
	if flying and flight.enabled:
		flight.heading = wrapf(flight.heading + delta.x, -PI, PI)
		flight.scan(Vector2(0., delta.y))
		yaw = flight.heading
		pitch = clampf(flight.grade + flight.look.y, -1.27, 1.39)
		return
	yaw += delta.x
	pitch = clampf(pitch + delta.y, -1.27, 1.39)


func _input(e):
	if not ready_to_play or smoke or entering_morozov or ui.menu=="hub":
		return
	if e is InputEventMouseMotion and ui.menu=="":
		e=e.duplicate()
		e.relative*=InterfaceOptions.axis()
	if mobile and (e is InputEventScreenTouch or e is InputEventScreenDrag):
		ui.touch.handle(e)
		return
	if e is InputEventMouseMotion and ui.menu == "":
		apply_camera_drag(-e.relative * .0026)
	if e is InputEventMouseButton and e.pressed and ui.menu == "":
		if e.button_index == MOUSE_BUTTON_LEFT and not car.occupied:
			fire()
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			weapon = weapon % 5 + 1
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			weapon = (weapon + 3) % 5 + 1
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	command(e.physical_keycode)


func enter_morozov():
	if not is_inside_tree(): return
	if not save_game():
		entering_morozov=false
		ui.toggle("")
		ui.hub.open("slots")
		ui.hub.foot.text=Profiles.error
		return
	var result := Profiles.expedition(get_tree())
	if result != OK:
		entering_morozov = false
		push_error("Morozov: " + error_string(result))


func command(key):
	if entering_morozov: return
	# Direct pad commands can arrive after Hub has taken pause ownership.
	# Let it release the scene tree before a second menu or city can open.
	if ui.hub and ui.hub.visible and ui.hub.root_page=="pause" and key==KEY_ESCAPE:
		ui.hub.close()
		return
	if ui.menu == "map" and key == KEY_8:
		entering_morozov = true
		# The outgoing controller no longer owns touches during the deferred handoff.
		if mobile: ui.touch.reset()
		enter_morozov.call_deferred()
		return
	if key==KEY_L and kit.can_lock(self):
		focus.cycle(self)
		return
	if key == KEY_G and ui.menu == "":
		use_wall()
		return
	if key == KEY_F5 and ui.menu == "" and (car.occupied or flying) and not car.swinging:
		save_game()
		return
	if key == KEY_C and ui.menu == "" and car.occupied:
		car.cockpit = not car.cockpit
		camera_ready = false
		return
	if key == KEY_E and ui.menu == "":
		use_car()
		return
	if key == KEY_B:
		cycle_quality()
		return
	if key == KEY_H:
		ui.visible = not ui.visible
	if key in [KEY_ESCAPE, KEY_M, KEY_J]:
		ui.visible = true
		ui.toggle("pause" if key == KEY_ESCAPE else ("map" if key == KEY_M else "log"))
		return
	if ui.menu != "":
		if ui.menu == "map" and key >= KEY_1 and key <= KEY_7:
			travel(key - KEY_1)
			ui.toggle("")
		if key == KEY_END:
			get_tree().quit()
		if key == KEY_ENTER and stage == 7:
			stage = 0
			boss_hp = 8
			route_time = 0.
			day = false
			weather = 0
			city.clock.rewind = false
			if not city.clock.visible:
				city.clock.show()
			city.restore()
			atmosphere()
			kit.clear()
			travel(0)
			save_game()
			ui.toggle("")
		return
	if key==KEY_Y and stage!=6 and not flying:
		weapon=weapon%5+1
	if key >= KEY_1 and key <= KEY_5:
		weapon = key - KEY_0
	match key:
		KEY_F:
			if not car.occupied:
				fire()
		KEY_V:
			if car.occupied or car.swinging: return
			wallwalk.reset()
			flying = not flying
			auto_glide = false
			anchor = null
			if flying:
				flight.deploy(yaw,vel,grounded)
				grounded=false
			else:
				flight.fold()
				chase.cancel_auto()
		KEY_SPACE:
			if grounded and not flying:
				vel.y = 8.
		KEY_Q:
			if surge <= 0:
				if flying: flight.dash()
				else: vel = -cam.global_basis.z * 73
				surge = 1.4
				burst(hero.position, city.aqua)
		KEY_P:
			weather = (weather + 1) % 3
			causal.time_director.select_atlas_sky(causal.world,self)
			atmosphere()
		KEY_T:
			day = not day
			causal.time_director.select_atlas_sky(causal.world,self)
			atmosphere()
		KEY_K:
			music_paused = not music_paused
			music.stream_paused=music_paused
			InterfaceOptions.apply_mix(self)
			if not smoke:
				profile.set_value("audio", "paused", music_paused)
				Profiles.write(profile)
		KEY_F11:
			var full = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN
			)


func line(node, a, b, r):
	var axis = b - a
	if axis.length() < .001:
		return
	node.position = a + axis * .5
	node.look_at(b, Vector3.UP if abs(axis.normalized().y) < .999 else Vector3.RIGHT)
	node.scale = Vector3(r, r, axis.length())


func tether():
	var p = hero.position
	var aim = -cam.global_basis.z
	var score = 0.
	anchor = null
	for entry in city.solids:
		if not entry[1].visible or entry[1] == city:
			continue
		var b: AABB = entry[0]
		var pt = b.get_center() + Vector3.UP * b.size.y * .5
		pt.x = clampf(p.x, b.position.x, b.end.x)
		pt.z = clampf(p.z, b.position.z, b.end.z)
		var v = pt - p
		if v.y < 4 or v.length() > 118:
			continue
		var quality = v.normalized().dot(aim) + .28 - v.length() * .002
		if quality > score:
			anchor = [pt, entry[1]]
			score = quality
	if anchor:
		rope = p.distance_to(anchor[0]) * .91
		vel.y = maxf(vel.y, 9)
		vel += aim * 11
		flying = false


func wall_near() -> bool:
	return wallwalk.active or (not car.occupied and not flying and anchor == null and not wallwalk.candidate(city,hero.position).is_empty())


func use_wall():
	if wallwalk.active:
		vel=wallwalk.normal*3.6+Vector3.UP*2.7
		wallwalk.reset()
		grounded=false
		return
	if not wall_near() or not wallwalk.attach(city,hero.position):
		return
	hero.position=wallwalk.align(hero.position)
	flying=false
	auto_glide=false
	anchor=null
	vel=Vector3.ZERO
	chase.reset()
	camera_ready=false


func climb(dt: float, direction: Vector3, leap: bool):
	if leap:
		vel=wallwalk.normal*4.5+Vector3.UP*4.
		wallwalk.reset()
		grounded=false
		return
	var n: Vector3=wallwalk.normal
	var before: Vector3=hero.position
	var step=wallwalk.step(before,direction,dt)
	hero.position=step.position
	vel=(hero.position-before)/maxf(.001,dt)
	hero.rotation.y=atan2(n.x,n.z)
	yaw=hero.rotation.y
	hero.animate(dt,Vector3(direction.x*4.,-direction.z*5.7,0),false,false,0.,false,true)
	cord.hide()
	var base: Vector3=hero.position+Vector3.UP*1.35
	var end: Vector3=base+n*4.2+Vector3.UP*.6
	cam.position=cam.position.lerp(end,1.0-exp(-13.0*dt)) if camera_ready else end
	cam.look_at(base,Vector3.UP)
	camera_ready=true
	if step.done:
		vel=Vector3.ZERO
		grounded=true
		camera_ready=false


func car_near() -> bool:
	return car.occupied or (not flying and not wallwalk.active and anchor == null and hero.position.distance_to(car.position) < 5.2)


func use_car():
	if not car_near() or car.swinging: return
	if car.selector(hero.position):
		if car.cycle(hero.position): save_game()
		if mobile: ui.touch.reset()
		return
	var entering: bool = not car.occupied
	var side := 1 if entering and car.to_local(hero.position).x>0. else -1
	if not car.access(side,hero,entering): return
	if mobile: ui.touch.reset()
	anchor = null
	flying = false
	auto_glide = false
	vel = Vector3.ZERO
	cord.hide()
	chase.reset()
	yaw = car.heading
	pitch = .04
	camera_ready = false
	ui.paint()


func drive(dt: float, direction: Vector3, brake: bool, boost: bool):
	car.step(dt, direction, brake, boost, weather!=1)
	var orbit := Vector2.ZERO
	if mobile:
		ui.touch.drive.advance(dt)
		orbit = ui.touch.drive.orbit
	hero.position = car.position
	yaw = car.heading
	pitch = -.10
	var front := Vector3(-sin(yaw), 0, -cos(yaw))
	light.position = car.position + Vector3.UP * 4.
	rain.position = car.position + Vector3.UP * 14.
	if ui.rear_view(cam,car):
		camera_ready=false
		return
	if car.cockpit:
		cam.position = car.to_global(car.spec.eye)
		cam.rotation = Vector3(-.081+orbit.y,yaw+orbit.x,0.)
		camera_ready = true
		return
	var base: Vector3 = car.position + Vector3.UP * maxf(1.15,car.spec.extent.y-.47)
	front = Basis(Vector3.UP,yaw+orbit.x)*Basis(Vector3.RIGHT,orbit.y)*Vector3.FORWARD
	var end: Vector3 = base - front * (5.7 + (car.spec.extent.z-2.25) + minf(absf(car.velocity) * .055, 1.5)) + Vector3.UP * 1.7
	# Clip the actual interpolated path. Smoothing after a wall hit used
	# to leave the chase camera inside the building for several frames.
	if camera_ready: end = cam.position.lerp(end,1.-exp(-11.*dt))
	for entry in city.solids:
		var b: AABB = entry[0]
		if not entry[1].visible or absf(b.get_center().x - base.x) > 35.:
			continue
		var hit = b.grow(.19).intersects_segment(base,end)
		if hit != null: end = hit+(base-hit).normalized()*.11
	cam.position = end
	cam.look_at(base + front * 3.0, Vector3.UP)
	camera_ready = true


func move(dt):
	if not car.occupied and not car.swinging: city.rim.rescue(self)
	car.convoy.advance(dt,car,hero.position,weather!=1)
	if car.swinging:
		car.passage(dt,hero,cam)
		if not car.swinging and car.occupied: camera_ready = true
		return
	var dir = (
		Vector3(
			(
				Input.get_axis("ui_left", "ui_right")
				+ int(Input.is_key_pressed(KEY_D))
				- int(Input.is_key_pressed(KEY_A))
			),
			0,
			int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
		)
		. limit_length()
	)
	if mobile:
		dir += Vector3(ui.touch.pad.x, 0, ui.touch.pad.y)
		dir = dir.clamp(Vector3(-1,0,-1),Vector3(1,0,1)) if car.occupied else dir.limit_length()
	var boost = Input.is_key_pressed(KEY_SHIFT) or (mobile and (absf(ui.touch.pad.y)>.96 if car.occupied else (InterfaceOptions.values.autosprint and ui.touch.pad.length()>.85)))
	var dive:bool=flying and (Input.is_key_pressed(KEY_CTRL) or (mobile and ui.touch.held(KEY_SPACE)))
	var landing:bool=flying and (Input.is_key_pressed(KEY_Z) or (mobile and ui.touch.held(KEY_Z)))
	var leap = Input.is_key_pressed(KEY_SPACE) or (mobile and not flying and ui.touch.held(KEY_SPACE))
	if car.occupied:
		drive(dt, dir, leap, boost)
		return
	if wallwalk.active:
		if Input.is_key_pressed(KEY_R) or (mobile and ui.touch.held(KEY_R)):
			wallwalk.reset()
		else:
			climb(dt,dir,leap)
			return
	var forward = Basis.from_euler(Vector3(pitch, yaw, 0))
	var p = hero.position
	if not (Input.is_key_pressed(KEY_R) or (mobile and ui.touch.held(KEY_R))):
		anchor = null
	elif not anchor or not anchor[1].visible or (anchor[0] - p).dot(-forward.z) < -3:
		tether()
	if anchor:
		if flying and flight.enabled: flight.phase="tether"
		if auto_glide:
			auto_glide = false
			flying = false
		var v = anchor[0] - p
		var unit = v.normalized()
		rope = maxf(4., rope - dt * (13 if leap else 1.8))
		vel += (
			dt
			* (
				Vector3.DOWN * 21
				+ forward * dir * 25
				+ unit * maxf(0, (v.length() - rope) * 43 - vel.dot(unit) * 6)
			)
		)
		vel = vel.limit_length(54.)
	elif flying:
		if not flight.enabled: flight.deploy(yaw,vel,grounded)
		flight.agl=FlightBounds.height(self)
		flight.sample_air(self)
		var rise:=1. if leap else .58*smoothstep(.78,1.,-ui.touch.pad.y) if mobile else 0.
		if rise>0. or boost: auto_glide=false
		flight.unpowered=auto_glide
		vel=flight.step(dt,vel,Vector2(dir.x,dir.z),rise,boost,dive,landing,225.-p.y)
		yaw=flight.heading
		pitch=clampf(flight.grade+flight.look.y,-1.27,1.39)
	elif surge < 1.19:
		var wanted = dir.rotated(Vector3.UP, yaw) * (12 if boost else 5.4)
		vel.y -= dt * 22
		vel = vel.lerp(
			Vector3(wanted.x, vel.y, wanted.z), 1. - exp(-(11 if grounded else 1.05) * dt)
		)
	grounded = false
	var dest = p + vel * dt
	if flying or anchor or surge>1.19: dest=FlightBounds.sweep(self,p,dest)
	for entry in city.solids:
		var b: AABB = entry[0]
		if dest.x < b.position.x-.34 or dest.x > b.end.x+.34 or not entry[1].visible or entry[1].has_meta("relief"):
			continue
		if (
			dest.x < b.position.x - .33
			or dest.x > b.end.x + .33
			or dest.z < b.position.z - .33
			or dest.z > b.end.z + .33
		):
			continue
		if dest.y > b.end.y or dest.y + 1.7 < b.position.y:
			continue
		if p.y >= b.end.y - .1:
			dest.y = b.end.y
			vel.y = 0
			grounded = true
		elif p.y + 1.7 <= b.position.y:
			dest.y = p.y
			vel.y = 0
		elif p.x < b.position.x - .32 or p.x > b.end.x + .32:
			dest.x = p.x
			vel.x = 0
		else:
			dest.z = p.z
			vel.z = 0
	dest = city.rim.move(self,p,dest)
	hero.position = Vector3(dest.x,minf(dest.y,225.),dest.z)
	if dest.y>225.: vel.y=minf(vel.y,0.)
	if grounded and flying and vel.y<=0.:
		auto_glide = false
		flying = false
	# Only compute roof clearance when a real high fall is underway.
	var clearance = dest.y
	if not grounded and not flying and anchor == null and vel.y < -6.0:
		var top = 0.0
		for entry in city.solids:
			var box: AABB = entry[0]
			if entry[1].visible and dest.x >= box.position.x and dest.x <= box.end.x and dest.z >= box.position.z and dest.z <= box.end.z and box.end.y <= dest.y:
				top = maxf(top, box.end.y)
		clearance = dest.y - top
	if chase.should_unfold(dt, grounded, flying, anchor != null, vel.y, clearance):
		flying = true
		auto_glide = true
	if flying:
		if not flight.enabled: flight.deploy(yaw,vel,false)
		flight.measured=(hero.position-p)/dt
		flight.agl=FlightBounds.height(self)
	elif flight.enabled: flight.fold(grounded)
	var tracking := (flying or anchor != null) and Vector2(vel.x, vel.z).length_squared() > 9.0
	var angles: Vector2 = chase.follow(yaw, pitch, vel, dt) if tracking and not flying and not is_instance_valid(focus.locked) else Vector2(yaw, pitch)
	yaw = angles.x
	pitch = angles.y
	var view: Vector2 = chase.view_angles(angles, dt, tracking and not flying)
	forward = Basis.from_euler(Vector3(view.y, view.x, 0))
	hero.rotation.y = lerp_angle(hero.rotation.y, atan2(-vel.x, -vel.z), 1.0 - exp(-12 * dt)) if tracking else yaw
	hero.animate(dt, vel, flying, anchor != null, clampf(cool * 1.9, 0, 1),grounded,false)
	cord.visible = anchor != null
	if anchor:
		line(cord, hero.position + Vector3.UP * 1.45, anchor[0], .041)
	cam.basis = forward
	var base = hero.position + Vector3.UP * 1.24
	if flying:
		forward=flight.camera_basis(dt,InterfaceOptions.values.calm)
		cam.basis=forward
	var size:Vector2=get_viewport().get_visible_rect().size
	var offset = forward * (flight.chase_offset(dt,size.aspect()) if flying else Vector3(.85,.91,4.45))
	var end = base + offset
	end.y = maxf(end.y, .34)
	for entry in city.solids:
		var b: AABB = entry[0]
		if not entry[1].visible or entry[1].has_meta("relief") or abs(b.get_center().x - base.x) > b.size.x*.5+7.:
			continue
		var hit = b.grow(.21 if flying else 0.).intersects_segment(base, end)
		if hit != null:
			end = hit + (base - hit).normalized() * .27
	# Smooth movement without passing the camera through a facade. A sudden
	# travel, or a turn that would put the camera ahead of the hero, recentres.
	if not flying and camera_ready and cam.position.distance_to(base) < 14.0:
		var candidate = cam.position.lerp(end, 1.0 - exp(-12.0 * dt))
		if not tracking or (candidate - base).dot(Vector3(vel.x, 0, vel.z)) <= 0.0:
			for entry in city.solids:
				var box: AABB = entry[0]
				if entry[1].visible and not entry[1].has_meta("relief") and abs(box.get_center().x - base.x) <= box.size.x*.5+7.:
					var hit = box.intersects_segment(base, candidate)
					if hit != null:
						candidate = hit + (base - hit).normalized() * .27
			end = candidate
	cam.position = city.rim.camera(base,end)
	camera_ready = true
	cam.fov = lerpf(cam.fov, flight.fov() if flying else 59. + minf(vel.length() * .28, 16), 1.-exp(-4.*dt))
	light.position = hero.position + Vector3(1, 4, 1)
	rain.position = hero.position + Vector3.UP * 14 + vel * .45


func burst(p, material):
	if has_node("RenderV4"):
		$RenderV4.cue("dust" if material==city.flame else "echo",p,p)


func fire():
	if not kit.allowed(self) or cool>0.:return
	# The clock and pacifist story path take precedence over nearby service points.
	var story:bool=(stage in [0,1] and hero.position.distance_to(clockpoint)<110.) or (stage==3 and weapon==1 and hero.position.distance_to(boss.position)<91.)
	if stage!=6 and not story and not kit.locker and weapon in [1,4,5]:
		var zone:String=causal.atlas_target()
		if zone:
			cool=kit.DURATIONS[weapon-1]
			match weapon:
				1: causal.inspect(zone)
				4: causal.restore_id(causal.last_hit(zone))
				5:
					if kit.available():causal.strike(zone)
			return
	kit.use(self)


func hit(obj, point, damage):
	if damage > 45:
		burst(point, city.flame)
	if not is_instance_valid(obj) or not obj.visible:
		return
	if obj == boss and stage == 3:
		boss_hp = maxi(0, boss_hp - maxi(1, roundi(damage / 100.)))
		if boss_hp <= 0:
			shots_clear()
			advance()
	elif obj in drones:
		obj.set_meta("hp", obj.get_meta("hp") - damage)
		if obj.get_meta("hp") <= 0:
			drones.erase(obj)
			obj.queue_free()
			xp += 45
			save_game()
	elif obj in city.towers or obj == city.clock:
		if obj == city.clock and stage not in [0, 7]:
			return
		target_hp[obj] = target_hp.get(obj, 145) - damage
		if target_hp[obj] <= 0:
			city.shatter(obj)
			if obj == city.clock and stage == 0:
				advance()
			var token:="tower_"+str(city.towers.find(obj))
			if not profile.get_value("resolved",token,false):
				profile.set_value("resolved",token,true)
				xp += 65
			save_game()


func spawn_drones():
	wave += 1
	for k in range(mini(2 + wave, 8)):
		var drone = Node3D.new()
		add_child(drone)
		drone.set_meta("contact_id","atlas.drone.%s.%s"%[wave,k])
		drone.set_meta("hp", 80 + wave * 4)
		var base = Vector3((k % 2 * 2 - 1) * 8, 9 + k * 2, 50 + k * 4)
		drone.set_meta("base", base)
		drone.position = base
		city.box(Vector3.ZERO, Vector3(2, .65, .92), city.metal, drone)
		city.box(Vector3(0, 0, -.49), Vector3(1, .19, .1), city.flame, drone)
		for side in [-1, 1]:
			city.hoop(Vector3(1.15 * side, .32, 0), .7, city.aqua, drone, .062).rotation.x = 0.
		drones.append(drone)


func shoot(p):
	var bullet=Node3D.new()
	add_child(bullet)
	bullet.position=p
	$RenderV4.cue("release",p,p)
	shots.append([bullet, (hero.position + Vector3.UP - p).normalized() * 21, 5.])


func shots_clear():
	for shot in shots:
		shot[0].queue_free()
	shots.clear()


func encounter(dt):
	var p = hero.position
	enemy_time -= dt
	boss.visible = stage == 3
	for bot in drones:
		var b = bot.get_meta("base")
		bot.position = (
			b + Vector3(sin(seconds + b.y) * 5, cos(seconds * 2 + b.y), sin(seconds * .62) * 4)
		)
	if enemy_time <= 0 and kit.slot in [2,5] and not kit.locker and stage!=6:
		if stage == 3 and p.distance_to(boss.position) < 94 and focus.clear_path(self,boss.position,p+Vector3.UP):
			shoot(boss.position)
		elif stage > 1 or stage == 0:
			for bot in drones:
				if p.distance_to(bot.position) < 30 and focus.clear_path(self,bot.position,p+Vector3.UP):
					shoot(bot.position)
		if drones.is_empty():
			spawn_drones()
		enemy_time = 2.4
	for shot in shots.duplicate():
		var next:Vector3=shot[0].position+shot[1]*dt
		if not focus.clear_path(self,shot[0].position,next): shot[2]=0.
		shot[0].position=next
		if not shot[0].has_meta("puff") or shot[2]<=shot[0].get_meta("puff"):
			$RenderV4.cue("dust",next,next)
			shot[0].set_meta("puff",shot[2]-.10)
		shot[2] -= dt
		if shot[2]>0 and shot[0].position.distance_to(p + Vector3.UP) < 1.65:
			if kit.guarded<=0.:hp -= 22
			time_since_hit = 0
			shot[2] = 0.
			burst(p, city.flame)
		if shot[2] <= 0:
			shot[0].queue_free()
			shots.erase(shot)
	if hp <= 0:
		hp = 100
		travel(stage - 1 if stage in [2, 3, 4, 5] else 0)
	time_since_hit += dt
	if time_since_hit > 4:
		hp = minf(100, hp + dt * 6)


func tasks(dt):
	var p = hero.position
	for k in city.gates.size():
		if p.distance_to(city.gates[k] + Vector3.UP * 2.5) < 4.5 and k not in seals:
			seals.append(k)
			xp += 50
			next_gate = (k + 1) % 6
			for offset in range(1, 7):
				if (k + offset) % 6 not in seals:
					next_gate = (k + offset) % 6
					break
			burst(p, city.aqua)
			travel(5)
			save_game()
		city.portals[k].material_override = city.relic if k in seals else city.aqua
	for k in 5:
		route[k].visible = stage == 2 and k > step
	mark.visible = stage in [2, 4, 5]
	if mark.visible:
		mark.position = goal()
		mark.rotation.x = 0 if stage == 5 else PI / 2
		mark.scale = Vector3.ONE * (3. if stage == 5 else 1.)
		mark.rotation.y = seconds if stage == 4 else 0.
	if stage == 1 and city.clock.visible:
		advance()
	elif stage == 2:
		if step:
			route_time += dt
		if p.distance_to(goal()) < 5.1:
			burst(goal(), city.aqua)
			step += 1
			if step == 5:
				if best == 0 or best > route_time:
					best = route_time
				advance()
	elif stage == 4 and p.distance_to(goal()) < 5:
		burst(goal(), city.aqua)
		step += 1
		if step == 3:
			advance()
	elif stage == 5:
		if p.distance_to(goal()) < 12:
			hold += dt
			if hold >= 12:
				advance()
		else:
			hold = maxf(0, hold - dt * .25)
	if city.ruins.is_empty() and stage != 7:
		city.clock.rewind = false
	if weather == 2:
		skyflash = maxf(0, skyflash - dt * 5)
		if randf() < dt * .15:
			skyflash = 1.
		sun.light_energy = (.68 if day else .49) + skyflash * 2.7


func _physics_process(dt):
	if not ready_to_play or ui.menu != "" or smoke:
		return
	seconds += dt
	cool = maxf(0, cool - dt)
	surge = maxf(0, surge - dt)
	kit.tick(self,dt)
	if kit.can_lock(self):focus.tick(self,dt,Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_F) or (mobile and ui.touch.held(KEY_F)))
	move(dt)
	retreat.tick(dt,hero.position,cam,music_paused,smoke)
	music.volume_db=move_toward(music.volume_db,-33. if retreat.inside and retreat.audio_available else -10.,dt*30.)
	if not car.occupied and (
		Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		or Input.is_key_pressed(KEY_F)
		or (mobile and ui.touch.held(KEY_F))
	):
		fire()
	tasks(dt)
	encounter(dt)
	ui.paint()


func checks():
	var failures = []
	if mobile:
		ui.touch.verify(failures)
	move(.016)
	tether()
	if not anchor:
		failures.append("anchor")
	anchor = null
	travel(0)
	ui.toggle("map")
	ui.toggle("")
	ui.toggle("log")
	ui.toggle("")

	if mobile:
		ui.touch.press(KEY_F)
	else:
		fire()
	await get_tree().create_timer(1.).timeout
	if stage != 1 or city.clock.visible:
		failures.append("clock drive")
	weapon = 4
	cool = 0
	if mobile:
		ui.touch.press(KEY_F)
	else:
		fire()
	city._process(4.)
	tasks(.016)
	if stage != 2:
		failures.append("rewind")
	for pos in ice:
		hero.position = pos
		tasks(.1)
	travel(2)
	weapon = 1
	for k in 8:
		cool = 0
		fire()
	if stage != 4:
		failures.append("boss")
	for pos in voices:
		hero.position = pos
		tasks(.1)
	hero.position = city.sites[3] + Vector3.UP * 12
	tasks(12.1)
	if stage != 6:
		failures.append("eye")
	for k in 6:
		hero.position = city.gates[k] + Vector3.UP * 2
		tasks(.1)
	travel(0)
	weapon = 5
	cool = 0
	if mobile:
		ui.touch.press(KEY_F)
	else:
		fire()
	if ending != 2 or stage != 7:
		failures.append("gates")
	for index in [1, 0]:
		stage = 6
		ui.toggle("")
		weapon = 3 + index
		cool = 0
		fire()
		if ending != index or stage != 7:
			failures.append("ending " + str(index))
	ui.paint()
	# The single-tick smoke can create a motor voice and quit before the
	# audio mixer has ever consumed its start/stop pair.
	car.audio.silence()
	for emitter in car.convoy.voices: emitter.silence()
	# The mixer runs on wall time even under accelerated fixed-fps QA.
	var until := Time.get_ticks_msec()+170
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await get_tree().process_frame
	print("WINTER PASS" if failures.is_empty() else str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)
