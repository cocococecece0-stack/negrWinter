extends RefCounted
## Visual dispatch uses the existing licensed service vehicle. The logical
## order and its age are never stored on a vehicle or tied to visibility.
const K=preload("../../architecture_mesh.gd")
const PAINT={"rescue":"a74730","patrol":"3f5667","repair":"b76a30","medical":"b5b4a9"}
var van:Mesh
var materials:={}
var trolley:Mesh

func create(row:Dictionary,team:String)->MeshInstance3D:
	var mesh:=Unit.new()
	mesh.route=row
	mesh.team=team
	mesh.name="Service"
	if row.vehicle and PAINT.has(team):
		if not van:van=preload("res://native/core/packs/district.gd").van()
		if not van:
			var source=load("res://assets/transport/service_mobile.glb").instantiate()
			var shell:=source as MeshInstance3D
			if not shell: shell=source.find_children("*","MeshInstance3D",true,false)[0]
			van=shell.mesh
			source.free()
		mesh.mesh=van
		if not materials.has(team):
			var mat:=ShaderMaterial.new()
			mat.shader=preload("../../transport/service.gdshader")
			mat.set_shader_parameter("panel",preload("res://assets/transport/service.png"))
			mat.set_shader_parameter("grain",preload("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
			mat.set_shader_parameter("orm",preload("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
			mat.set_shader_parameter("paint",Color(PAINT[team]))
			materials[team]=mat
		mesh.material_override=materials[team]
		var contact:=PlaneMesh.new()
		contact.size=Vector2(2.83,5.48)
		var shade:=ShaderMaterial.new()
		shade.shader=preload("../../aurelia_art/contact.gdshader")
		contact.material=shade
		var under:=K.place(mesh,contact,"Contact",32.)
		under.position.y=.033
	else:
		# Handcart of the masons / dockworkers. No modern vehicle in Noctis.
		if not trolley:
			var k:=K.new()
			for x in [-.36,.36]:
				k.box(Vector3(x,.53,0),Vector3(.064,.41,1.2),Color("77563e"),K.ASH)
				k.beam(Vector3(x,.25,.53),Vector3(x,.83,1.32),.055,.05,Color("453829"))
				for z in [-.43,.43]:
					k.pose=Transform3D(Basis(Vector3.BACK,PI/2),Vector3(x,.2,z))
					k.taper(Vector3(0,-.04,0),.08,.19,.19,Color("302d28"),K.METAL)
					k.taper(Vector3(0,-.045,0),.09,.138,.138,Color("795c45"),K.ASH)
					k.pose=Transform3D.IDENTITY
			for i in 5:
				k.box(Vector3(0,.37+i*.098,-.11),Vector3(.62,.09,.9),Color("95856d"),K.ASH)
			trolley=k.bake()
		mesh.mesh=trolley
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

# Lives under the scene's bounded responder dictionary. Read actual order
# age and route, including a reloaded or extended order. No auxiliary timers.
class Unit extends MeshInstance3D:
	const Walker=preload("../../aurelia_walker.gd")
	var route:Dictionary
	var team:=""
	var order_id:=""
	var phase:=""
	var workers:Array[Walker]=[]
	var points:Array[PackedVector3Array]=[]
	var opened:=false
	var depart:=false
	var ground:=PhysicsRayQueryParameters3D.new()
	var last_origin:=Vector3.INF
	var last_stamp:=-1
	var role:=""
	var metres:=[0.,0.]
	var locals:=[Vector3.INF,Vector3.INF]

	func _ready():
		process_physics_priority=2
		ground.collision_mask=1
		role={"MOROZOV":"Winter","AURELIA":"Office","XINHAI":"Dock",
			"NOCTIS":"Guild","CORRIDORS":"Winter","ATLAS":"Guild"}.get(route.region,"Winter")

	func _trace(a:Vector3,b:Vector3)->Dictionary:
		ground.from=a
		ground.to=b
		return get_world_3d().direct_space_state.intersect_ray(ground)

	func _walkway(core,from:Vector3,to:Vector3)->PackedVector3Array:
		var path:=PackedVector3Array()
		var steps:=maxi(1,ceili(from.distance_to(to)/.38))
		for i in steps+1:
			var pos:=from.lerp(to,float(i)/steps)
			if core.atlas:
				for entry in core.host.city.solids:
					if entry[1].visible and entry[0].grow(.27).has_point(pos+Vector3.UP*.75): return path
			else:
				var hit:=_trace(pos+Vector3.UP*.65,pos-Vector3.UP*1.13)
				if not hit or hit.normal.y<.76: break
				pos.y=hit.position.y
				if not path.is_empty():
					if absf(path[-1].y-pos.y)>.25: break
					if _trace(path[-1]+Vector3.UP*.9,pos+Vector3.UP*.9): break
			path.append(pos)
		return path

	func _crew(core,destination:Vector3):
		# Leave at the kerb on the incident side, never at the player's back.
		var axis:=destination-global_position
		axis.y=0.
		if axis.length()<.5: return
		axis=axis.normalized()
		var tangent:=axis.cross(Vector3.UP)
		for i in 2:
			var side:=1. if i else -1.
			var lead:=axis*(1.57 if route.vehicle else .83)
			# Short handcart routes can end between the observer and the
			# fitting. Try the rear of the cart before giving up this place.
			var path:=PackedVector3Array()
			var stop:=destination-axis*1.08+tangent*(.71*side)
			for candidate in [lead+tangent*(.69*side),-axis*.62+tangent*(1.26*side),
					tangent*(side*1.86),-axis*1.15+tangent*(1.69*side)]:
				var start:Vector3=global_position+candidate
				if start.distance_to(core.to_global(core.eye()))<1.55: continue
				if route.vehicle and candidate.dot(axis)<1.31: continue
				path=_walkway(core,start,stop)
				if path.size()>=2: break
			if path.size()<2: continue
			var worker:=Walker.new()
			worker.name="Attendant%d"%i
			add_child(worker)
			worker.global_position=path[0]
			worker.setup(Color(PAINT.get(team,"90704d")),posmod(route.id.hash()+i,12),role)
			worker.acting.activity.context=&"signal"
			worker.set_meta("order_id",order_id)
			workers.append(worker)
			points.append(path)

	func _release():
		for worker in workers: worker.free()
		workers.clear()
		points.clear()
		for i in 2:
			locals[i]=Vector3.INF
			metres[i]=0.
		opened=false

	func _pose(core,age:float,remaining:float):
		for i in workers.size():
			var worker:=workers[i]
			var path:=points[i]
			var stride:=minf(age-.38*i,remaining-7.-.27*i)
			var distance:=clampf(stride*1.32/.38,0.,path.size()-1.)
			var step:=mini(path.size()-2,floori(distance))
			var pos:=path[step].lerp(path[step+1],distance-step)
			var stopped:=distance>=path.size()-1.
			var home:=remaining<13. and remaining-7.<age
			var direction:=path[step+1]-path[step]
			if home and not stopped: direction=-direction
			var dt:=clampf(float(core.db.tick-last_stamp)/60.,1./120.,.1)
			var increment:float=0. if not locals[i].is_finite() else locals[i].distance_to(pos)
			# Wait instead of walking through a stationary player.
			if pos.distance_to(core.to_global(core.eye())-Vector3.UP*.92)<.69:
				worker.pose(metres[i],0.)
				continue
			if increment>.2:
				pos=locals[i].move_toward(pos,dt*1.5)
				increment=locals[i].distance_to(pos)
			metres[i]+=increment
			locals[i]=pos
			worker.global_position=pos
			worker.global_rotation=Vector3(0,atan2(-direction.x,-direction.z),0)
			worker.visible=stride>0.
			worker.busy=stopped
			worker.speaking=stopped and phase=="response" and i==0
			worker.life_action=(&"survey" if i==0 else &"adjust") if stopped and phase=="repair" else &""
			worker.pose(metres[i],increment/dt)

	func _physics_process(_dt:float):
		var core=get_parent()
		if not core.live.has(route.id) or not core.db or is_queued_for_deletion(): return
		var node=core.live[route.id]
		var state:Dictionary=core.pulse.status(core.db,route.id)
		if state.is_empty(): return
		if core.db.tick<last_stamp or last_origin!=node.global_position:
			_release()
			last_origin=node.global_position
		if not order_id.is_empty() and order_id!=state.event_id:
			for worker in workers: worker.set_meta("order_id",state.event_id)
		order_id=state.event_id
		phase=state.phase
		var event:Dictionary=core.db.by_id[order_id]
		var remaining:=float(event.tick+event.duration-core.db.tick)/60.
		depart=remaining<=7. and phase=="repair"
		if depart:
			if opened: _release()
			# Follow the same polyline in reverse, including the bend on
			# the quay. Long trips leave the local simulation at the deadline.
			var d:=maxf(0.,float(route.length)-(7.-remaining)*(9. if route.vehicle else 1.9))
			var pos:Vector3=core.network.at(route,d)
			var along:Vector3=core.network.at(route,d-.3)-core.network.at(route,d+.3)
			position=pos+node.position-route.point
			if along.length_squared()>.0001: rotation.y=atan2(-along.x,-along.z)
		elif phase in ["response","repair"] and node.position.distance_squared_to(core.eye())<44.*44.:
			if not opened:
				opened=true
				_crew(core,node.global_position)
			_pose(core,26.-remaining,remaining)
		elif opened: _release()
		last_stamp=core.db.tick
