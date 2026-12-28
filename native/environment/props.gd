extends Node
## Local constrained response to the player's 38 cm capsule. Sleeping items
## occupy only a spatial hash entry. The render transform is always derived
## from the authored bind pose, never read back from the GPU or saved to disk.
const LIMIT := 12
const CELL := 4.
const TAG := &"_prop_response"
const GROUP := &"_prop_batches"
# Effective mass (kg), horizontal travel (m), tip or swing (rad).
const SPECS := {
	"metal_trash_can": Vector3(12.,.055,.13),
	"painted_wooden_bench": Vector3(43.,.016,.035),
	"Sack": Vector3(3.,.18,.16), "Mix": Vector3(25.,.023,.028),
	"Seat": Vector3(4.,.16,.145), "Tea": Vector3(1.3,.028,.035),
	"Case": Vector3(14.,.065,.06), "Spanner": Vector3(.75,.06,.018),
	"Mallet": Vector3(.91,.054,.02), "Tun": Vector3(22.,.04,.065),
	"Coffer": Vector3(8.,.076,.075), "PR_Coffer": Vector3(8.,.076,.075),
	"PR_Ewer": Vector3(1.4,.05,.12), "PR_Basin": Vector3(2.,.034,.054),
	"ServiceLeaf": Vector3(19.,0.,.34),
}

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

	func write(t: Transform3D):
		if near_batch:
			near_batch.set_instance_transform(slot,t)
			if far_batch: far_batch.set_instance_transform(slot,t)
		else:
			node.transform = t

class Spring:
	var item: Item
	var travel := Vector3.ZERO
	var velocity := Vector3.ZERO
	var contact := false
	var clear_time := 0.

	func wake(target: Item, push: Vector3):
		item = target
		travel = Vector3.ZERO
		velocity = push
		contact = true
		clear_time = 0.

	func advance(dt: float) -> bool:
		var spec: Vector3 = SPECS[item.kind]
		var hinge := item.kind=="ServiceLeaf"
		# Exact damped oscillator in normalised stroke units. A sleeping
		# body recovers to the identical local pose at any physics rate.
		var omega := 6.2 if hinge else 10.+2./sqrt(spec.x)
		var decay := 2.95 if hinge else 4.8
		var c := cos(omega*dt)
		var s := sin(omega*dt)
		var scale := exp(-decay*dt)
		var initial := travel
		travel = ((c+s*decay/omega)*initial+velocity*(s/omega))*scale
		velocity = ((c-s*decay/omega)*velocity-initial*s*(omega+decay*decay/omega))*scale
		if travel.length_squared()>1.:
			travel = travel.normalized()
			velocity = velocity.bounce(travel)*.18
		if travel.length_squared()<.000004 and velocity.length_squared()<.0004:
			item.write(item.rest)
			return not contact
		var amount := travel.length()
		var rotation := Basis.IDENTITY
		if hinge:
			rotation = Basis(Vector3.UP,-maxf(0.,travel.z)*spec.z)
		elif amount>.00001:
			rotation = Basis(Vector3.UP.cross(travel).normalized(),spec.z*amount)
		var pose := item.rest
		pose.basis = rotation*pose.basis
		pose.origin = item.pivot+rotation*(pose.origin-item.pivot)+travel*spec.y
		item.write(pose)
		return false

var host
var grid := {}
var batches := {}
var active: Array[Spring] = []
var spare: Array[Spring] = []
var previous := Vector3.INF
var peak_active := 0
var checks := 0
var _registered := 0

func setup(scene):
	host = scene
	host.set_meta(TAG,self)
	for i in LIMIT: spare.append(Spring.new())
	for node in host.get_tree().get_nodes_in_group(GROUP):
		if host.is_ancestor_of(node): _register(node)
	# Event reversals and checkpoint restores reapply persistent state.
	# Cosmetic inertia must not add save writes or consume history slots.
	host.world.state_changed.connect(_state_changed)

func _exit_tree():
	reset()
	if is_instance_valid(host) and host.get_meta(TAG,null)==self: host.remove_meta(TAG)
	grid.clear()
	batches.clear()
	_registered = 0

func _state_changed(_id: String, _state: Dictionary):
	if not active.is_empty(): reset()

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
			body.axes = world.basis.orthonormalized().inverse()
			var bounds := (world*pose)*box
			body.centre = bounds.get_center()
			body.half = bounds.size*.5
			var local := pose*box
			body.pivot = local.get_center()-Vector3.UP*local.size.y*.5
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
		grid[cell].erase(body)
		if grid[cell].is_empty(): grid.erase(cell)
		_registered -= 1
	for i in range(active.size()-1,-1,-1):
		var item := active[i].item
		if items.get(item.rest.origin)==item: _sleep(i)

func _sleep(index: int):
	var spring := active[index]
	spring.item = null
	active.remove_at(index)
	spare.append(spring)

func reset():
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
				if closest.length_squared()>.53*.53 or not item.node.is_visible_in_tree(): continue
				var direction := closest.normalized() if closest.length_squared()>.000001 else Vector3(velocity.x,0,velocity.z).normalized()
				var approach := direction.dot(velocity)
				if approach<.16: continue
				var axis := item.axes*direction
				if item.kind=="ServiceLeaf":
					if axis.z>-.4: continue
					axis = Vector3.BACK
				var mass: float = SPECS[item.kind].x
				var kick := axis*clampf(approach*6.7/(1.+.061*mass),.15,24.)
				if _strike(item,kick): count += 1
	return count

func _strike(item: Item, kick: Vector3) -> bool:
	for spring in active:
		if spring.item!=item: continue
		if spring.contact: return false
		spring.velocity += kick
		spring.contact = true
		return true
	if spare.is_empty(): return false
	var response: Spring = spare.pop_back()
	response.wake(item,kick)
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

func simulate(dt: float, point: Vector3):
	for i in range(active.size()-1,-1,-1):
		var spring := active[i]
		var body := spring.item
		var gap := (point-body.centre).abs()-body.half
		if maxf(gap.x,gap.z)>.64 or gap.y>1.:
			spring.contact = false
		if spring.advance(dt): _sleep(i)
