extends Node
## Local constrained response to the player's 38 cm capsule. Sleeping items
## occupy only a spatial hash entry. The render transform is always derived
## from the authored bind pose, never read back from the GPU or saved to disk.
signal struck(kind: String, position: Vector3, energy: float)
const ToolBody = preload("res://native/environment/slider.gd")
const RIGID_LIMIT := 4 # subset of LIMIT
const LIMIT := 12
const CELL := 4.
const TAG := &"_prop_response"
const GROUP := &"_prop_batches"
# Effective mass (kg), horizontal travel (m), tip or swing (rad).
const SPECS := {
	"PR_Hammer": Vector3(.88,.061,0.), "PR_Plane": Vector3(2.28,.046,0.),
	"PR_Folio": Vector3(.51,.031,.024), "PR_Sack": Vector3(6.7,.07,.083),
	"PR_Cask": Vector3(16.2,.037,.042),
	"Pendant": Vector3(1.07,0.,.235),
	"metal_trash_can": Vector3(12.,.055,.13),
	"painted_wooden_bench": Vector3(43.,.016,.035),
	"Sack": Vector3(3.,.18,.16), "Mix": Vector3(25.,.023,.028),
	"Seat": Vector3(4.,.16,.145), "Tea": Vector3(1.3,.028,.035),
	"Case": Vector3(14.,.008,.009), "Spanner": Vector3(.75,.06,.018),
	"Mallet": Vector3(.91,.054,.02), "Tun": Vector3(22.,.04,.065),
	"Coffer": Vector3(8.,.076,.075), "PR_Coffer": Vector3(8.,.076,.075),
	"PR_Ewer": Vector3(1.4,.05,.12), "PR_Basin": Vector3(2.,.034,.054),
	"ServiceLeaf": Vector3(19.,0.,.26), "PR_Pannier": Vector3(3.1,.068,.071),
}

# A load uses one rigid transform relative to its carrier, never eight
# independent fruit bodies. The near and far buffers always agree.
class Load:
	var close: MultiMesh
	var far: MultiMesh
	var start: int
	var poses: Array

	func write(offset: Transform3D):
		for i in poses.size():
			var t: Transform3D = offset*poses[i]
			close.set_instance_transform(start+i,t)
			far.set_instance_transform(start+i,t)

class Item:
	var node: Node3D
	var near_batch: MultiMesh
	var far_batch: MultiMesh
	var slot: int
	var kind: String
	var rest: Transform3D
	var centre: Vector3
	var half: Vector3
	var pivot: Vector3
	var axes: Basis
	var box: AABB
	var last_pose: Transform3D
	var loads: Array[Load] = []

	func write(t: Transform3D):
		last_pose = t
		if near_batch:
			near_batch.set_instance_transform(slot,t)
			if far_batch: far_batch.set_instance_transform(slot,t)
			if not loads.is_empty():
				var offset := Transform3D.IDENTITY if t==rest else t*rest.affine_inverse()
				for load in loads: load.write(offset)
		else:
			node.transform = t

class Spring:
	var item: Item
	var travel := Vector3.ZERO
	var push_axis := Vector3.ZERO
	var room := Vector2.ONE
	var lateral_room := Vector2.ONE
	var tangent := Vector3.ZERO
	var damping := 1.

	var velocity := Vector3.ZERO
	var contact := false
	var slider: ToolBody
	var duration := 0.
	var sliding := false

	func guard():
		if room!=Vector2.ONE: _limit(push_axis,room)
		if lateral_room!=Vector2.ONE: _limit(tangent,lateral_room)

	func _limit(axis: Vector3, bounds: Vector2):
		var d := travel.dot(axis)
		var stop := clampf(d,-bounds.y,bounds.x)
		if d==stop: return
		travel += axis*(stop-d)
		if velocity.dot(axis)*d>0.:
			velocity -= 1.13*velocity.dot(axis)*axis

	func wake(target: Item, push: Vector3):
		item = target
		duration = 0.
		sliding = ToolBody.SURFACES.has(item.kind)
		travel = Vector3.ZERO
		velocity = push
		contact = true

	func advance(dt: float) -> bool:
		var spec: Vector3 = SPECS[item.kind]
		duration += dt
		if slider:
			# Once static friction has stopped the tool, pass the measured
			# displacement to the existing return spring. No save record.
			travel = item.axes*slider.offset/spec.y
			guard()
			item.write(item.rest.translated(travel*spec.y))
			if duration<.33 and (slider.ticks<3 or slider.linear_velocity.length_squared()>.0004):
				return false
			slider.release()
			slider = null
			velocity = Vector3.ZERO
		var hinge := item.kind=="ServiceLeaf"
		var suspended := item.kind=="Pendant"
		# Exact damped oscillator in normalised stroke units. A sleeping
		# body recovers to the identical local pose at any physics rate.
		var omega := 3.74 if suspended else (6.2 if hinge else 10.+2./sqrt(spec.x))
		var decay := (1.98 if suspended else (2.95 if hinge else 4.8))*damping
		var c := cos(omega*dt)
		var s := sin(omega*dt)
		var scale := exp(-decay*dt)
		var initial := travel
		travel = ((c+s*decay/omega)*initial+velocity*(s/omega))*scale
		velocity = ((c-s*decay/omega)*velocity-initial*s*(omega+decay*decay/omega))*scale
		if travel.length_squared()>1.:
			travel = travel.normalized()
			velocity = velocity.bounce(travel)*.18
		guard()
		if travel.length_squared()<.000004 and velocity.length_squared()<.0004:
			item.write(item.rest)
			return true
		var amount := travel.length()
		var rotation := Basis.IDENTITY
		if hinge:
			rotation = Basis(Vector3.UP,-maxf(0.,travel.z)*spec.z)
		elif amount>.00001 and not sliding:
			rotation = Basis(Vector3.UP.cross(travel).normalized(),spec.z*amount*(-1. if suspended else 1.))
		var pose := item.rest
		pose.basis = rotation*pose.basis
		pose.origin = item.pivot+rotation*(pose.origin-item.pivot)+travel*spec.y
		if not hinge and not suspended and not sliding:
			# Exact oriented-box support function, including oblique pushes,
			# asymmetric tools and non-uniform bind scales.
			pose.origin.y += item.pivot.y-(pose*item.box).position.y
		item.write(pose)
		return false

var tape := preload("res://native/life/motion.gd").new()
var host
var envelope := BoxShape3D.new()
var sweep := PhysicsShapeQueryParameters3D.new()
var sliders: Array[ToolBody] = []
var grid := {}
var batches := {}
var active: Array[Spring] = []
var spare: Array[Spring] = []
var previous := Vector3.INF
var resting: Array[Item] = []
var peak_active := 0
var checks := 0
var _registered := 0

func setup(scene):
	host = scene
	sweep.shape = envelope
	sweep.collision_mask = 1
	sweep.exclude = [host.player.get_rid()]
	host.set_meta(TAG,self)
	for i in LIMIT: spare.append(Spring.new())
	for i in RIGID_LIMIT:
		var proxy := ToolBody.new()
		sliders.append(proxy)
		add_child(proxy)
	for node in host.get_tree().get_nodes_in_group(GROUP):
		if host.is_ancestor_of(node): _register(node)
	# Event reversals and checkpoint restores reapply persistent state.
	# Cosmetic inertia must not add save writes or consume history slots.
	host.world.state_changed.connect(_state_changed)

func _exit_tree():
	reset()
	if is_instance_valid(host):
		if is_instance_valid(host.world) and host.world.state_changed.is_connected(_state_changed):
			host.world.state_changed.disconnect(_state_changed)
		if host.get_meta(TAG,null)==self: host.remove_meta(TAG)
	grid.clear()
	batches.clear()
	_registered = 0

func _state_changed(id: String, _state: Dictionary):
	if id.begins_with("interior_v1/") or id.begins_with("field_notes/"): return
	if not active.is_empty() or tape.playing: reset()

func registered_count() -> int:
	return _registered

func active_count() -> int:
	return active.size()

# Source batches can be assembled either before or after the scene controller.
# A moving camera in Aurelia rebuilds visible indices. Preserve bodies which
# still have the same tile-relative transform, even if the draw index changed.
static func bind(node: Node3D, kind: String, poses: Array, far_batch: MultiMesh = null):
	if not SPECS.has(kind): return
	if not node.is_in_group(GROUP):
		node.add_to_group(GROUP)
		node.tree_entered.connect(_admit.bind(node))
	node.set_meta(TAG,[kind,poses,far_batch])
	if node.is_inside_tree(): _admit(node)

static func carry(basket: MultiMeshInstance3D, cargo: MultiMeshInstance3D, poses: Array):
	var carrier := basket.get_node("Near")
	assert(poses.size()%basket.multimesh.instance_count==0)
	var data: Array = carrier.get_meta(TAG)
	data.append([cargo.get_node("Near").multimesh,cargo.multimesh,poses])
	if carrier.is_inside_tree(): _admit(carrier)

static func _admit(node: Node3D):
	var owner := node.get_parent()
	while owner:
		if owner.has_meta(TAG) and owner.get_meta(TAG) is Node:
			owner.get_meta(TAG)._register(node)
			return
		owner = owner.get_parent()

static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func _register(node: Node3D):
	var id := node.get_instance_id()
	var old: Dictionary = batches.get(id,{})
	var retained := {}
	var data: Array = node.get_meta(TAG)
	var list: Array = data[1]
	var mesh: Mesh
	var world: Transform3D
	if node is MultiMeshInstance3D:
		mesh = node.multimesh.mesh
		world = node.global_transform
	else:
		mesh = node.mesh
		world = node.get_parent().global_transform
	var box := mesh.get_aabb()
	for i in list.size():
		var pose: Transform3D = list[i]
		var body: Item = old.get(pose.origin)
		if body:
			old.erase(pose.origin)
		else:
			body = Item.new()
			body.kind = data[0]
			body.node = node
			body.rest = pose
			body.box = box
			body.last_pose = pose
			body.axes = world.basis.orthonormalized().inverse()
			var bounds := (world*pose)*box
			body.centre = bounds.get_center()
			body.half = bounds.size*.5
			var local := pose*box
			body.pivot = local.get_center()-Vector3.UP*local.size.y*.5
			if body.kind=="Pendant": body.pivot = pose.origin
			if body.kind=="ServiceLeaf":
				body.pivot = Vector3(local.position.x,local.position.y,local.end.z-.05)
			var cell := _cell(body.centre)
			if not grid.has(cell): grid[cell] = []
			grid[cell].append(body)
			_registered += 1
		body.slot = i
		if node is MultiMeshInstance3D:
			body.near_batch = node.multimesh
			body.far_batch = data[2]
			for j in range(3+body.loads.size(),data.size()):
				var load := Load.new()
				load.close = data[j][0]
				load.far = data[j][1]
				var source: Array = data[j][2]
				@warning_ignore("integer_division")
				var count := source.size()/list.size()
				load.start = i*count
				load.poses = source.slice(load.start,load.start+count)
				body.loads.append(load)
		retained[pose.origin] = body
	_remove(old)
	if not batches.has(id):
		node.tree_exiting.connect(_release.bind(id),CONNECT_ONE_SHOT)
	batches[id] = retained

func _release(id: int):
	if batches.has(id):
		_remove(batches[id])
		batches.erase(id)

func _remove(items: Dictionary):
	if items.is_empty(): return
	for body: Item in items.values():
		var cell := _cell(body.centre)
		tape.forget(body)
		resting.erase(body)
		grid[cell].erase(body)
		if grid[cell].is_empty(): grid.erase(cell)
		_registered -= 1
	for i in range(active.size()-1,-1,-1):
		var item := active[i].item
		if items.get(item.rest.origin)==item:
			if not item.near_batch: item.write(item.rest)
			_sleep(i)

func _sleep(index: int):
	var spring := active[index]
	if spring.slider:
		spring.slider.release()
		spring.slider = null
	spring.item = null
	active.remove_at(index)
	spare.append(spring)

func reset():
	tape.clear()
	resting.clear()
	previous = Vector3.INF
	while not active.is_empty():
		active.back().item.write(active.back().item.rest)
		_sleep(active.size()-1)

func impulse(point: Vector3, velocity: Vector3) -> int:
	var speed := Vector2(velocity.x,velocity.z).length()
	if speed<.2: return 0
	var cell := _cell(point)
	var count := 0
	for dx in [-1,0,1]:
		for dz in [-1,0,1]:
			var key := cell+Vector2i(dx,dz)
			if not grid.has(key): continue
			for item: Item in grid[key]:
				checks += 1
				var delta := item.centre-point
				if absf(delta.y)>item.half.y+.87: continue
				var closest := delta-delta.clamp(-item.half,item.half)
				closest.y = 0.
				# Hand reach over a stall edge is longer than a knee contact.
				var reach := .84 if item.kind in ["PR_Ewer","PR_Pannier","Mallet","Spanner","PR_Hammer","PR_Plane","PR_Folio"] else .53
				if closest.length_squared()>reach*reach or not item.node.is_visible_in_tree(): continue
				var direction := closest.normalized() if closest.length_squared()>.000001 else Vector3(velocity.x,0,velocity.z).normalized()
				var approach := direction.dot(velocity)
				if approach<.16: continue
				var axis := item.axes*direction
				if item.kind=="ServiceLeaf":
					if axis.z>-.4: continue
					axis = Vector3.BACK
				var mass: float = SPECS[item.kind].x
				var kick := axis*clampf(approach*6.7/(1.+.061*mass),.15,24.)
				if _strike(item,kick):
					count += 1
					struck.emit(item.kind,item.centre,clampf(approach*.18,.07,1.))
	return count

# Always constrain forward stroke and rebound. A glancing second kick
# changes the frame of reference, but cannot erase the original momentum.
# Also check the tangent in that case and for bouncing loose tools.
func _clearance(spring: Spring, kick: Vector3, redirect := false):
	var item := spring.item
	var spec: Vector3 = SPECS[item.kind]
	spring.push_axis = kick.normalized()
	spring.room = Vector2.ONE
	spring.lateral_room = Vector2.ONE
	spring.damping = 1.
	if not host: return
	var climate = get_parent()
	if climate and climate.get("canopy") and not climate.indoors and not climate.canopy.dry(item.centre):
		# Water loads porous sacks. Fresh powder resists a sliding base,
		# while a glaze reduces energy loss. Sample only at the impulse.
		var absorbent := item.kind in ["Sack","PR_Sack","PR_Pannier","PR_Folio"]
		var grip: float = climate.snow_cover*.18-climate.state.ice*.23 if item.centre.y<.67 else 0.
		spring.damping = 1.+grip+(.21*climate.wetness if absorbent else 0.)
	var distance := spec.y if spring.sliding else spec.y+2.*item.half.length()*spec.z
	if distance<=0.: return
	envelope.size = (item.half*2.-Vector3(.002,.024,.002)).max(Vector3.ONE*.005)
	sweep.transform = Transform3D(Basis.IDENTITY,item.centre)
	var world: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
	spring.room = _room(world,item.axes.inverse()*spring.push_axis,distance)
	if redirect or spring.sliding:
		spring.tangent = Vector3.UP.cross(spring.push_axis)
		spring.lateral_room = _room(world,item.axes.inverse()*spring.tangent,distance)

func _room(world: PhysicsDirectSpaceState3D, axis: Vector3, distance: float) -> Vector2:
	var limits := Vector2.ONE
	sweep.motion = axis*(distance+.004)
	for i in 2:
		var hit := world.cast_motion(sweep)
		if hit.size()==2 and hit[0]<1.:
			limits[i] = clampf((hit[0]*(distance+.004)-.003)/distance,0.,1.)
		sweep.motion = -sweep.motion
	return limits

func _strike(item: Item, kick: Vector3) -> bool:
	if resting.has(item) or item==tape.playing: return false
	for spring in active:
		if spring.item!=item: continue
		if spring.contact: return false
		_clearance(spring,kick,true)
		if spring.slider:
			spring.slider.apply_central_impulse(item.axes.inverse()*kick*.042)
		else: spring.velocity += kick
		spring.contact = true
		return true
	if spare.is_empty(): return false
	var response: Spring = spare.pop_back()
	tape.begin(item)
	response.wake(item,kick)
	_clearance(response,kick)
	if response.sliding and host and host.is_inside_tree():
		for proxy in sliders:
			if not proxy.freeze: continue
			response.slider = proxy
			proxy.start_slide(item,SPECS[item.kind],item.axes.inverse()*kick*.042)
			proxy.stroke *= response.room.x
			break
	active.append(response)
	peak_active = maxi(peak_active,active.size())
	return true

func _physics_process(dt: float):
	if not host: return
	checks = 0
	var point: Vector3 = host.player.global_position
	if previous.is_finite():
		var step := point-previous
		if step.length_squared()>4.: reset()
		elif step.length_squared()>.000001:
			impulse(point,step/maxf(dt,.0001))
	previous = point
	simulate(dt,point)

func _separated(point: Vector3, body: Item) -> bool:
	var gap := (point-body.centre).abs()-body.half
	return maxf(gap.x,gap.z)>.94 or gap.y>1.

func simulate(dt: float, point: Vector3):
	if not tape.tracks.is_empty(): tape.advance(dt)
	for i in range(resting.size()-1,-1,-1):
		if _separated(point,resting[i]): resting.remove_at(i)
	for i in range(active.size()-1,-1,-1):
		var spring := active[i]
		var body := spring.item
		if _separated(point,body):
			spring.contact = false
		var done := spring.advance(dt)
		tape.sample(body,dt,done)
		if done:
			if spring.contact: resting.append(body)
			_sleep(i)

# Use the camera's unobstructed segment and the existing spatial hash. No
# selection Area3D per prop. Containers take their attached cargo with them.
func focus(ray: RayCast3D) -> Item:
	var origin := ray.global_position
	var direction := -ray.global_basis.z.normalized()
	var reach := 2.15
	ray.force_raycast_update()
	if ray.is_colliding(): reach = minf(reach,origin.distance_to(ray.get_collision_point())+.012)
	var cell := _cell(origin)
	var selected: Item
	for dx in range(-1,2):
		for dz in range(-1,2):
			var items = grid.get(cell+Vector2i(dx,dz))
			if not items: continue
			for item: Item in items:
				if not item.node.is_visible_in_tree(): continue
				var box := AABB(item.centre-item.half,2.*item.half).grow(.033)
				var hit = box.intersects_segment(origin,origin+direction*reach)
				if hit==null: continue
				if item.kind=="ServiceLeaf" and (item.axes*direction).z>-.25: continue
				reach = origin.distance_to(hit)
				selected = item
	return selected

func use(item: Item, direction: Vector3, rewind: bool) -> bool:
	if rewind: return tape.start(self,item)
	var push := Vector3(direction.x,0.,direction.z).normalized()
	if push==Vector3.ZERO: return false
	var axis := Vector3.BACK if item.kind=="ServiceLeaf" else item.axes*push
	var mass: float = SPECS[item.kind].x
	if not _strike(item,axis*minf(13.,14./(1.+.061*mass))): return false
	struck.emit(item.kind,item.centre,.48)
	return true
