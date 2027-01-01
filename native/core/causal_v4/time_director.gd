extends RefCounted
## One per scene, owned by CausalWorld. Ledger.tick is the only persisted time.
## The render loop samples it, including frames with zero or several physics steps.
const Ledger=preload("ledger.gd")
var source:Ledger
var frame:=-1
var _rebind_serial:=0

func bind(db:Ledger):
	source=db
	frame=-1

func step(physics_frame:int,dt:float)->bool:
	if physics_frame<=frame or not source or source.busy or not is_finite(dt) or dt<=0.: return false
	frame=physics_frame
	source.advance(dt)
	return true

func seconds()->float:
	return float(source.tick)/Ledger.HZ

# Existing household, SMS and coastal cycle start at noon. Keep the same tick
# origin in every slot, including pre-calendar sectors. Hour is never saved.
const HOUR:=30*Ledger.HZ
const DAY:=24*HOUR
const FRONT:=8*HOUR
const CLOCK_KEY:="calendar_checkpoint_v6"
const SKY_KEY:="atlas_manual_v1"
const SYNOPTIC=preload("../../environment/synoptic.gd")
const SURFACE_KEYS:=[SKY_KEY,"climate_v2","living_time_v1","weather","aurelia_night","aurelia_day","aurelia_rain","front_seed"]

# Manual choices belong to the current synoptic window, not the longer
# regional pulse epoch. Only gameplay commands write this checkpoint field.
func select_atlas_sky(world,host):
	world.progress[SKY_KEY]={"tick":source.tick,"day":host.day,"weather":host.weather}
	bind_atlas_sky(world,host,host.get_node("RenderV4").light)

func bind_atlas_sky(world,host,light):
	var row=world.progress.get(SKY_KEY)
	if host.stage==7 or not row is Dictionary or not row.get("day") is bool: return
	var stamp=row.get("tick")
	var weather=row.get("weather")
	if typeof(stamp) not in [TYPE_INT,TYPE_FLOAT] or stamp<0 or stamp>source.tick or stamp!=floor(stamp): return
	if typeof(weather) not in [TYPE_INT,TYPE_FLOAT] or not (weather==0 or weather==1 or weather==2): return
	var window:=int(SYNOPTIC.WINDOW*Ledger.HZ)
	var serial:int=source.tick/window
	if int(stamp)/window!=serial: return
	light.atlas_override=serial
	light.atlas_command=int(weather)
	light.atlas_day=row.day
	if host.day!=row.day or host.weather!=int(weather):
		host.day=row.day
		host.weather=int(weather)
		host.atmosphere()

func hour()->float:
	return float(posmod(source.tick+12*HOUR,DAY))/HOUR

func until_morning()->float:
	var ticks:=posmod(19*HOUR-source.tick,DAY)
	return float(ticks if ticks else DAY)/Ledger.HZ

func sample(id:String,world)->Dictionary:
	if not source or not id in Ledger.C.Regions.IDS:return {}
	var seed_id=world.progress.get("front_seed")
	if typeof(seed_id) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(seed_id):
		seed_id=world.save_slot.hash() & 65535
	return {"tick":source.tick,"revision":source.generation,"region_id":id,
		"hour":hour(),"day":(source.tick+12*HOUR)/DAY,"front_epoch":source.tick/FRONT,
		"seed":clampi(int(seed_id),0,65535),"world_sec":source.tick/Ledger.HZ}

func mark_surface(world):
	var snapshot:={"version":1,"tick":source.tick,"fields":{}}
	for field in SURFACE_KEYS:
		if world.progress.has(field): snapshot.fields[field]=world.progress[field]
	world.extra_fields[CLOCK_KEY]=snapshot.duplicate(true)

# Keep environmental history owner-local. Only a *whole* checkpoint resets
# unloaded reservoirs. A targeted restore never applies this projection.
func rebind(world,climate,rewound:=false):
	_rebind_serial+=1
	var clock=climate.clock
	clock.rebind_draining=false
	var air=climate.state
	var snapshot=world.extra_fields.get(CLOCK_KEY)
	if rewound and snapshot is Dictionary and snapshot.get("version")==1 and snapshot.get("tick")==source.tick and snapshot.get("fields") is Dictionary:
		var restored:Dictionary=snapshot.fields.duplicate(true)
		for key in SURFACE_KEYS:
			if restored.has(key): world.progress[key]=restored[key]
			else: world.progress.erase(key)
	clock.timeline=source
	if not is_same(clock.data,world.progress.get(clock.KEY)) or rewound:
		air.region=-1
		air.records=[{},{},{},{}]
		air.bind(world.progress,world.save_slot)
		clock.bind(world.progress,air)
		# Existing setters can request saves. The caller owns this transaction.
		world.batch_depth+=1
		var city=climate.scene.districts
		# History listeners can record another action in this same physics tick.
		# Populate the active reservoir before a listener asks for its cursor.
		var zone:=3 if city.night_city else (2 if city.xinhai else (1 if city.aurelia else 0))
		air.evening=zone==1 and world.progress.get("aurelia_night")==true
		air.step(zone,air.preset_for(zone),0.)
		climate.noctis_mode=air.preset_for(3)
		if city.aurelia:
			city.chapter.daytime=world.progress.get("aurelia_day")==true
			city.chapter.lighting(world.progress.get("aurelia_night")==true,false)
			city.chapter.set_rain(air.preset_for(1)==1,false)
		elif city.xinhai: city.line.sky.select(air.preset_for(2))
		elif not city.night_city: climate.weather.set_weather(air.preset_for(0))
		world.batch_depth-=1
	# A returning Atlas player must receive the bounded catch-up before
	# Climate samples the old foreground weather. No intermediate save.
	if rewound or clock.seconds>seconds():
		clock.seconds=seconds()
		clock.data.seconds=clock.seconds
	elif seconds()-clock.seconds>.1:
		_rebind_gap(world,climate,0.)
		if not climate.scene.districts.active and seconds()-clock.seconds>.1:
			clock.rebind_draining=true
			_schedule_rebind(world,climate)

func _rebind_gap(world,climate,foreground:float):
	var city=climate.scene.districts
	var zone:=3 if city.night_city else (2 if city.xinhai else (1 if city.aurelia else 0))
	var clock=climate.clock
	var air=climate.state
	world.batch_depth+=1
	if clock.advance(air,zone,world.progress.get("aurelia_night")==true,foreground,true):
		clock.cycle_coast(climate.scene,zone)
		clock.cycle_fronts(climate,zone)
	air.evening=zone==1 and world.progress.get("aurelia_night")==true
	air.step(zone,air.preset_for(zone),0.)
	world.batch_depth-=1

# Clock can have more than one bounded slice of Atlas debt. On an inactive
# chart, Climate deliberately suppresses its normal automatic front switch.
# Publish exactly one debt slice before the next _process reads the mode.
# Weak refs and serial invalidate the callback on exit/reload/rewind.
func _schedule_rebind(world,climate):
	climate.get_tree().process_frame.connect(_continue_rebind.bind(weakref(world),weakref(climate),_rebind_serial),CONNECT_ONE_SHOT)

func _continue_rebind(world_ref:WeakRef,climate_ref:WeakRef,serial:int):
	if serial!=_rebind_serial or not source:return
	var world=world_ref.get_ref()
	var climate=climate_ref.get_ref()
	if not is_instance_valid(world) or not is_instance_valid(climate) or not climate.is_inside_tree():return
	var clock=climate.clock
	if climate.scene.districts.active or seconds()-clock.seconds<=.1:
		clock.rebind_draining=false
		return
	var foreground:=0. if climate.scene.transit.opened else clampf(climate.get_process_delta_time(),0.,.5)
	_rebind_gap(world,climate,foreground)
	if seconds()-clock.seconds>.1:
		_schedule_rebind(world,climate)
	else:
		clock.rebind_draining=false
