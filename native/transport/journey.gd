extends Node
## Owned by Districts. The sector writer serializes only numbers and the
## route name, never a Node or Transform. No disk traffic while riding.
const KEY := "passenger_v4"
var subject: Node
var ticket := {}
var reverse_time:=0.

const Fittings = preload("garage/coach.gd")
const CABINS := {
	"exchange":["Exchange","47706b","ffe7bc"],
	"express":["Express","8d4040","ffe3b1"],
	"ferry":["Ferry","377466","ffcb8b"],
	"relay_bus":["Relay","495e75","e2ecff"],
	"tower":["Belfry","693a2b","ffad58"]
}
const Onboard = preload("onboard.gd")
var repeater: Onboard
var cabin: MeshInstance3D
var restore_shoulder := false
var restore_hands := false

func _release_cabin():
	if repeater: repeater.release()
	repeater = null
	landing_test = null
	exit_blocked = false
	landing_timer = 0.
	if is_instance_valid(cabin):
		cabin.queue_free()
	cabin = null
	var player = get_parent().scene.player
	if restore_hands: player.viewmodel.visible = true
	if restore_shoulder and player.shoulder and not player.shoulder.enabled:
		player.shoulder.toggle()
	restore_hands = false
	restore_shoulder = false

func _board(route: String):
	if not CABINS.has(route): return
	var target: Node3D
	match route:
		"exchange": target = subject.get("exchange").interior.get_parent()
		"express": target = subject.get("car")
		"ferry": target = subject.get("boat")
		"relay_bus": target = subject.get("fleet").coach
		"tower": target = subject.get("lift")
	var player = get_parent().scene.player
	# The bus already manages its hands and external camera across transfer.
	if route!="relay_bus":
		restore_shoulder = player.shoulder!=null and player.shoulder.enabled
		if restore_shoulder: player.shoulder.toggle()
		restore_hands = player.viewmodel.visible
		player.viewmodel.visible = false
	var spec: Array = CABINS[route]
	cabin = MeshInstance3D.new()
	cabin.name = "Passenger"+str(spec[0])
	cabin.mesh = Fittings.fittings("mobile" if Fittings.Visual.mobile() else "pc")[spec[0]]
	cabin.material_override = Fittings.finish(Color(spec[1]),Color(spec[2]))
	cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.add_child(cabin)
	# One short, shadowless pool follows the passenger compartment. No
	# environment or exposure changes on the platform or the next sector.
	var pool := OmniLight3D.new()
	pool.omni_range = 3.12
	pool.light_color = Color(spec[2])
	pool.light_energy = .26 if route=="tower" else .38
	pool.position.y = {"exchange":1.12,"express":2.48,"ferry":2.25,"tower":2.66,"relay_bus":2.36}[route]
	pool.shadow_enabled = false
	cabin.add_child(pool)
	if route=="ferry":
		# The second crossing starts facing the other pier. A saved view
		# overrides this boarding orientation in resume().
		player.rotation.y = 0. if ticket.b>0 else PI
		player.camera.rotation.x = -.054
	repeater = Onboard.new()
	repeater.mount(cabin,Fittings.Visual.mobile(),ticket,subject,get_parent())

func departures() -> Array[Dictionary]:
	return preload("departures.gd").read(get_parent())

func controls_time() -> bool:
	return not ticket.is_empty() and ticket.route in ["express","ferry","tower","relay_bus"] and is_instance_valid(subject)

func machine():
	var city=get_parent()
	if not city.xinhai or not city.line or city.canal.riding: return null
	var yard=city.line._site(city.scene.player)
	return yard if yard and yard.running else null

func rewind() -> bool:
	if controls_time():
		var now: float=subject.get("elapsed")
		if ticket.route=="relay_bus" and now>=subject.HALF:
			# A local rollback never reopens the previous streamed district.
			now-=subject.HALF
		reverse_time=minf(1.5,now)
		return true
	var works=machine()
	if not works: return false
	works.reverse_time=1.5
	return true

# Test the passenger capsule on the real landing at docking time. Stop at
# the end of vehicle motion, before the door, ramp or cage starts unloading.
# The hold is derived again on load, never written as a second ticket.
var exit_blocked := false
var landing_timer := 0.
var landing_test: PhysicsShapeQueryParameters3D

func landing() -> Vector3:
	match ticket.route:
		"express": return subject.to_global(Vector3(4.6,.92,subject.STOPS[ticket.b]))
		"ferry": return subject.to_global(Vector3(0.,.9,-12.*ticket.b))
		"tower": return subject.to_global(Vector3(-4.,.804+subject.UP*(1-ticket.a),0.))
		"relay_bus": return subject.curb(ticket.b)
	return Vector3.INF

func _docking() -> float:
	match ticket.route:
		"express": return subject.TIME-subject.Passage.LOCK
		"ferry": return subject.DURATION-subject.Passage.CAST_OFF
		"tower": return subject.TRIP-subject.gates.HOLD
		"relay_bus": return subject.TOTAL-subject.LOCK
	return INF

func _obstructed() -> bool:
	var player: CharacterBody3D = get_parent().scene.player
	if not landing_test:
		landing_test = PhysicsShapeQueryParameters3D.new()
		landing_test.exclude = [player.get_rid()]
		landing_test.collision_mask = player.collision_mask
		for node in player.get_children():
			if node is CollisionShape3D and node.shape is CapsuleShape3D:
				landing_test.shape = node.shape
				break
	if not landing_test.shape: return false
	landing_test.transform = Transform3D(Basis.IDENTITY,landing()+Vector3.UP*.067)
	return not player.get_world_3d().direct_space_state.intersect_shape(landing_test,1).is_empty()

func delta_for(vehicle: Node,dt: float) -> float:
	if vehicle!=subject or dt<=0. or ticket.is_empty(): return dt
	if reverse_time>0.:
		exit_blocked = false
		landing_timer = 0.
		var portion := minf(reverse_time,dt)
		reverse_time -= portion
		return dt-2.*portion
	var until := _docking()-float(vehicle.get("elapsed"))
	if until>dt or until<-.0001: return dt
	landing_timer -= dt
	if landing_timer<=0.:
		exit_blocked = _obstructed()
		landing_timer = .12 if exit_blocked else 0.
	if exit_blocked: return maxf(0.,until)
	return dt


func _ready():
	process_physics_priority = 50
	set_physics_process(false)

func start(vehicle: Node, route: String, entry: Vector3, a := 0, b := 0):
	reverse_time=0.
	if cabin: _release_cabin()
	subject = vehicle
	ticket = {"route":route,"city":get_parent().district,"x":entry.x,"y":entry.y,
		"z":entry.z,"a":a,"b":b,"t":0.,"yaw":0.,"pitch":0.}
	_board(route)
	get_parent().scene.world.progress[KEY] = ticket
	set_physics_process(true)
	_physics_process(0.)

func _physics_process(_dt: float):
	var city = get_parent()
	var active := is_instance_valid(subject) and subject.is_inside_tree()
	if active:
		match ticket.route:
			"relay_bus":
				active=subject.get("riding")
				ticket.t=subject.get("elapsed")
			"exchange":
				var line = subject.get("exchange")
				active = subject.get("direction")==line.RIDING
				ticket.t = subject.get("clock")
				ticket.began = line.began
				ticket.arrival = line.arrival
				ticket.release = line.release
			"express","ferry":
				active = subject.get("aboard")
				ticket.t = subject.get("elapsed")
			"tower":
				active = subject.get("riding")
				ticket.t = subject.get("elapsed")
	if active:
		if repeater: repeater.update(ticket,subject,exit_blocked)
		ticket.yaw = city.scene.player.rotation.y
		ticket.pitch = city.scene.player.camera.rotation.x
		return
	reverse_time=0.
	_release_cabin()
	subject = null
	set_physics_process(false)
	ticket = {}
	var world = city.scene.world
	if world.progress.erase(KEY) and not world.save_world():
		push_warning("Passenger arrival was not saved")

static func numbers(data: Dictionary, keys: Array) -> bool:
	for key in keys:
		var value = data.get(key)
		if not (value is int or value is float) or not is_finite(value): return false
	return true

# Called after Atlas.toggle has returned walking control. Ignore stale or
# malformed saves, and never use an arbitrary world-space spawn coordinate.
func resume(zone: int):
	var city = get_parent()
	if zone!=city.district or is_physics_processing() or city.scene.transit.opened: return
	var world = city.scene.world
	var data = world.progress.get(KEY)
	if not data is Dictionary or data.get("city")!=zone: return
	world.progress.erase(KEY)
	if not numbers(data,["x","y","z","a","b","t","yaw","pitch"]): return
	var player = city.scene.player
	var entry := Vector3(data.x,data.y,data.z)
	var a := int(data.a)
	var b := int(data.b)
	var t := float(data.t)
	match data.get("route"):
		"relay_bus":
			var bus=city.bus
			if a<0 or a>=8 or b<0 or b>=8 or a==b or t<0. or t>=bus.TOTAL: return
			if zone!=(a if t<bus.HALF else b) or entry.distance_to(bus.curb(a))>3.6: return
			bus.launch(a,b,entry,t)
		"exchange":
			if zone!=8 or not numbers(data,["began","arrival","release"]): return
			var chapter = city.chapter
			var line = chapter.exchange
			if entry.distance_to(line.ENTRY)>2.1 or t<data.began or t-data.began>67.: return
			if data.arrival-data.began<-.86 or data.arrival-data.began>30.01: return
			if absf(data.arrival-snappedf(data.arrival,30.))>.001 or t-data.arrival>=35.65: return
			if data.release>=0. and (data.release>t or t-data.release>=1.52): return
			chapter.clock = t
			line.origin = entry
			line.began = data.began
			line.arrival = data.arrival
			line.release = data.release
			chapter.direction = line.RIDING
			line.update(chapter,0.)
			start(chapter,"exchange",entry)
		"express":
			if zone!=9 or a<0 or a>2 or b<0 or b>2 or a==b: return
			var line = city.line
			if t<0. or t>=line.TIME or line._near(entry)!=a: return
			if b!=line.departure(a,entry.x): return
			line.station = a
			line.destination = b
			line.entry = entry
			line.display.text = line.TITLES[b]
			line.aboard = true
			city.canal.riding = true
			line.elapsed = t
			line._move_car(0.)
			start(line,"express",entry,a,b)
		"ferry":
			if zone!=9 or a<0 or a>3 or absi(b)!=1 or t<0. or t>=4.8: return
			if absf(entry.x)>2. or absf(entry.z-12.*b)>1.81 or entry.y<0. or entry.y>2.5: return
			city.canal.visit(city,a)
			var port = city.canal.port(city)
			if not port or port.index!=a: return
			port.entry = entry
			port.from_side = b
			port.elapsed = t
			port.moving = true
			port.aboard = true
			city.canal.riding = true
			port._cross(0.)
			start(port,"ferry",entry,a,b)
		"tower":
			if zone!=10 or city.night_city.progress<1 or t<0. or t>=6. or a not in [0,1]: return
			if Vector2(entry.x+4.,entry.z).length()>2.01 or entry.y<0. or entry.y>2.7: return
			city.night_city.visit(1)
			var tower = city.night_city.tower
			tower.high = a==1
			tower.boarding_offset = entry
			tower.riding = true
			tower.elapsed = t
			tower.gates.advance(tower,player,0.)
			start(tower,"tower",entry,a)
		_: return
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.rotation.y = wrapf(data.yaw,-PI,PI)
	player.camera.rotation.x = clampf(data.pitch,-1.42,1.42)
	city.stream(player.position)
