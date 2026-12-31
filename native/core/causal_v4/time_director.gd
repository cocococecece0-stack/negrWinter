extends RefCounted
## One per scene, owned by CausalWorld. Ledger.tick is the only persisted time.
## The render loop samples it, including frames with zero or several physics steps.
const Ledger=preload("ledger.gd")
var source:Ledger
var frame:=-1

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
const SURFACE_KEYS:=["climate_v2","living_time_v1","weather","aurelia_night","aurelia_day","aurelia_rain","front_seed"]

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
	var clock=climate.clock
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
	# Atlas time belongs to the same timeline. Let Clock project a positive
	# gap once on the next field update, including any intervening fronts.
	if rewound or clock.seconds>seconds():
		clock.seconds=seconds()
		clock.data.seconds=clock.seconds
