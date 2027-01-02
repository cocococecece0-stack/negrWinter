extends RefCounted
## Slot routing only. Both payloads and checkpoint logic remain native.
const World=preload("../world_state.gd")
const Journey=preload("../core/save_v4/journey.gd")
const DiskProfile=preload("../release/profile.gd")
const INDEX="user://journeys.cfg"
const MAX_SLOTS=6
static var active:=0
static var arrival:=-1
static var returning:=false
static var fresh:=false
static var cache:={}
static var error:=""
static var started:=false
static var _handoff:WeakRef

static func slot(id:int) -> String: return "slot_%02d"%(id+1)
static func path(id:int) -> String: return "user://tide.cfg" if id==0 else "user://tide_%02d.cfg"%(id+1)

static func select(id:int) -> bool:
	if _handoff and _handoff.get_ref(): return false
	if id<0 or id>=MAX_SLOTS: return false
	var file:=ConfigFile.new()
	file.load(INDEX)
	file.set_value("world","slot",id)
	if World.Atomic.replace(INDEX,file.encode_to_text())!=OK: return false
	if active!=id:
		cache={}
		arrival=-1
		returning=false
		fresh=false
	active=id
	started=true
	return true

# Store a transport destination, never an unchecked player transform.
static func remember(scene,region:int):
	if region<0 or region>10 or scene.sandbox_run or scene.replay or not scene.mission.completed: return
	if scene.save_slot!=slot(active) or scene!=scene.get_tree().current_scene: return
	var file:=ConfigFile.new()
	file.load(INDEX)
	if file.get_value(slot(active),"region",-1)==region: return
	file.set_value(slot(active),"region",region)
	if World.Atomic.replace(INDEX,file.encode_to_text())!=OK: error="Ошибка записи"

static func valid(cfg:ConfigFile) -> bool:
	var stage=cfg.get_value("run","stage",0)
	if not stage is int or stage<0 or stage>7: return false
	if not cfg.get_value("run","seals",[]) is Array: return false
	for key in ["xp","best"]:
		if typeof(cfg.get_value("run",key,0)) not in [TYPE_FLOAT,TYPE_INT]: return false
	return cfg.get_value("graphics","quality",0) is int

static func inspect(id:int) -> Dictionary:
	var world:=World.new()
	world.save_slot=slot(id)
	var sector:=world._save_path()
	var file:=path(id)
	var record:={"id":id,"region":-1,"state":"empty","time":0,"world":false,"stage":0,"city":"Pacific","source":"","sector":"","play":false}
	if id<0 or id>=MAX_SLOTS:
		record.state="broken"
		world.free()
		return record
	var cfg:=ConfigFile.new()
	# A newer writer can be between two renames while the main profile is valid.
	for suffix in [".bak",".tmp",".original.tmp",".bak.tmp",Journey.STAGED,Journey.STAGED+".tmp"]:
		if FileAccess.file_exists(file+suffix) and DiskProfile._future(FileAccess.get_file_as_string(file+suffix)):
			record.state="incompatible"
			world.free()
			return record
	for p in [file,file+".bak",file+".tmp"]:
		if not FileAccess.file_exists(p): continue
		record.time=maxi(record.time,FileAccess.get_modified_time(p))
		var text:=FileAccess.get_file_as_string(p)
		if DiskProfile._future(text):
			record.state="incompatible"
			world.free()
			return record
		if DiskProfile._valid(text) and cfg.parse(text)==OK and valid(cfg):
			record.source=p
			record.stage=cfg.get_value("run","stage",0)
			record.play=cfg.has_section("run")
			record.state="backup" if p!=file else ("ok" if record.play else "empty")
			break
		record.state="broken"
	# Inspect every generation for future schemas. A staged first save
	# is recoverable, but must never make a slot appear empty.
	var siblings:={}
	for suffix in [".bak",".tmp",".bak.tmp",".original.tmp"]:
		if FileAccess.file_exists(sector+suffix):
			siblings[sector+suffix]=world._read_valid_save(sector+suffix)
	if world.incompatible_slot:
		record.state="incompatible"
		world.free()
		return record
	for p in [sector,sector+".bak",sector+".tmp"]:
		if not FileAccess.file_exists(p): continue
		var data:Dictionary=siblings[p] if p!=sector else world._read_valid_save(p)
		if data.is_empty():
			var reader:=JSON.new()
			var parsed=reader.data if reader.parse(FileAccess.get_file_as_string(p))==OK else null
			if world.incompatible_slot or (parsed is Dictionary and parsed.has("version") and parsed.version!=World.FORMAT_VERSION):
				record.state="incompatible"
				break
			if p==sector and FileAccess.file_exists(sector+".bak"): continue
			if p!=sector+".tmp" and FileAccess.file_exists(sector+".tmp"): continue
			record.state="broken"
			break
		if record.state!="broken":
			if p!=sector: record.state="backup"
			elif record.state=="empty": record.state="ok"
		record.sector=p
		# A killed process may have committed the sector but not yet its cfg.
		# Inspection stays read-only, explicit load finishes the publication.
		if Journey.requires_stage(file,data):
			if not Journey.pending(file,data):
				# Never mix a committed new world with the preceding profile.
				record.state="broken"
				break
			var staged:=file+Journey.STAGED
			cfg.clear()
			if cfg.load(staged)!=OK or not valid(cfg):
				record.state="broken"
				break
			record.source=staged
			record.play=cfg.has_section("run")
			record.stage=cfg.get_value("run","stage",0)
			if p==sector: record.state="ok"
		var stamp:=FileAccess.get_modified_time(p)
		if data.get("resume_scene_v5")=="FIELD" or stamp>=record.time or not record.play:
			record.world=true
			record.city="Морозов"
			var progress:Dictionary=data.get("progress",{})
			record.stage=int(progress.get("stage",0)) if typeof(progress.get("stage",0)) in [TYPE_INT,TYPE_FLOAT] else 0
			if progress.get("completed",false)==true:
				var meta:=ConfigFile.new()
				meta.load(INDEX)
				var region=meta.get_value(slot(id),"region",-1)
				var footing=data.get("footing_v7")
				if footing is Dictionary and World.CausalDisk.Ledger.integer(footing.get("region"),0,10):
					var hint:=int(footing.region)
					var resume=preload("../core/save_v4/footing.gd")
					if not resume.dedicated(progress) and resume.point(footing,resume.Geo.chart(hint)).is_finite(): region=hint
				var road=progress.get("open_road_v1")
				if road is Dictionary and road.get("version")==1 and typeof(road.get("frame")) in [TYPE_INT,TYPE_FLOAT]:
					if road.frame in [0.,1.,2.,3.]: region=int(road.frame)+7 if road.frame>0 else 0
				var ticket=progress.get("passenger_v4")
				if ticket is Dictionary and typeof(ticket.get("city")) in [TYPE_INT,TYPE_FLOAT]:
					region=int(ticket.city)
				if region is int and region>=0 and region<11:
					record.region=region
					record.city=["Морозов","Аурелия","Синьхай","Ноктис"][maxi(0,region-7)]
		# Two files may have the same second-resolution timestamp. A causal
		# autosave from the Atlas must not turn Continue into a trip to Morozov.
		if data.get("resume_scene_v5")=="ATLAS" and record.play:
			record.world=false
			record.city="Pacific"
			record.stage=cfg.get_value("run","stage",0)
		record.time=maxi(stamp,record.time)
		break
	# Nanosecond precision is not portable. Bind delayed actions to the actual
	# bytes, including a prepared first profile and any recovered siblings.
	record.revision=Journey.digest(record.source)+":"+Journey.digest(record.sector)
	world.free()
	return record

static func load_profile(cfg:ConfigFile) -> bool:
	if not started:
		var index:=ConfigFile.new()
		if index.load(INDEX)==OK:
			var id=index.get_value("world","slot",0)
			if id is int: active=clampi(id,0,MAX_SLOTS-1)
		started=true
	cache=inspect(active)
	if cache.state in ["broken","incompatible"] or cache.source=="": return false
	if cache.state=="backup" and cache.source==path(active)+Journey.STAGED: return false
	if cache.source==path(active)+Journey.STAGED:
		if Journey.finish(path(active),cfg)!=OK:
			cache.state="broken"
			return false
		cache=inspect(active)
		return true
	return DiskProfile.read(cfg,path(active))==OK

static func write(cfg:ConfigFile) -> bool:
	if cache.get("state","") in ["broken","backup","incompatible"]:
		error="Выберите свободный слот"
		return false
	var file:=path(active)
	var result:=DiskProfile.write(cfg,file)
	error="" if result==OK else error_string(result)
	return result==OK

static func vacant() -> int:
	for i in MAX_SLOTS:
		if inspect(i).state=="empty": return i
	return -1

static func recover(record:Dictionary) -> int:
	# Selection and confirmation can be several frames apart. Recompute paths
	# from the slot, and reject even a valid but different generation.
	var source=record.get("id")
	if not source is int or source<0 or source>=MAX_SLOTS: return -1
	var selected:=inspect(source)
	if selected.state!="backup" or selected!=record: return -1
	var id:=vacant()
	if id<0: return -1
	var target:=World.new()
	target.save_slot=slot(id)
	var sector:=target._save_path()
	target.free()
	var run:=path(id)
	if selected.sector!="":
		if DirAccess.make_dir_recursive_absolute(sector.get_base_dir())!=OK: return -1
		var text:=FileAccess.get_file_as_string(selected.sector)
		if selected.source!="":
			# Stage both copies first. A killed recovery can be finished through
			# the same receipt as a normal save, with the original left intact.
			var prepared:=FileAccess.get_file_as_string(selected.source)
			var data:Dictionary=JSON.parse_string(text)
			data[Journey.KEY]={"version":1,"from":Journey.digest(run),"to":prepared.sha256_text(),"run":run.get_file()}
			if data.get("save_version")==World.Sector.VERSION:
				data.erase("save_sha256")
				text=World.Sector.encode(data,int(data.save_generation))
			else: text=JSON.stringify(data)
			if World.Atomic.replace(run+Journey.STAGED,prepared)!=OK: return -1
		if World.Atomic.replace(sector,text)!=OK: return -1
		if selected.source!="" and Journey.finish(run,ConfigFile.new())!=OK: return -1
	elif selected.source!="":
		if DiskProfile.publish(FileAccess.get_file_as_string(selected.source),run)!=OK: return -1
	return id if inspect(id).state=="ok" else -1

static func expedition(tree:SceneTree) -> Error:
	# SceneTree temporarily clears current_scene between remove and attach.
	# A cold launch may also legitimately start without any current scene.
	if _handoff and _handoff.get_ref(): return ERR_BUSY
	var record:=inspect(active)
	if record.state in ["incompatible","broken","backup"]: return ERR_FILE_CORRUPT
	# Only Atlas instances owned by BootShell opt into a staged crossing.
	# Release the outgoing scene *before* loading the Field script graph.
	if tree.current_scene and tree.current_scene.has_meta("staged_departure"):
		var loader=load("res://native/core/boot/BootShell.tscn").instantiate()
		loader.departure=active
		var was_paused:=tree.paused
		tree.paused=false
		_handoff=weakref(loader)
		var error_code:=tree.change_scene_to_node(loader)
		if error_code!=OK:
			tree.paused=was_paused
			_handoff=null
			loader.free()
		return error_code
	var packed:=load("res://native/morozov_destructible_demo.tscn") as PackedScene
	if not packed or not packed.can_instantiate():return ERR_CANT_CREATE
	var scene=packed.instantiate()
	if not scene:return ERR_CANT_CREATE
	if tree.current_scene and tree.current_scene.scene_file_path=="res://native/core/boot/BootShell.tscn":
		scene.set_meta("stream_arrival",record.region)
	scene.save_slot=slot(active)
	scene.set_meta("explicit_journey_slot",true)
	arrival=record.region
	var prior:=tree.paused
	tree.paused=false
	_handoff=weakref(scene)
	var result:=tree.change_scene_to_node(scene)
	if result!=OK:
		tree.paused=prior
		arrival=-1
		_handoff=null
		scene.free()
	else:
		tree.scene_changed.connect(_landed,CONNECT_ONE_SHOT)
	return result

static func release_departure(owner:Node):
	if _handoff and _handoff.get_ref()==owner:_handoff=null

static func _landed():
	_handoff=null
