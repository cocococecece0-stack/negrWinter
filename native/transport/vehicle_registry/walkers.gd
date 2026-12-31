extends RefCounted
## Residents are animated Node3Ds, not collision bodies. motion_close is relative
## to the CAMERA, which can be behind the boot. Track the live resident roots
## instead. No rig, mesh or per-resident PhysicsServer object is created here.
const SCRIPT:="res://native/aurelia_walker.gd"
const CLEARANCE:=.30
var residents:Array[Node3D]=[]
var nearby:Array[Node3D]=[]
var centre:=Vector3.INF
var refresh:=0.

func watch(tree:SceneTree):
	tree.node_added.connect(_on_add)
	tree.node_removed.connect(_on_remove)
	# Actors which entered before the resident vehicle.
	for group in [&"walking_resident",&"motion_close"]:
		for actor in tree.get_nodes_in_group(group): _on_add(actor)

func detach(tree:SceneTree):
	if tree.node_added.is_connected(_on_add):
		tree.node_added.disconnect(_on_add)
		tree.node_removed.disconnect(_on_remove)
	residents.clear()
	nearby.clear()

func _on_add(node:Node):
	if node is Node3D and node.get_script() and node.get_script().resource_path==SCRIPT and not residents.has(node):
		residents.append(node)
		refresh=0.

func _on_remove(node:Node):
	if node is Node3D and node.get_script() and residents.has(node):
		residents.erase(node)
		nearby.erase(node)

func scan(pos:Vector3,dt:float):
	refresh-=dt
	if refresh>0. and centre.distance_squared_to(pos)<6.25:return
	centre=pos
	refresh=.12
	nearby.clear()
	for actor in residents:
		if is_instance_valid(actor) and not actor.is_player and actor.global_position.distance_squared_to(pos)<100.:
			nearby.append(actor)

func blocks(at:Vector3,radius:float)->bool:
	for actor in nearby:
		if not actor.is_visible_in_tree():continue
		var delta:=at-actor.global_position
		if delta.y>1.91 or delta.y< -1.3: continue
		if Vector2(delta.x,delta.z).length_squared()<pow(radius+CLEARANCE,2):return true
	return false

func passage(at:Vector3,move:Vector3,yaw:float,turn:float,size:Vector3)->float:
	var limit:=1.
	for actor in nearby:
		if not actor.is_visible_in_tree():continue
		var d:=at-actor.global_position
		if d.y>1.76 or d.y< -size.y or d.length_squared()>36.: continue
		# Let a stopped driver back away if a walker stepped into the margin.
		var axes:=Basis(Vector3.UP,yaw)
		var local:=axes.transposed()*d
		var normal:=Vector3(local.x-clampf(local.x,-size.x,size.x),0.,local.z-clampf(local.z,-size.z,size.z))
		if normal.length_squared()<.16 and normal.dot(axes.transposed()*move)>absf(turn)*size.z*normal.length():continue
		var hit:=preload("../handling.gd")._hit(d,move,yaw,turn,size,Basis.IDENTITY,CLEARANCE,CLEARANCE)
		if hit<limit:limit=maxf(0.,hit-.003/maxf(.001,move.length()))
	return limit
