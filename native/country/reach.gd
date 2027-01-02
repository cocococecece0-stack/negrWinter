extends Node3D
## Only one interactive chart owns the actors. Canonical terrain and its
## bodies translate together on a chart change before the next physics step.
const G=preload("geo.gd")
const SECTION_PATH:="res://native/country/section.gd"
var section_source:Script
const Session=preload("res://native/interface/session.gd")
const SLOT="open_road_v1"
var city
var frame:=0
var outside:=false
var crossing:=false
var center:=Vector2i(-999,-999)
var cells:={}
var desired:={}
var queue:Array[Vector2i]=[]
var jobs:={}
var flora
var ridges:=preload("hinterland.gd").new()
var rail:=preload("service.gd").new()
var sites:=preload("places.gd").new()
var formation:ShaderMaterial
var land:ShaderMaterial
var wakes:MultiMeshInstance3D
var water:MeshInstance3D
var uploads:=0
var peak:=0
var pc:=false
var last_ground:=Vector3.INF
var blocked:=""
var save_clock:=0.
var wet:=-1.

func setup(districts):
	city=districts
	name="Watershed"
	city.add_child(self)
	add_child(sites)
	add_child(rail)
	add_child(ridges)
	pc=city.horizon.pc

# No formation or vegetation script in the cold Field preload closure.
# Streaming moves into this band before country L0 is required. A resume
# directly on a bridge must still have its deck in the same physics step.
func _builders():
	if section_source: return
	# Loading GDScript dependencies with load_threaded_request left
	# zero-ref objects at shutdown on 4.7.2. Only section data runs in workers.
	section_source=load(SECTION_PATH)
	flora=load("res://native/country/woodland.gd").new()
	add_child(flora)

func _exit_tree():
	for job in jobs.values(): WorkerThreadPool.wait_for_task_completion(job.task)
	jobs.clear()

func _scan(mat:ShaderMaterial,slot:String,id:String):
	var suffixes:={"":"Diffuse","_n":"nor_gl","_arm":"arm"}
	for ext in suffixes:
		var source:String="res://assets/country/biomes/"+id+"_"+suffixes[ext]+".jpg"
		mat.set_shader_parameter(slot+ext,preload("res://native/core/packs/district.gd").texture(source))

func _materials():
	land=ShaderMaterial.new()
	land.shader=load("res://native/country/land.gdshader")
	_scan(land,"heath","aerial_grass_rock")
	_scan(land,"talus","aerial_rocks_02")
	_scan(land,"basalt","dark_rock_02")
	_scan(land,"marsh","brown_mud_rocks_01")
	_scan(land,"powder","snow_field_aerial")
	land.set_shader_parameter("grain_n",load("res://assets/north/snow_02_nor_gl.jpg"))
	formation=ShaderMaterial.new()
	formation.shader=load("res://native/country/formation.gdshader")
	_scan(formation,"gravel","gravel_ground_01")
	_scan(formation,"mud","brown_mud_rocks_01")
	formation.set_shader_parameter("drift",land.get_shader_parameter("powder"))
	city.Scan.bind(formation,"pier","concrete_slab_wall_02")
	for plate in ["","_n","_arm"]:
		formation.set_shader_parameter("steel"+plate,city.basic.get_shader_parameter("metal"+plate))
		formation.set_shader_parameter("street"+plate,city.basic.get_shader_parameter("asphalt"+plate) if plate!="_arm" else load("res://assets/pbr_library/asphalt_02_arm_1k.jpg"))
	for mat in [land,formation]: mat.set_shader_parameter("shift",G.SHIFT[frame])
	water=MeshInstance3D.new()
	water.mesh=G.data.get_meta("water")
	var sea:=ShaderMaterial.new()
	sea.shader=load("res://native/country/sea.gdshader")
	sea.set_shader_parameter("origin",G.WORLD.get_center())
	sea.set_shader_parameter("relief",land.get_shader_parameter("basalt_n"))
	var depths:=Image.create_from_data(2401,2401,false,Image.FORMAT_R8,G.data.get_meta("depth"))
	sea.set_shader_parameter("bed",ImageTexture.create_from_image(depths))
	water.material_override=sea
	water.position=Vector3(G.WORLD.get_center().x,G.SEA,G.WORLD.get_center().y)
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var wake:=ShaderMaterial.new()
	wake.shader=preload("wake.gdshader")
	wake.set_shader_parameter("detail",land.get_shader_parameter("basalt_n"))
	var decal:=PlaneMesh.new()
	decal.size=Vector2.ONE*11.5
	decal.material=wake
	var poses:=[]
	for id in G.tracks.size():
		var line:=G.tracks[id]
		for j in range(0,line.size()-1,7):
			if not G.bridges[id][j] or line[j].y<G.SEA+3.: continue
			if G.height(G.xz(line[j]))-2.>=G.SEA: continue
			var right:=(line[j+1]-line[maxi(0,j-1)]).cross(Vector3.UP).normalized()
			for side:float in [-.27,.27]:
				var at:Vector3=line[j]+right*side*G.widths[id]
				at.y=G.SEA+.034
				poses.append(Transform3D(Basis(Vector3.UP,atan2(-right.z,right.x)),at))
	wakes=flora.group(decal,poses,0.)
	add_child(wakes)

func _put(k:Vector2i,s):
	var start:=Time.get_ticks_usec()
	if cells.has(k): _drop(k)
	flora.plant(k,s)
	var root:Node3D=s.create(land,formation)
	add_child(root)
	cells[k]={"node":root,"step":s.step}
	uploads+=1
	peak=maxi(peak,Time.get_ticks_usec()-start)

func _drop(k:Vector2i):
	var node:Node3D=cells[k].node
	remove_child(node)
	node.queue_free()
	cells.erase(k)
	if flora.plots.erase(k): flora.change=true
	if flora.floor_cover.bank.erase(k): flora.change=true

func _recenter(k:Vector2i,heading:Vector2):
	center=k
	desired.clear()
	queue.clear()
	var reach:=8 if pc else 6
	for z in range(-reach,reach+1):
		for x in range(-reach,reach+1):
			var at:=k+Vector2i(x,z)
			var box:=Rect2(G.origin(at),Vector2.ONE*G.SIZE)
			if not box.intersects(G.WORLD): continue
			var dist:=Vector2(x,z).length()
			if dist>reach+.6: continue
			var skip:=false
			for bounds:Rect2 in G.CITY:
				if bounds.encloses(box) and not G.bins.has(at): skip=true
			if skip: continue
			var lod:=5 if dist<1.6 else (10 if dist<3.4 else 25)
			if cells.has(at) and cells[at].step==5 and dist<2.4: lod=5
			desired[at]=lod
			if not cells.has(at) or cells[at].step!=lod: queue.append(at)
	for old:Vector2i in cells.keys():
		if not desired.has(old): _drop(old)
	var focus:=Vector2(k)+heading.limit_length(.85)
	queue.sort_custom(func(a,b): return Vector2(a).distance_squared_to(focus)>Vector2(b).distance_squared_to(focus))
	if not land and not desired.is_empty():
		_builders()
		_materials()
	if water:
		water.visible=not desired.is_empty()
		wakes.visible=water.visible

func _drain():
	# Bound promotion bursts; the immediate wheel/foot set below bypasses
	# the budget. Stale tasks can be retired without touching the SceneTree.
	var start:=Time.get_ticks_usec()
	for k:Vector2i in jobs.keys():
		var job=jobs[k]
		if not WorkerThreadPool.is_task_completed(job.task): continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		jobs.erase(k)
		if desired.get(k)==job.data.step and (not cells.has(k) or cells[k].step!=job.data.step):
			_put(k,job.data)
			if Time.get_ticks_usec()-start>=1450: break

func _pump():
	while jobs.size()<3 and not queue.is_empty():
		var k:Vector2i=queue.pop_back()
		if cells.has(k) and cells[k].step==desired[k]: continue
		if jobs.has(k):
			queue.push_front(k)
			break
		var job=section_source.new()
		jobs[k]={"task":WorkerThreadPool.add_task(job.build.bind(k,desired[k])),"data":job,"lod":desired[k]}

func load_around(p:Vector3,velocity:Vector3):
	var q:=G.xz(p)
	var k:=G.key(q)
	if k!=center and not Rect2(G.origin(center),Vector2.ONE*G.SIZE).grow(6.).has_point(q):
		G.prepare()
		_recenter(k,G.xz(velocity)*.04)
	_drain()
	if not land: return
	# A resumed slot or a fast jump cannot fall through a pending collider.
	for x in [-60.,60.]:
		for z in [-60.,60.]:
			var n:=G.key(q+Vector2(x,z))
			if desired.get(n)!=5 or (cells.has(n) and cells[n].step==5): continue
			# Reuse an in-flight L0 job rather than duplicating a full cell
			# on the physics thread during an accelerated approach.
			if jobs.has(n) and jobs[n].lod==5:
				var ready=jobs[n]
				WorkerThreadPool.wait_for_task_completion(ready.task)
				jobs.erase(n)
				_put(n,ready.data)
				continue
			var s=section_source.new()
			s.build(n,5)
			_put(n,s)
	# Only dispatch the outer queue after settling the four wheel/foot
	# candidates. Otherwise three cold workers rebuild the same collider.
	_pump()
	flora.update_visible(q,.91 if city.scene.get_node("Weather").mode==2 else .41)
	var w:=float(city.basic.get_shader_parameter("rain_wetness"))
	if city.scene.get_node("Weather").mode==2: w=maxf(w,.58)
	if absf(w-wet)>.01:
		wet=w
		land.set_shader_parameter("wetness",wet)
		formation.set_shader_parameter("wetness",wet)
		water.material_override.set_shader_parameter("rain",wet)

func chart(index:int):
	frame=G.chart(index)
	position=-G.SHIFT[frame]
	if land:
		for mat in [land,formation]: mat.set_shader_parameter("shift",G.SHIFT[frame])
	outside=false
	last_ground=Vector3.INF

func allowed(i:int) -> bool:
	return [true,city.signals==255,city.canal_open(),city.noctis_open()][i]

func current() -> Vector3:
	return city.scene.player.position+G.SHIFT[frame]

func _transfer(target:int,p:Vector3) -> bool:
	var actor=city.scene.player
	var index:int=target+7 if target else city.region(Vector3(minf(5000,p.x),0,p.z))
	crossing=true
	var success:bool=city.travel(index,p-G.SHIFT[target])
	crossing=false
	if success:
		Session.remember(city.scene,index)
		save_clock=0.
	return success

func tick(dt:float) -> bool:
	var player=city.scene.player
	if driving(): tour.drive(dt)
	rail.update(self,current(),dt)
	# Same parent and chart transform as the parked or occupied GT.
	if preload("coast_traffic.gd").NEAR.has_point(G.xz(current())):
		if not coast_traffic:
			coast_traffic=preload("coast_traffic.gd").new()
			add_child(coast_traffic)
		coast_traffic.advance(dt,current(),tour,wet>.15)
	elif coast_traffic:
		coast_traffic.retire()
		coast_traffic=null
	var p:=current()
	var q:=G.xz(p)
	blocked=""
	if frame==0:
		for i in range(1,4):
			var dist:=G.margin(q,i)
			if dist>215.: continue
			if allowed(i):
				if _transfer(i,p): break
			elif dist<36.:
				blocked=["","Соберите записи восьми районов","Завершите дело Архива","Восстановите сеть канала"][i]
				if dist<6.:
					var diff:Vector2=q-G.CITY[i].get_center()
					var extent:Vector2=G.CITY[i].size*.5
					if absf(diff.x)-extent.x>absf(diff.y)-extent.y: p.x=G.CITY[i].get_center().x+signf(diff.x)*(extent.x+6.)
					else: p.z=G.CITY[i].get_center().y+signf(diff.y)*(extent.y+6.)
					player.position=p
					player.velocity=Vector3.ZERO
	elif G.margin(q,frame)>355.:
		_transfer(0,p)
	var depth:=G.margin(q,frame)
	outside=depth>0.
	var b:=G.WORLD.grow(-10.)
	var edge:=q.clamp(b.position,Vector2(minf(6890,b.end.x),b.end.y))
	if edge!=q:
		player.position+=Vector3(edge.x-q.x,0,edge.y-q.y)
	if depth>-1940. and not section_source: _builders()
	if not sites.scene and depth>-1670.: sites.setup(city)
	sites.update(p,dt,wet)
	if depth>-1670. or not cells.is_empty() or not jobs.is_empty():
		load_around(p,-player.basis.z*tour.car.velocity if driving() else player.velocity)
	if outside:
		city.pin.visible=false
		if frame!=3:
			var bounds:Rect2=G.CITY[frame].grow(302.)
			var capped:=q.clamp(bounds.position,bounds.end)
			city.stream(Vector3(capped.x,0,capped.y)-G.SHIFT[frame])
		player.camera.far=(1460. if pc else 1080.)*float(preload("res://native/interface/options.gd").values.range)*.01
		# Compare canonical metres with the L0 ground triangles. The water
		# plane alone can be tens of metres below the surrounding hillside.
		# A road deck is not ground for a walker underneath a bridge.
		if not rail.riding and not driving() and not player.passenger:
			var ground:=G.floor_at(q)
			if p.y<maxf(G.SEA-.45,ground-5.):
				var safe:=last_ground
				if not safe.is_finite() or not G.WORLD.has_point(G.xz(safe)):
					var y:=G.surface(q)
					if y<G.SEA+.05:
						city.travel(city.district)
						return true
					safe=Vector3(q.x,y+1.08,q.y)
				load_around(safe,Vector3.ZERO)
				player.position=safe-G.SHIFT[frame]+Vector3.UP*.14
				player.velocity=Vector3.ZERO
				return true
			if p.y>G.SEA+1.05 and p.y>=ground and player.is_on_floor(): last_ground=p
		save_clock+=dt
		if save_clock>25. and (driving() or player.is_on_floor()) and not city.scene.sandbox_run:
			save_clock=0.
			city.scene.world.save_world()
	else:
		if player.is_on_floor(): last_ground=p
		if city.horizon.radius>0.: player.camera.far=city.horizon.radius
	if ridges.required(depth,city.horizon.radius) or ridges.visible: ridges.update_range(q,self,depth)
	return outside

# An additive sector field. Classic transfers and transport tickets still own
# indoor and transit resumes. Never write a slot mid chart translation.
func snapshot():
	if not city.active or crossing or city.scene.replay: return
	var book:Dictionary=city.scene.world.progress
	if rail.riding:
		book[rail.KEY]={"line":rail.index,"returning":rail.reverse,"time":rail.elapsed}
		book.erase(SLOT)
		return
	var p:=current()
	if (not outside and not driving()) or book.has("passenger_v4") or p.y<G.SEA+.5:
		book.erase(SLOT)
		return
	book[SLOT]={"version":1,"frame":frame,"x":p.x,"z":p.z,"yaw":city.scene.player.rotation.y,"gt":driving(),"view":driving() and tour.car.cockpit}

func resume(row):
	if not row is Dictionary or row.get("version")!=1 or not city.active or city.scene.world.progress.has("passenger_v4"): return
	for name_key in ["x","z","frame","yaw"]:
		if typeof(row.get(name_key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(row[name_key]): return
	var q:=Vector2(row.x,row.z)
	if row.frame!=frame or not G.WORLD.grow(-9.).has_point(q) or q.x>6890. or (G.inside(q)!=-1 and (row.get("gt")!=true or G.inside(q)!=frame or frame==3)): return
	if G.margin(q,frame)>356. and frame>0: return
	for i in range(1,4):
		if G.margin(q,i)<6. and not allowed(i): return
	G.prepare()
	var y:float=G.SHIFT[frame].y-.09 if G.inside(q)>=0 else G.surface(q)
	if y<G.SEA+.05: return
	var p:=Vector3(q.x,y+1.08,q.y)
	load_around(p,Vector3.ZERO)
	city.scene.player.position=p-G.SHIFT[frame]
	city.scene.player.rotation.y=wrapf(row.yaw,-PI,PI)
	outside=G.inside(q)<0
	if row.get("gt")==true:
		if not outside: city.stream(city.scene.player.position)
		_restore_car.call_deferred(p-Vector3.UP*1.08,city.scene.player.rotation.y,row.get("view")==true)
	last_ground=p
	snapshot()

var tour
var coast_traffic
func driving() -> bool: return tour!=null and tour.riding
func near_car() -> bool:
	return tour!=null and tour.visible and not tour.riding and current().distance_to(tour.position)<3.25 and city.scene.player.is_physics_processing()

const Crossing=preload("salt_bridge.gd")

# A physical way to initiate the existing radio introduction. Later
# conversations remain in the phone. The ledger owns discovery and reload.
func at_radio()->bool:
	if not outside or driving() or near_car() or rail.riding or frame!=0:return false
	var player=city.scene.player
	if player.flight.enabled or not player.is_physics_processing():return false
	var delta_p:=current()-Crossing.radio()
	if delta_p.length_squared()>6.25:return false
	var side:=Crossing.right(Crossing.STOP)
	if delta_p.dot(side)>-.36:return false
	var sight:Vector3=Crossing.radio()-player.camera.global_position
	if -player.camera.global_basis.z.dot(sight.normalized())<.79:return false
	var provider=city.scene.get_node_or_null("CausalWorld/Neighborhood")
	return provider!=null and provider.life.event("nikita","meet").is_empty()

func use_radio()->bool:
	if not at_radio():return false
	var reply:String=city.scene.get_node("CausalWorld/Neighborhood").use(Crossing.AXIS)
	if reply.is_empty():return false
	city.scene.player.life.notify("Никита · "+reply,5.8)
	return true

func _vehicle():
	if not tour:
		tour=preload("touring.gd").new()
		add_child(tour)
		tour.setup(self)

func call_car() -> bool:
	var a=city.scene.player
	if not city.active or frame==3 or rail.riding or driving() or not a.is_physics_processing() or not city.journey.ticket.is_empty(): return false
	if a.interior_world and a.interior_world.inside: return false
	if not outside and (a.position.y>1.5 or minf(absf(wrapf(a.position.x,-50.,50.)),absf(wrapf(a.position.z,-50.,50.)))>6.): return false
	_vehicle()
	var pose:=current()-Vector3.UP*.9
	for hand in [1.,-1.]:
		if tour.park(pose+a.basis.x*float(hand)*2.1,a.rotation.y): return true
	return false

func _restore_car(at:Vector3,yaw:float,view:bool):
	if current().distance_to(at)>3.: return
	_vehicle()
	if tour.park(at,yaw):
		tour.board()
		tour.car.cockpit=view
		snapshot()
