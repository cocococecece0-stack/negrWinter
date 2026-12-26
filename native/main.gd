extends Node3D
var city = preload("res://native/city.gd").new()
var hero = preload("res://native/courier.gd").new()
var whale = preload("res://native/leviathan.gd").new()
var cam = Camera3D.new()
var sky = ShaderMaterial.new()
var env = Environment.new()
var sun = DirectionalLight3D.new()
var rain = GPUParticles3D.new()
var args = OS.get_cmdline_user_args()
var mobile = OS.get_name() == "iOS" or args.has("--touch")
var music = AudioStreamPlayer.new()
var start = Vector3(0, 0, 20)


func _ready():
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
	env.ambient_light_energy = 1.19
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .88
	env.fog_enabled = true
	env.fog_light_color = Color("7582ad")
	env.fog_density = .0026
	env.fog_sky_affect = .07
	env.glow_enabled = true
	env.glow_intensity = .8
	env.glow_bloom = .03
	add_child(sun)
	sun.rotation_degrees = Vector3(-41, -14, 0)
	sun.light_color = Color("ffd69d")
	sun.light_energy = .99
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 72. if mobile else 124.
	add_child(city)
	add_child(hero)
	hero.position = start
	add_child(whale)
	add_child(cam)
	cam.fov = 59
	cam.far = 2200
	cam.position = Vector3(.85, 1.79, 24.55)
	cam.look_at(Vector3(0, 12, -60))
	hero.animate(.016, Vector3.ZERO, false, false, 0.)
	setup()
	if args.has("--garden"):
		travel(3)
		flying = true
		hero.position.y = 7.
		pitch = .19
	if args.has("--show-map"):
		ui.toggle("map")
	if args.has("--photo"):
		await get_tree().create_timer(.2).timeout
		await RenderingServer.frame_post_draw
		var frame = (
			"atlas" if args.has("--show-map") else ("flight" if args.has("--garden") else "avenue")
		)
		get_viewport().get_texture().get_image().save_png("/tmp/" + frame + ".png")
		get_tree().quit()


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
	"Я исчезла семь лет назад. По моим часам прошла минута. Видишь светящийся циферблат? Обрушь башню метеором. Город пуст. Все люди сейчас между двумя ударами часов.",
	"За обломками видна наша кухня. Ты всё ещё завариваешь две кружки? Верни башню Откатом. В щели между секундами я успею передать координаты.",
	"Я шла за Оррой. Этот кит пробил пять окон во льду. Пролети через них по порядку, за их краями ещё осталось немного настоящего времени.",
	"В кузне завели Стража. Он каждый вечер сбрасывает часы на 22:37. Уклоняйся от красных сфер и бей его Молнией.",
	"Я забыла, как мы смеялись. Собери три голоса в саду. Если на последней записи услышишь папу, спроси, сколько раз он уже меня хоронил.",
	"Это папа. Две тысячи пятьсот пятьдесят семь раз я просил часы вернуть её. Останься внутри Ока на двенадцать секунд и услышь её сам.",
	"Братик, мне страшно. Метеор разобьёт часы и вернёт городу завтра. Откат оставит нас вдвоём на один и тот же вечер. Есть ещё третья частота. Её слышит только Орра."
]
var endings = [
	"22:38. Стрелка сдвинулась. В пустой квартире остывают две чашки. В дверь стучат.",
	"Ты открываешь дверь. Лика заваривает чай. «Семь минут, — говорит она. — Давай на этот раз потанцуем».",
	"Шесть голосов сливаются в один. Орра несёт Лику над крышами. На ладони у тебя билет на завтра."
]
var names = ["РПГ", "Карабин", "Метеор", "Откат", "Молния"]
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
var weapon = 3
var cool = 0.
var surge = 0.
var vel = Vector3.ZERO
var yaw = 0.
var pitch = .12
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
var rich = true
var light
var ready_to_play = false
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


func save_game():
	if smoke:
		return
	for key in ["stage", "xp", "seals", "ending", "best"]:
		profile.set_value("run", key, get(key))
	profile.save("user://tide.cfg")


func setup():
	smoke = args.has("--smoke")
	if not smoke and profile.load("user://tide.cfg") == OK:
		for key in ["stage", "xp", "seals", "ending", "best"]:
			set(key, profile.get_value("run", key, get(key)))
		if stage == 1:
			stage = 0
	add_child(music)
	music.stream = load("res://assets/second-sky.mp3")
	music.stream.loop = true
	music.volume_db = -10.
	if not smoke:
		music.play()
	light = OmniLight3D.new()
	add_child(light)
	light.omni_range = 14
	light.light_energy = 3.8
	light.light_color = Color("8fd5ff")
	light.position = start + Vector3(1, 4, 1)
	var fill = DirectionalLight3D.new()
	add_child(fill)
	fill.rotation_degrees = Vector3(-32, 148, 0)
	fill.light_energy = .38
	fill.light_color = Color("98c6ff")
	var rainmat = ParticleProcessMaterial.new()
	rainmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rainmat.emission_box_extents = Vector3(18, 1, 18)
	rainmat.direction = Vector3(-.14, -1, 0)
	rainmat.spread = 3.
	rainmat.initial_velocity_min = 18
	rainmat.initial_velocity_max = 25
	rainmat.gravity = Vector3(0, -10, 0)
	rain.process_material = rainmat
	rain.amount = 950 if mobile else 2300
	rain.lifetime = 1.28
	rain.visibility_aabb = AABB(Vector3(-24, -44, -24), Vector3(48, 50, 48))
	var drop = BoxMesh.new()
	drop.size = Vector3(.009, .37, .009)
	var film = city.mat("aecae9")
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.albedo_color.a = .29
	drop.material = film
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
	var sphere = SphereMesh.new()
	sphere.radius = 3.
	sphere.height = 6.
	city.piece(sphere, city.mat("ae1c29", .42, 2.), Vector3.ZERO, boss)
	for k in 12:
		var a = TAU * k / 12
		city.box(Vector3(sin(a), cos(a), 0) * 4.7, Vector3(1, 3.8, 1.2), city.relic, boss).rotation.z = -a
	city.hoop(Vector3.ZERO, 6.8, city.flame, boss)
	spawn_drones()
	add_child(ui)
	for k in 6:
		if k not in seals:
			next_gate = k
			break
	if not mobile:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if stage in [2, 3, 4, 5]:
		travel(stage - 1)
	if stage == 3:
		weapon = 5
	if stage == 7:
		final_sky()
	ready_to_play = true
	if smoke:
		call_deferred("checks")


func objective():
	match stage:
		0:
			return "F   ·   Метеор в башню часов"
		1:
			return "4  →  F   ·   Восстанови башню"
		2:
			return "M → Собор    •    Кольца %d/5   %.1f с" % [step, route_time]
		3:
			return "M → Кузня    •    Страж   %d / 8" % boss_hp
		4:
			return "M → Сад    •    Голоса  %d / 3" % step
		5:
			return "M → Око    •    Удерживай  %.1f с" % (12. - hold)
		6:
			return "На площади выбери 3, 4 или 5 и F"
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
	var p = points[n] if n < 5 else city.gates[next_gate] + Vector3(0, 1, 7)
	hero.position = p
	yaw = 0.
	pitch = .12 if n == 0 else .32
	flying = false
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
	if stage == 3:
		weapon = 5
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
	rain.amount_ratio = .55 if weather == 0 else 1.
	sky.set_shader_parameter("storm", [.45, .03, .97][weather])
	sky.set_shader_parameter("dawn", 1. if day else 0.)
	city.pavement.set_shader_parameter("wet", [.89, .08, 1.][weather])
	env.fog_density = [.0026, .0016, .006][weather]
	sun.light_energy = 2.25 if day else .84
	sun.light_color = Color("ffd69d") if day else Color("9aaef0")


func _input(e):
	if not ready_to_play or smoke:
		return
	if mobile and (e is InputEventScreenTouch or e is InputEventScreenDrag):
		ui.touch.handle(e)
		return
	if e is InputEventMouseMotion and ui.menu == "":
		yaw -= e.relative.x * .0026
		pitch = clampf(pitch - e.relative.y * .0026, -1.27, 1.39)
	if e is InputEventMouseButton and e.pressed and ui.menu == "":
		if e.button_index == MOUSE_BUTTON_LEFT:
			fire()
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			weapon = weapon % 5 + 1
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			weapon = (weapon + 3) % 5 + 1
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	command(e.physical_keycode)


func command(key):
	if key == KEY_H:
		ui.visible = not ui.visible
	if key in [KEY_ESCAPE, KEY_M, KEY_J]:
		ui.visible = true
		ui.toggle("pause" if key == KEY_ESCAPE else ("map" if key == KEY_M else "log"))
		return
	if ui.menu != "":
		if ui.menu == "map" and key >= KEY_1 and key <= KEY_6:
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
			weapon = 3
			travel(0)
			save_game()
			ui.toggle("")
		return
	if key >= KEY_1 and key <= KEY_5:
		weapon = key - KEY_0
	match key:
		KEY_F:
			fire()
		KEY_V:
			flying = not flying
			anchor = null
			if flying:
				vel.y = 7.
		KEY_SPACE:
			if grounded:
				vel.y = 8.
		KEY_Q:
			if surge <= 0:
				vel = -cam.global_basis.z * 73
				surge = 1.4
				burst(hero.position, city.aqua)
		KEY_P:
			weather = (weather + 1) % 3
			atmosphere()
		KEY_T:
			day = not day
			atmosphere()
		KEY_K:
			music.stream_paused = not music.stream_paused
		KEY_B:
			rich = not rich
			sun.shadow_enabled = rich
			env.glow_enabled = rich
			get_viewport().msaa_3d = Viewport.MSAA_2X if rich else Viewport.MSAA_DISABLED
			get_viewport().scaling_3d_scale = 1. if rich else .72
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


func move(dt):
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
		dir = (dir + Vector3(ui.touch.pad.x, 0, ui.touch.pad.y)).limit_length()
	var boost = Input.is_key_pressed(KEY_SHIFT) or (mobile and ui.touch.pad.length() > .96)
	var leap = Input.is_key_pressed(KEY_SPACE) or (mobile and ui.touch.held(KEY_SPACE))
	var forward = Basis.from_euler(Vector3(pitch, yaw, 0))
	var p = hero.position
	if not (Input.is_key_pressed(KEY_R) or (mobile and ui.touch.held(KEY_R))):
		anchor = null
	elif not anchor or not anchor[1].visible or (anchor[0] - p).dot(-forward.z) < -3:
		tether()
	if anchor:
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
	elif surge < 1.19:
		if flying:
			var goal_vel = (
				(
					(
						forward * dir
						+ (
							Vector3.UP
							* (
								int(leap)
								- int(
									Input.is_key_pressed(KEY_Z) or (mobile and ui.touch.held(KEY_Z))
								)
							)
						)
					)
					. limit_length()
				)
				* (64 if boost else 26)
			)
			vel = vel.lerp(goal_vel, 1. - exp(-6 * dt))
		else:
			var wanted = dir.rotated(Vector3.UP, yaw) * (12 if boost else 5.4)
			vel.y -= dt * 22
			vel = vel.lerp(
				Vector3(wanted.x, vel.y, wanted.z), 1. - exp(-(11 if grounded else 1.05) * dt)
			)
	grounded = false
	var dest = p + vel * dt
	for entry in city.solids:
		var b: AABB = entry[0]
		if abs(dest.x - b.position.x) > b.size.x + 1 or not entry[1].visible:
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
	if dest.y < 0:
		dest.y = 0
		grounded = true
		vel.y = maxf(0, vel.y)
	hero.position = dest.clamp(Vector3(-1079, 0, -1079), Vector3(1079, 225, 1079))
	hero.rotation.y = yaw
	hero.animate(dt, vel, flying, anchor != null, clampf(cool * 1.9, 0, 1))
	cord.visible = anchor != null
	if anchor:
		line(cord, hero.position + Vector3.UP * 1.45, anchor[0], .041)
	cam.basis = forward
	var base = hero.position + Vector3.UP * 1.24
	var offset = forward * Vector3(.85, .91, 5.35 if flying else 4.45)
	var end = base + offset
	end.y = maxf(end.y, .34)
	for entry in city.solids:
		var b: AABB = entry[0]
		if not entry[1].visible or abs(b.get_center().x - base.x) > 35:
			continue
		var hit = b.intersects_segment(base, end)
		if hit != null:
			end = hit + (base - hit).normalized() * .27
	cam.position = end
	cam.fov = lerpf(cam.fov, 59. + minf(vel.length() * .28, 16), dt * 4)
	light.position = hero.position + Vector3(1, 4, 1)
	rain.position = hero.position + Vector3.UP * 14 + vel * .45


func burst(p, material):
	for k in 3:
		var ring = city.hoop(p, .82, material, city, .056)
		ring.rotation = Vector3(k * .74, 0, k)
		var tween = create_tween()
		tween.tween_property(ring, "scale", Vector3.ONE * (4. + k), .37)
		tween.tween_callback(ring.queue_free)


func arc(a, b, material, noise = 0.):
	var last = a
	var count = 11 if noise > 0 else 1
	for k in count:
		var point = a.lerp(b, float(k + 1) / count)
		if k < count - 1:
			point += Vector3(randf() - .5, randf() - .5, randf() - .5) * noise
		var strand = city.box(Vector3.ZERO, Vector3.ONE, material)
		line(strand, last, point, .072)
		var tween = create_tween()
		tween.tween_interval(.13)
		tween.tween_callback(strand.queue_free)
		last = point


func fire():
	if cool > 0 or ui.menu != "":
		return
	var p = hero.position
	var origin = p + Vector3.UP * 1.25
	var near_clock = p.distance_to(clockpoint) < 110
	cool = [1.1, .115, 1.75, 1.35, .69][weapon - 1]
	if stage == 6 and near_clock and weapon >= 3:
		if weapon == 5 and seals.size() < 6:
			ui.toggle("log")
			return
		ending = weapon - 3
		arc(origin, clockpoint, city.aqua, 3.)
		if ending == 0:
			city.shatter(city.clock)
		advance()
		ui.toggle("log")
		return
	if weapon == 4:
		for event in city.ruins:
			var area: AABB = event[0].get_meta("bounds")
			if area.grow(1.).has_point(hero.position):
				travel(0)
		city.restore()
		target_hp.clear()
		city.clock.rewind = true
		burst(origin, city.aqua)
		return
	var aim = -cam.global_basis.z
	var tip = cam.position + aim * 245
	var chosen = null
	for entry in city.solids:
		if not entry[1].visible:
			continue
		var b: AABB = entry[0]
		var pt = b.intersects_segment(cam.position, tip)
		if pt != null:
			chosen = entry[1]
			tip = pt
	if (
		stage == 0
		and weapon == 3
		and near_clock
		and (clockpoint - origin).normalized().dot(aim) > .88
	):
		chosen = city.clock
		tip = clockpoint
	if (
		stage == 3
		and p.distance_to(boss.position) < 91
		and (weapon == 5 or aim.dot((boss.position - origin).normalized()) > .91)
	):
		tip = boss.position
		chosen = boss
	for bot in drones.duplicate():
		var delta = bot.position - origin
		if weapon == 5 and delta.length() < 77 and chosen != boss:
			arc(origin, bot.position, city.aqua, 2.1)
			hit(bot, bot.position, 120.)
		elif (
			delta.length() < origin.distance_to(tip)
			and aim.dot(delta.normalized()) > .996
			and chosen != boss
			and chosen != city.clock
		):
			chosen = bot
			tip = bot.position
	var damage = (
		[78, 18, 250, 0, 110][weapon - 1]
		* (1. + .06 * level())
		* (2 if seals.size() == 6 and weapon >= 3 else 1)
	)
	if weapon == 3:
		var meteor = city.piece(SphereMesh.new(), city.flame, tip + Vector3(14, 69, 3))
		meteor.scale = Vector3.ONE * 3.4
		var tween = create_tween()
		tween.tween_property(meteor, "position", tip, .77).set_trans(Tween.TRANS_QUAD).set_ease(
			Tween.EASE_IN
		)
		tween.tween_callback(meteor.queue_free)
		tween.tween_callback(hit.bind(chosen, tip, damage))
	else:
		arc(origin, tip, city.aqua if weapon == 5 else city.flame, 2.3 if weapon == 5 else 0.)
		hit(chosen, tip, damage)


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
			xp += 65
			save_game()


func spawn_drones():
	wave += 1
	for k in range(mini(2 + wave, 8)):
		var drone = Node3D.new()
		add_child(drone)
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
	var bullet = city.piece(SphereMesh.new(), city.mat("ff3724", .1, 4), p)
	bullet.scale = Vector3.ONE * 1.2
	shots.append([bullet, (hero.position + Vector3.UP - p).normalized() * 21, 5.])


func shots_clear():
	for shot in shots:
		shot[0].queue_free()
	shots.clear()


func encounter(dt):
	var p = hero.position
	enemy_time -= dt
	boss.visible = stage == 3
	boss.rotation.z = seconds * .72
	for bot in drones:
		var b = bot.get_meta("base")
		bot.position = (
			b + Vector3(sin(seconds + b.y) * 5, cos(seconds * 2 + b.y), sin(seconds * .62) * 4)
		)
	if enemy_time <= 0:
		if stage == 3 and p.distance_to(boss.position) < 94:
			shoot(boss.position)
		elif stage > 1 or stage == 0:
			for bot in drones:
				if p.distance_to(bot.position) < 30:
					shoot(bot.position)
		if drones.is_empty():
			spawn_drones()
		enemy_time = 2.4
	for shot in shots.duplicate():
		shot[0].position += shot[1] * dt
		shot[2] -= dt
		if shot[0].position.distance_to(p + Vector3.UP) < 1.65:
			hp -= 22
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
		sun.light_energy = .48 + skyflash * 3.5


func _physics_process(dt):
	if not ready_to_play or ui.menu != "" or smoke:
		return
	seconds += dt
	cool = maxf(0, cool - dt)
	surge = maxf(0, surge - dt)
	move(dt)
	if (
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
		failures.append("meteor")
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
	weapon = 5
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
	print("WINTER PASS" if failures.is_empty() else str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)
