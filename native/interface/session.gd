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

static func slot(id:int) -> String: return "slot_%02d"%(id+1)
static func path(id:int) -> String: return "user://tide.cfg" if id==0 else "user://tide_%02d.cfg"%(id+1)

static func select(id:int) -> bool:
	if id<0 or id>=MAX_SLOTS: return false
	var file:=ConfigFile.new()
	file.load(INDEX)
	file.set_value("world","slot",id)
	if World.Atomic.replace(INDEX,file.encode_to_text())!=OK: return false
	active=id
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
	var cfg:=ConfigFile.new()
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
	for suffix in [".bak",".tmp"]:
		world._read_valid_save(sector+suffix)
	if world.incompatible_slot:
		record.state="incompatible"
		world.free()
		return record
	for p in [sector,sector+".bak",sector+".tmp"]:
		if not FileAccess.file_exists(p): continue
		var data:=world._read_valid_save(p)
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
		if p==sector and record.state=="ok" and Journey.pending(file,data):
			var staged:=file+Journey.STAGED
			cfg.clear()
			if cfg.load(staged)!=OK or not valid(cfg):
				record.state="broken"
				break
			record.source=staged
			record.play=cfg.has_section("run")
		var stamp:=FileAccess.get_modified_time(p)
		if stamp>=record.time or not record.play:
			record.world=true
			record.city="Морозов"
			var progress:Dictionary=data.get("progress",{})
			record.stage=int(progress.get("stage",0)) if typeof(progress.get("stage",0)) in [TYPE_INT,TYPE_FLOAT] else 0
			if progress.get("completed",false)==true:
				var meta:=ConfigFile.new()
				meta.load(INDEX)
				var region=meta.get_value(slot(id),"region",-1)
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
	# Copy verified backups to a free slot. Preserve every file in the source.
	var id:=vacant()
	if id<0: return -1
	if record.sector!="":
		var sector: String="user://worlds/"+slot(id)+"/"+record.sector.get_file().trim_suffix(".bak").trim_suffix(".tmp")
		if DirAccess.make_dir_recursive_absolute(sector.get_base_dir())!=OK: return -1
		if DirAccess.copy_absolute(record.sector,sector)!=OK: return -1
	if record.source!="" and DirAccess.copy_absolute(record.source,path(id))!=OK: return -1
	return id

static func expedition(tree:SceneTree) -> Error:
	var scene=load("res://native/morozov_destructible_demo.tscn").instantiate()
	scene.save_slot=slot(active)
	scene.set_meta("explicit_journey_slot",true)
	arrival=inspect(active).region
	var prior:=tree.paused
	tree.paused=false
	var result:=tree.change_scene_to_node(scene)
	if result!=OK:
		tree.paused=prior
		arrival=-1
		scene.free()
	return result
