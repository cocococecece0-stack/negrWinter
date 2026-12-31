extends Node3D
## Lifetime follows the game, not the viewport. Stream in canonical country
## coordinates and place local city assemblies only in their own chart.
const Sites = preload("sites.gd")
signal site_entered(id: String, sector: Node3D)
signal site_left(id: String)
signal climate_changed(wet: bool, dark: bool)
var loaded := {}
var elapsed := 0.
var countdown := 0.
var last_district := -1
var tick_us := 0
var lid_fitted:=false
var wet := false
var dark := false
var fronts:=preload("res://native/world/wave4/frontages.gd").new()
var facings:=preload("res://native/world/wave4/layer.gd").new()

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	facings.name="WorldFacings"
	add_child(facings)
	get_parent().ready.connect(_attach,CONNECT_ONE_SHOT)

func _attach():
	var game=get_parent()
	var prints:=preload("contact.gd").new()
	prints.player=game.player
	game.get_node("Climate").contact.prints=prints

func _process(dt: float):
	var game = get_parent()
	var city = game.districts
	if not city or not game.player: return
	elapsed += dt
	countdown -= dt
	if countdown>0. and last_district==city.district: return
	var t := Time.get_ticks_usec()
	last_district = city.district
	countdown = .16
	var eye: Vector3 = game.player.global_position
	fronts.sync(get_tree())
	facings.sync(city,eye)
	for r in Sites.ROWS:
		var id: String = r[0]
		var here := Sites.active(r,city,eye,306. if loaded.has(id) else 272.)
		if not here:
			if loaded.has(id):
				site_left.emit(id)
				loaded[id].free()
				loaded.erase(id)
			continue
		var offset := Sites.shift(r,city)
		if not loaded.has(id):
			var sector := preload("kit.gd").new()
			sector.name = id
			add_child(sector)
			loaded[id] = sector
			sector.position = offset
			if id in ["north","mill"]: preload("winter.gd").dress(sector,id,city)
			if id in ["pier","cafe"]: preload("exchange.gd").dress(sector,id)
			if id in ["canal","stalls"]: preload("lock.gd").dress(sector,id)
			if id in ["market","archive"]: preload("tower.gd").dress(sector,id)
			if r.size()>4: preload("wayside.gd").dress(sector,r)
			site_entered.emit(id,sector)
		loaded[id].position = offset
	preload("edges.gd").fit(game.player.interior_world)
	lid_fitted=loaded.has("north") and preload("edges.gd").lid(city)
	var sky: int = game.get_node("Weather").mode
	var next_wet: bool = sky==2
	var next_dark: bool = sky==1
	if city.aurelia:
		next_wet = city.chapter.raining
		next_dark = city.chapter.night
	elif city.xinhai:
		next_wet = city.line.sky.mode==3
		next_dark = city.line.sky.mode==1
	if wet!=next_wet or dark!=next_dark:
		wet = next_wet
		dark = next_dark
		climate_changed.emit(wet,dark)
	tick_us = Time.get_ticks_usec()-t

func metrics() -> Dictionary:
	return {"cells":loaded.keys(),"lid":lid_fitted,"detail_us":tick_us,"orders_installed":fronts.installed,"zones":facings.zones.size()}
