extends RefCounted
## One optional cosmetic record in WorldState's existing checksummed sector payload.
## No grants or inventory. Rewind restores the timeline, not player preferences.
const KEY := "appearance_v1"
const Catalog = preload("res://assets/skins/v4/catalog.tres")
const Fleet = preload("res://native/transport/garage/catalog.gd").Fleet
const Session = preload("../session.gd")
const Options = preload("options.gd")

static func read(world) -> Dictionary:
	if not is_instance_valid(world): return {}
	var value=world.extra_fields.get(KEY,{"version":1,"equipped_outfit_id":"","slots":{},"vehicles":{}})
	if not (value is Dictionary and value.get("version")==1): return {}
	var outfit=value.get("equipped_outfit_id")
	if not outfit is String or (outfit!="" and not Catalog.outfits.has(outfit)): return {}
	if not value.get("slots") is Dictionary or not value.get("vehicles") is Dictionary: return {}
	if outfit=="" and not value.slots.is_empty(): return {}
	for slot in value.slots:
		if slot not in Catalog.SLOTS: return {}
		var item=value.slots[slot]
		if item not in [slot+"0",slot+"1",""] or (slot=="gloves" and item==""): return {}
		if Catalog.resolve(outfit,value.slots).get(slot,"")!=item: return {}
	for key in value.vehicles:
		if not Fleet.any(func(row):return row.key==key) or not Options.valid(value.vehicles[key]): return {}
	return value.duplicate(true)

static func attach(motion):
	if not motion.game.get("causal"): return
	var world=motion.game.causal.world
	var refresh:=restore.bind(motion)
	if not world.timeline_loaded.is_connected(refresh): world.timeline_loaded.connect(refresh)
	restore(motion)

static func restore(motion):
	if not is_instance_valid(motion) or not motion.is_inside_tree(): return
	var data:=read(motion.game.causal.world)
	var key:String=data.get("equipped_outfit_id","")
	var slots:Dictionary=data.get("slots",{})
	if motion.body.chosen==key and motion.body.slots==slots: return
	# Body.select gives flight priority and resumes this choice after landing.
	motion.body.chosen=key
	motion.body.slots=slots.duplicate()
	motion.body.failed=false
	if not (motion.game.player.flight.enabled if motion.north else motion.game.flying):
		motion.wardrobe(key,slots)

static func writable(game) -> bool:
	if not is_instance_valid(game) or not game.is_inside_tree() or not game.causal: return false
	var core=game.causal
	var w=core.world
	return is_instance_valid(w) and w.save_slot==Session.slot(Session.active) and not w.transient and not w.incompatible_slot and not w.has_meta("ticket_read_only") and w.batch_depth==0 and not core.db.busy and not read(w).is_empty()

static func commit(game, data:Dictionary) -> bool:
	if not writable(game): return false
	var world=game.causal.world
	var old=world.extra_fields.get(KEY)
	world.extra_fields[KEY]=data.duplicate(true)
	# Validate before calling the normal owner. Atlas commits both files.
	if read(world) and (game.save_game() if game.causal.atlas else world.save_world()): return true
	if old==null: world.extra_fields.erase(KEY)
	else: world.extra_fields[KEY]=old
	return false
