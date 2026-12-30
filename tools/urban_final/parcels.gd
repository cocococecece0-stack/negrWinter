extends SceneTree
## Enumerate the live 5x5 windows at a stride of four. Never count the
## theoretical recipe if its tile wasn't built or no fitting was attached.
const Geo = preload("res://native/country/geo.gd")
const P = preload("res://native/horizon/parcel.gd")
const Bund = preload("res://native/urban_art/bund.gd")
const Kit = preload("res://native/urban_art/streetworks.gd")
var lots := {}
var seen := {}
var counts := {}
var fitted := {}
var forms := {}
var cells := {}
var galleries := 0
var berths := 0
var skipped := 0
var stage
var city

func _initialize():
	call_deferred("_run")

func _inspect(key: Vector2i, body: Node3D, batch):
	if seen.has(key): return
	seen[key] = true
	var grouped := {}
	var address: Vector3 = body.position
	var code := Kit.PREFIX[batch.library] as String
	var records: Array = batch.owners[body.get_instance_id()]
	for rec in records:
		if not rec[0].begins_with(code): continue
		var q: Vector3 = rec[1].origin-address
		var corner := Vector2i(int(q.x>0),int(q.z>0))
		grouped[corner] = rec[0]
	var plan: Array = body.get_meta("parcels")
	assert(plan.size()==4)
	for lot: P.Lot in plan:
		if not lot.built():
			skipped += 1
			continue
		var zone := lot.district
		if zone==8: zone = 8+P.zone(key)
		elif zone==9: zone = 12+Bund.zone(key.y)
		assert(not lots.has(lot.id))
		lots[lot.id] = true
		var corner := Vector2i(int(lot.base.x>0),int(lot.base.z>0))
		if not forms.has(zone):
			forms[zone] = {}
			cells[zone] = {}
			fitted[zone] = 0
			counts[zone] = 0
		cells[zone][key] = true
		counts[zone] += 1
		if grouped.has(corner):
			fitted[zone] += 1
			forms[zone][Vector3i(lot.style,lot.frontage,lot.floors)] = true
		if lot.kind==P.Use.GALLERY: galleries += 1
		if lot.kind==P.Use.FERRY: berths += 1

func _run():
	root.disable_3d = true
	stage = load("res://native/morozov_destructible_demo.tscn").instantiate()
	stage.sandbox_run = true
	root.add_child(stage)
	stage.world.transient = true
	stage.mission._set_stage(3)
	stage.mission._process(.016)
	stage.player.set_physics_process(false)
	city = stage.districts
	city.signals = 255
	stage.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
			"noctis_seals":4,"noctis_streets":7,"noctis_belfry":7},true)
	for region: int in [0,8,9]:
		assert(city.travel(region))
		var chart := Geo.chart(region)
		var rect: Rect2 = Geo.CITY[chart]
		var origin := (rect.position-Geo.xz(Geo.SHIFT[chart])+Vector2.ONE*50.)*.01
		var grid := Vector2i(rect.size*.01)
		var previous := seen.size()
		for x in range(2,grid.x,4):
			for z in range(2,grid.y,4):
				var at := origin+Vector2(x,z)
				var q := Vector3(at.x*100.,1.,at.y*100.)
				stage.player.position = q
				city.stream(q)
				assert(city.tiles.size()==25)
				var batch = city.get_node("Orders_"+["morozov","aurelia","xinhai"][chart])
				for key in city.tiles:
					var body: Node3D = city.tiles[key]
					if Geo.inside(Geo.xz(Geo.address(body.position,region)))==chart:
						_inspect(key,body,batch)
				await process_frame
			print("SWEEP ",region," ",x," cells=",seen.size())
		assert(seen.size()-previous==grid.x*grid.y,str(grid,seen.size()-previous))
	assert(city.travel(10))
	var night = city.night_city.get_node("Orders_noctis")
	for id in night.owners:
		var court := roundi(instance_from_id(id).position.x*.01)
		var piers := {}
		var guild := 0
		for rec in night.owners[id]:
			if rec[0]=="Splay": piers[rec[1].origin] = true
			if rec[0]=="NoCusp": guild += 1
		assert(piers.size()==8 and guild>0)
		print("NAVE ",court," piers=",piers.size()," workshop=",guild)
	assert(night.owners.size()==3)
	for zone in 15:
		print("BUILT ",zone," cells=",cells[zone].size()," lots=",counts[zone]," fitted=",fitted[zone]," combinations=",forms[zone].size())
		assert(fitted[zone]>0)
	print("SURVEY_PASS cells=",seen.size()," lots=",lots.size()," galleries=",galleries," ferries=",berths," reserved=",skipped)
	stage.free()
	for i in 3: await process_frame
	quit()
