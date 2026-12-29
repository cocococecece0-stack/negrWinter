extends Node3D
## Arc length follows the physical rail sample table. A save carries the
## line and time, never an unchecked camera transform or a second avatar.
const G=preload("geo.gd")
const K=preload("../architecture_mesh.gd")
const Shell=preload("../transport/carriage.gd")
const Passage=preload("../transport/passage.gd")
const Sound=preload("../transport/audio.gd")
const Shells=preload("../aurelia_art/elevated.gd")
const DWELL=2.6
const KEY="regional_train_v1"
var reach
var actor
var riding:=false
var index:=-1
var station:=-1
var reverse:=false
var duration:=0.
var elapsed:=0.
var clock:=0.
var fast:=false
var audio:=Sound.new()
var doors:=[]
var body:Node3D
var last:=0.
var near:=false
var coach_path:PackedVector3Array
var distance:=PackedFloat32Array()
var platform:=Vector3.ZERO
var shoulder:=false
var theta:=0.
var first:=true

func _exterior():
	body=Node3D.new()
	add_child(body)
	var sh:=ShaderMaterial.new()
	sh.shader=preload("coach.gdshader")
	sh.set_shader_parameter("plate",load("res://assets/blue_metal_plate_diff_1k.jpg"))
	sh.set_shader_parameter("relief",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	sh.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	K.place(body,Shells.coach(true),"Intercity",205.).material_override=sh
	Shell.install(body,"Interurban","Lining",51.)
	Shell.cabin(body)
	var glass:=StandardMaterial3D.new()
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.16,.27,.32,.23)
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.roughness=.097
	var panes:=K.new()
	for side:float in [-1.,1.]:
		var panel:=K.new()
		panel.box(Vector3(0,-.89,0),Vector3(.065,1.05,.9),Shells.BRASS,K.PAINT)
		panel.box(Vector3(0,.93,0),Vector3(.067,.35,.9),Shells.ZINC,K.PAINT)
		for j:float in [-1.,1.]:
			panel.box(Vector3(0,.18,j*.42),Vector3(.07,1.17,.063),Shells.INK,K.METAL)
			var a:=.88*j if side<0. else 0.
			var z:=4.85*j
			panes.face(Vector3(1.96*side,-.417,a),Vector3(1.96*side,-.417,z),Vector3(1.895*side,.949,z),Vector3(1.895*side,.949,a),Color.WHITE,K.GLASS)
		var leaf:=K.place(body,panel.bake(),"Leaf",105.)
		leaf.material_override=sh
		Shell.seal(leaf)
		var pane:=K.new()
		pane.box(Vector3(0,.18,0),Vector3(.012,1.14,.82),Color.WHITE)
		K.place(leaf,pane.bake(),"Glass",80.).material_override=glass
		doors.append(leaf)
	K.place(body,panes.bake(),"SideGlass",92.).material_override=glass

func _set_path(i:int):
	index=i
	coach_path=G.tracks[i]
	distance.clear()
	distance.append(0.)
	for j in range(1,coach_path.size()): distance.append(distance[-1]+coach_path[j-1].distance_to(coach_path[j]))
	duration=2.*DWELL+(distance[-5]-distance[4])/(40.*.82)

func _move(value:float,gate:float):
	var metres:=lerpf(distance[4],distance[-5],value)
	var k:=clampi(distance.bsearch(metres),1,distance.size()-1)
	var t:=inverse_lerp(distance[k-1],distance[k],metres)
	var at:=coach_path[k-1].lerp(coach_path[k],t)
	var tangent:=(coach_path[k+1]-coach_path[k-2]).normalized()
	basis=Basis.looking_at(tangent,Vector3.UP)
	position=at+basis.y*1.97
	platform=at-basis.x*4.12+Vector3.UP*1.47
	for j in 2: doors[j].position=Vector3(-2.015,0,(j*2-1)*(.45+gate*.94))

func update(manager,at:Vector3,dt:float):
	reach=manager
	actor=manager.city.scene.player
	if riding:
		step(dt)
		return
	near=false
	if not G.data or not manager.city.canal_open() or manager.driving(): return
	var best:=146.
	var next:=-1
	for i in [11,12]:
		for end in 2:
			var path:=G.tracks[i]
			var d:=at.distance_to(path[4 if end==0 else -5])
			if d<best:
				best=d
				next=i
				station=end
	if next<0:
		if body:
			remove_child(body)
			body.queue_free()
			body=null
			doors.clear()
			audio.silence()
			audio=Sound.new()
		return
	if not body: _exterior()
	if index!=next: _set_path(next)
	_move(float(station),1.)
	near=at.distance_to(platform)<4.3 and actor.is_physics_processing() and reach.city.journey.ticket.is_empty()

func nameplate() -> String:
	if riding: return ("Обычный ход" if fast else "Ускорить путь") if elapsed>DWELL else "Отмена посадки"
	return "Сесть · "+("Синьхай" if station==0 else "Морозов")

func begin(back:bool,t:=0.):
	if riding: return
	shoulder=actor.shoulder and actor.shoulder.enabled
	if shoulder: actor.toggle_view()
	reverse=back
	riding=true
	near=false
	fast=false
	elapsed=t
	last=0.
	first=true
	actor.passenger=self
	actor.collision_mask=0
	actor.collision_layer=0
	actor.velocity=Vector3.ZERO
	actor.viewmodel.visible=false
	actor.camera.rotation=Vector3.ZERO
	reach.city.scene.get_node("TouchControls").reset_touches()
	step(0.)
	reach.city.scene.world.save_world()

func interact() -> bool:
	if riding:
		if elapsed<=DWELL: finish()
		else: fast=not fast
		return true
	if near:
		begin(station==1)
		return true
	return false

func step(dt:float):
	elapsed=minf(duration,elapsed+dt*(3. if fast else 1.))
	var t:=Passage.travel(elapsed,duration,DWELL)
	var edge:=minf(elapsed,duration-elapsed)
	var gate:=1.-smoothstep(1.65,2.53,edge)
	_move(1.-t if reverse else t,gate)
	var distance_now:=t*distance[-1]
	if dt>0.: audio.carriage(body,(distance_now-last)/dt,gate)
	last=distance_now
	var seat:=position+basis*Vector3(-.32,-.47,0)
	actor.position=platform.lerp(seat,smoothstep(.11,1.52,edge))-G.SHIFT[reach.frame]
	var heading:=basis.get_euler().y
	if first:
		actor.rotation.y=heading+1.23
		first=false
	else: actor.rotation.y+=angle_difference(theta,heading)
	theta=heading
	clock+=dt
	if clock>22.:
		clock=0.
		reach.city.scene.world.save_world()
	if elapsed>=duration: finish()

func finish():
	actor.position=platform-G.SHIFT[reach.frame]
	actor.passenger=null
	actor.collision_mask=1
	actor.collision_layer=2
	actor.viewmodel.visible=true
	if shoulder: actor.toggle_view()
	riding=false
	audio.silence()
	reach.city.scene.get_node("TouchControls").reset_touches()
	reach.city.scene.world.progress.erase(KEY)
	reach.city.scene.world.save_world()

func resume(manager,ticket):
	if not ticket is Dictionary or ticket.get("line") not in [11.,12.] or not ticket.get("returning") is bool: return
	if typeof(ticket.get("time")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(ticket.time) or not manager.city.canal_open(): return
	G.prepare()
	reach=manager
	actor=manager.city.scene.player
	_set_path(int(ticket.line))
	if ticket.time<0 or ticket.time>duration: return
	if not body: _exterior()
	begin(ticket.returning,ticket.time)
