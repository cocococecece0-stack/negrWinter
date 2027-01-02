extends RefCounted
## Main-thread preparation of ONE adjacent row in the two dense cities.
## Keeps the live 5x5, station bindings and horizon authoritative until stream().
const LEAD:=16.
const MAX_AGE:=1800
# Only the five industrial plates needed in the approaching terminal.
# Same weak material cache and district pack lookup as its scene owner.
const Surface=preload("res://native/morozov_surface_detail.gd")
const YARD:=Vector2i(120,3)
const PLATES:=[
	["res://assets/two_city_v5/deck.png",false],
	["res://assets/two_city_v5/deck_n.jpg",true],
	["res://assets/shipyard/metal_plate_02_diff_1k.jpg",false],
	["res://assets/shipyard/metal_plate_02_nor_gl_1k.jpg",true],
	["res://assets/shipyard/metal_plate_02_arm_1k.jpg",false]
]
var pins:Array[Texture2D]=[]
var ready:={}
var direction:=Vector2i.ZERO
var next_tick:=0
var last_motion:=0
var built:=0
var used:=0
var discarded:=0
var slowest_us:=0

func clear(city):
	for body in ready.values():
		city.remove_child(body)
		body.queue_free()
		discarded+=1
	ready.clear()
	pins.clear()
	direction=Vector2i.ZERO

func take(key:Vector2i)->StaticBody3D:
	var body:StaticBody3D=ready.get(key)
	if body:
		ready.erase(key)
		used+=1
	return body

func advance(city):
	var p=city.scene.player
	var tick:=Engine.get_physics_frames()
	if tick<next_tick:return
	var spacing:=maxi(2,ceili(Engine.physics_ticks_per_second*.065))
	next_tick=tick+spacing
	var guard=city.scene.get_node_or_null("MediaBudget")
	if (guard and guard.pressure>0) or city.country.outside or city.country.crossing or p.passenger:
		if not ready.is_empty():clear(city)
		return
	var delta:Vector2=Vector2(p.position.x,p.position.z)-Vector2(city.center)*city.STEP
	var velocity:=Vector2(p.velocity.x,p.velocity.z)
	var axis:int=delta.abs().max_axis_index()
	var target:=Vector2i.ZERO
	var radius:float=city.STEP*.5+city.SEAM_MARGIN
	if absf(delta[axis])>=radius-LEAD and absf(delta[axis])<radius:
		target[axis]=signi(roundi(delta[axis]))
	var now:=Time.get_ticks_msec()
	if target!=direction and not ready.is_empty():clear(city)
	if target==Vector2i.ZERO:return
	var speed:=velocity.dot(Vector2(target))
	if speed<.5:
		if not ready.is_empty() and (speed<-.5 or now-last_motion>MAX_AGE):clear(city)
		return
	last_motion=now
	if ready.has(YARD) and pins.size()<PLATES.size():
		var plate:Array=PLATES[pins.size()]
		pins.append(Surface.vram_plate(plate[0],plate[1]))
		return
	if ready.size()>=5:return
	direction=target
	var along:=Vector2i(target.y,target.x)
	for offset in [0,-1,1,-2,2]:
		var key:Vector2i=city.center+target*3+along*offset
		if ready.has(key) or city.tiles.has(key):continue
		if not city.horizon.residents.has(key):continue
		# Ports, gate mechanisms and playable venues must be bound at handoff.
		if city.xinhai and key.y==0:continue
		var sector=city.horizon.residents[key]
		if sector.area!=city.district:continue
		if city.aurelia and sector.lots.any(func(lot):return lot.kind==city.Plan.Use.VENUE):continue
		var started:=Time.get_ticks_usec()
		var body:=StaticBody3D.new()
		body.hide()
		body.disable_mode=CollisionObject3D.DISABLE_MODE_REMOVE
		body.process_mode=Node.PROCESS_MODE_DISABLED
		city.add_child(body)
		city._populate(key,body)
		ready[key]=body
		built+=1
		slowest_us=maxi(slowest_us,Time.get_ticks_usec()-started)
		# Skip another slice after an expensive cell. No running catch-up loop.
		if Time.get_ticks_usec()-started>8000:next_tick+=spacing
		return
