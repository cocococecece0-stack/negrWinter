extends Node
## Optional world interactions. The mission, venue, seat and vehicle handlers
## retain first refusal. The field guide consumes a read-only prompt.
var echoes := preload("res://native/life/echoes.gd").new()
var grip := preload("res://native/life/grip.gd").new()
var citizens := preload("res://native/life/citizens.gd").new()
var encounters := preload("res://native/life/encounters.gd").new()
var climate
var scene
var player
var pool
var dialogue
var prompt := ""
var reversible := false
var until := 0.
var message := ""
var scan := 0.
var district := -1
var history_key := Vector3i(-1,-1,-1)
var has_history := false
var hold := -1.
var hold_sector := -1
var hold_id := -1

func setup(node):
	climate = node
	scene = node.scene
	player = scene.player
	pool = node.get_node("PropResponse")
	player.life = self
	echoes.setup(self)
	grip.setup(self)
	citizens.setup(self)
	encounters.setup(self)
	var layer:=CanvasLayer.new()
	layer.name="DialogueHUD"
	layer.layer=20
	add_child(layer)
	dialogue=preload("res://native/interface/dialogue/wheel.gd").new()
	layer.add_child(dialogue)
	dialogue.attach(self)
	scene.world.after_rewind.connect(_after)
	scene.world.slot_loaded.connect(_reload)

func _reload():
	if is_instance_valid(dialogue): dialogue.close()
	encounters.clear()
	message = ""
	prompt = ""
	reversible = false
	history_key = Vector3i(-1,-1,-1)
	scan = 0.
	cancel_hold()
	pool.reset()

func _after(kind: StringName, ids: Array):
	if kind==&"sector":
		notify("Откат района · объектов %d"%ids.size() if ids.size() else "В этом районе нет более ранних событий")
	elif kind==&"restore": notify("Контрольная точка восстановлена")

func notify(text: String, duration := 2.2):
	message = text
	until = climate.clock.seconds+duration

func free_hands() -> bool:
	if grip.held or grip.returning>0. or scene.transit.opened or not player.is_physics_processing() or not player.is_inside_tree(): return false
	var stream = player.interior_world
	if stream.inside and stream.active and stream.active.aim(player)>=0: return false
	return player.aimed_id().is_empty()

func _physics_process(dt: float):
	grip.update(dt)
	if district!=climate.journal.sector():
		if is_instance_valid(dialogue): dialogue.close()
		encounters.clear()
		citizens.clear()
		district = climate.journal.sector()
		message = ""
		cancel_hold()
		scan = 0.
		pool.reset()
	if climate.clock.seconds>=until: message = ""
	if hold>=0.:
		var pressed: bool = Input.is_key_pressed(KEY_R) or scene.get_node("TouchControls").touches.values().has("REWIND")
		if not pressed or not free_hands() or hold_sector!=district or scene.world.next_event_id!=hold_id or pool.focus(player.ray) or not citizens.select().is_empty():
			cancel_hold()
		else:
			hold += dt
			if hold>=1.15:
				cancel_hold()
				scene.structure.rewind_all()
				player.viewmodel.play_action("rewind")
	scan -= dt
	if scan<=0.:
		scan = .125
		citizens.tick()
		encounters.tick()
		refresh()

func refresh():
	prompt = ""
	reversible = false
	if not free_hands(): return
	prompt = citizens.select()
	if not prompt.is_empty():
		reversible = citizens._recent(citizens.focus,95.)
		return
	var target = pool.focus(player.ray)
	if target:
		prompt = "Качнуть" if target.kind in ["Pendant","ServiceLeaf"] else "Подвинуть"
		reversible = pool.tape.available(target)
		return
	var neighborhood=scene.get_node_or_null("CausalWorld/Neighborhood")
	if neighborhood:
		prompt=neighborhood.tea_hint()
		if prompt: return
	prompt = encounters.select()
	if not prompt.is_empty():
		reversible = encounters.notes.can_undo(encounters.active.id)
		return
	var stamp := Vector3i(district,scene.world.next_event_id,scene.world.events.size())
	if stamp!=history_key:
		history_key = stamp
		has_history = false
		for i in range(scene.world.events.size()-1,-1,-1):
			if climate.journal.includes(scene.world.events[i]):
				has_history = true
				break
	reversible = has_history

func cancel_hold():
	hold = -1.

func try_use(rewind: bool) -> bool:
	if not free_hands(): return false
	if citizens.use(rewind):
		player.viewmodel.play_action("rewind" if rewind else "interact")
		refresh()
		return true
	var target = pool.focus(player.ray)
	if target:
		if pool.use(target,-player.ray.global_basis.z,rewind):
			player.viewmodel.play_action("rewind" if rewind else "interact")
		else: notify("Движение уже завершилось" if rewind else "Предмет занят",1.)
		refresh()
		return true
	var neighborhood=scene.get_node_or_null("CausalWorld/Neighborhood")
	if neighborhood and not rewind:
		var line:String=neighborhood.tea_use()
		if line:
			notify(line,3.)
			player.viewmodel.play_action("interact")
			return true
	if encounters.use(rewind): return true
	if rewind:
		refresh()
		if reversible and hold<0.:
			hold = 0.
			hold_sector = climate.journal.sector()
			hold_id = scene.world.next_event_id
			notify("Удерживайте Откат 1,2 с для возврата района",1.25)
			return true
	return false
