extends Node3D
## Two glazed mugs and a child's hand-drawn house on the actual flat01 table.
## One streamed node, shared geometry, no extra physics/texture dependency.
var cup:MeshInstance3D
var guest:MeshInstance3D
var art:MeshInstance3D
func cup_mesh()->ArrayMesh:
	var rings:=[[.030,0.],[.034,.003],[.036,.012],[.043,.082],[.043,.086],[.041,.088],[.038,.083],[.032,.011],[.001,.01]]
	var b:=SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.set_smooth_group(0)
	for j in rings.size()-1:
		for i in 32:
			for uv in [Vector2i(0,0),Vector2i(1,1),Vector2i(0,1),Vector2i(0,0),Vector2i(1,0),Vector2i(1,1)]:
				var t:float=TAU*(i+uv.x)/32.
				var p:Array=rings[j+uv.y]
				b.add_vertex(Vector3(cos(t)*p[0],p[1],sin(t)*p[0]))
	for j in 18:
		for i in 8:
			for uv in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var a:float=-PI*.60+PI*1.20*(j+uv.x)/18.
				var theta:float=TAU*(i+uv.y)/8.
				b.add_vertex(Vector3(.041+.023*cos(a),.045+.032*sin(a),0.)+.0045*(Vector3(cos(a),sin(a),0)*cos(theta)+Vector3.BACK*sin(theta)))
	b.generate_normals()
	b.index()
	return b.commit()
func setup(fixture):
	name="KitchenMemories"
	fixture.add_child(self)
	position=Vector3(-.51,.853,.24)
	var mesh:=cup_mesh()
	cup=MeshInstance3D.new()
	cup.name="Teacup"
	cup.mesh=mesh
	var glaze:=StandardMaterial3D.new()
	glaze.albedo_color=Color("b6c8c0")
	glaze.roughness=.34
	glaze.cull_mode=BaseMaterial3D.CULL_DISABLED
	cup.material_override=glaze
	cup.rotation.y=-.7
	add_child(cup)
	guest=MeshInstance3D.new()
	guest.name="SecondCup"
	guest.mesh=mesh
	var honey:=glaze.duplicate() as StandardMaterial3D
	honey.albedo_color=Color("dcc18f")
	guest.material_override=honey
	guest.position=Vector3(.16,0,-.045)
	guest.rotation.y=2.4
	add_child(guest)
	# Tiny original postcard rasterised once, not packaged as a large photo.
	var image:=Image.create_empty(100,70,false,Image.FORMAT_RGB8)
	image.fill(Color("e7dcc6"))
	var lines:=[[[6,58],[91,56],"9fae93"],[[24,54],[25,32],"94694c"],[[24,54],[66,55],"94694c"],[[66,55],[65,32],"94694c"],[[21,33],[45,17],"aa6d58"],[[45,17],[69,33],"aa6d58"],[[21,33],[68,33],"aa6d58"],[[31,40],[38,41],"dd9e53"],[[31,45],[38,44],"dd9e53"],[[53,41],[59,40],"dd9e53"],[[53,45],[59,45],"dd9e53"],[[76,45],[78,58],"698897"],[[72,49],[83,48],"698897"],[[77,58],[72,62],"698897"],[[78,58],[83,62],"698897"]]
	for l in lines:
		var a:=Vector2i(l[0][0],l[0][1])
		var z:=Vector2i(l[1][0],l[1][1])
		var n:=maxi(absi(z.x-a.x),absi(z.y-a.y))
		for i in n+1:
			var v:=Vector2i(Vector2(a).lerp(Vector2(z),float(i)/maxi(1,n)).round())
			image.fill_rect(Rect2i(v,Vector2i(2,2)),Color(l[2]))
	image.generate_mipmaps()
	var paper:=StandardMaterial3D.new()
	paper.albedo_texture=ImageTexture.create_from_image(image)
	paper.roughness=.95
	paper.cull_mode=BaseMaterial3D.CULL_DISABLED
	var quad:=QuadMesh.new()
	quad.size=Vector2(.14,.10)
	art=MeshInstance3D.new()
	art.name="FamilyDrawing"
	art.mesh=quad
	art.material_override=paper
	# A flat postcard at +2 mm disappeared inside the existing desk's raised
	# blotter. Stand it as a real folded card; do not disable depth testing.
	art.rotation=Vector3(-.32,.09,0)
	art.position=Vector3(.113,.057,.083)
	add_child(art)
	var reverse:=MeshInstance3D.new()
	reverse.name="Fold"
	reverse.mesh=quad
	var stock:=StandardMaterial3D.new()
	stock.albedo_color=Color("ded0b4")
	stock.roughness=.95
	stock.cull_mode=BaseMaterial3D.CULL_DISABLED
	reverse.material_override=stock
	reverse.rotation.x=.64
	reverse.position=Vector3(0,.05*(1.-cos(.64)),-.05*sin(.64))
	art.add_child(reverse)
	guest.hide()
	art.hide()
func aimed(ray:RayCast3D)->bool:
	var s:=ray.global_position
	var d:=cup.global_position+Vector3.UP*.044-s
	var dir:=-ray.global_basis.z
	var t:=dir.dot(d)
	if t<.16 or t>2.0 or (d-dir*t).length_squared()>.009: return false
	ray.force_raycast_update()
	return not ray.is_colliding() or s.distance_to(ray.get_collision_point())>=t-.085

const Home=preload("home.gd")
const Kit=preload("res://native/architecture_mesh.gd")
const Household=preload("res://native/actors/household.gd")
const Cat=preload("res://native/life/encounters/cat.gd")
var resident:=Household.new()
var relative:=Household.new()
var kitten:Node3D
var tail:Node3D
var liquid:Node3D
var coat:Node3D
var towel:Node3D
var memo:Node3D
var rings:Node3D
var cup_tint:Color
var stroke:=-1000
var base:=Vector3.ZERO
var floor_spots:=[]
var signature:=""
var retry_tick:=-1
var observer:Node3D
var attic_corner:Node3D
const SLOTS:=[Vector2(-1.33,.72),Vector2(1.38,.73),Vector2(-.88,1.36),Vector2(.93,1.39),Vector2(-1.68,1.62),Vector2(1.73,1.62),Vector2(.16,1.85)]
const CLEARANCE:={"adult":Vector2(.29,1.84),"teen":Vector2(.27,1.68),"child":Vector2(.24,1.32),
	"infant":Vector2(.41,.47),"cat":Vector2(.29,.52),"coat":Vector2(.28,1.2)}
var clock:=0.

func _details():
	cup_tint=cup.material_override.albedo_color
	var k:=Kit.new()
	k.taper(Vector3(0,.074,0),.003,.036,.036,Color("47291d"),Kit.ASH,24)
	liquid=Kit.place(self,k.bake(),"Coffee",6.)
	k=Kit.new()
	var f:=Color("4e686e")
	k.beam(Vector3(0,.98,0),Vector3(0,1.16,0),.026,.026,Color("a08043"))
	k.box(Vector3(0,.87,0),Vector3(.36,.52,.085),f,Kit.CLOTH)
	for s in [-1.,1.]:
		k.beam(Vector3(.136*s,1.09,0),Vector3(.237*s,.62,.034),.1,.11,f,Kit.CLOTH)
		k.beam(Vector3(.076*s,1.135,.052),Vector3(0,1.,.052),.04,.02,Color("899689"),Kit.CLOTH)
	k.beam(Vector3(0,.62,.05),Vector3(0,1.,.052),.009,.012,Color("c6b68a"))
	k.beam(Vector3(0,.01,0),Vector3(0,.99,0),.035,.035,Color("926b42"))
	k.taper(Vector3.ZERO,.05,.135,.052,Color("78553e"),Kit.ASH,16)
	coat=Kit.place(self,k.bake(),"Raincoat",9.)
	coat.hide()
	k=Kit.new()
	k.box(Vector3.ZERO,Vector3(.21,.048,.13),Color("b6cfcf"),Kit.CLOTH)
	k.box(Vector3(0,.023,0),Vector3(.024,.008,.132),Color("4b8c88"),Kit.CLOTH)
	towel=Kit.place(self,k.bake(),"Linen",7.)
	towel.position=Vector3(.7,.023,.02)
	k=Kit.new()
	k.box(Vector3.ZERO,Vector3(.12,.002,.098),Color("efe2c0"),Kit.CLOTH)
	for j in 4: k.box(Vector3(-.012,.002,.014*j-.032),Vector3(.067+.013*sin(j),.001,.004),Color("635850"))
	memo=Kit.place(self,k.bake(),"Note",6.)
	memo.position=Vector3(.35,.003,.02)
	k=Kit.new()
	for side in [-1,1]:
		for i in 16:
			var a:=TAU*i/16.
			var b:=TAU*(i+1)/16.
			var o:=Vector3(side*.016,.003,0.)
			k.beam(o+.012*Vector3(cos(a),0,sin(a)),o+.012*Vector3(cos(b),0,sin(b)),.003,.005,Color("d8b46c"))
	rings=Kit.place(self,k.bake(),"Rings",4.)
	rings.position=Vector3(.31,.008,.019)

# The lease comes from the actual mounted fixture. Only place people on a
# verified floor and outside the chair, furniture and player at acquisition.
func _floor(x:float,z:float,player,kind:String)->Vector3:
	var at:=get_parent_node_3d().to_global(Vector3(x,0,z))
	var space:=get_world_3d().direct_space_state
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.36,at-Vector3.UP*.32))
	if not hit or hit.normal.y<.88 or absf(hit.position.y-at.y)>.18: return Vector3.INF
	# The long carrycot needs more horizontal space, not adult headroom.
	var envelope:Vector2=CLEARANCE[kind]
	var shape:=CylinderShape3D.new()
	shape.radius=envelope.x
	shape.height=envelope.y
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=shape
	probe.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*(envelope.y*.5+.025))
	if not space.intersect_shape(probe,1).is_empty() or player.global_position.distance_to(hit.position+Vector3.UP*.8)<.77: return Vector3.INF
	return to_local(hit.position)

# Godot queries the surface overrides during instance detachment. Keep
# their Resources alive until every RID has detached, including room unload.
func _drop(model):
	if not is_instance_valid(model.art): return
	var holds:=[]
	for part in model.art.find_children("*","MeshInstance3D",true,false):
		if not part.mesh: continue
		holds.append(part.mesh)
		for i in part.mesh.get_surface_count():
			holds.append(part.get_active_material(i))
		part.mesh=null
	model.release()
	holds.clear()

func _exit_tree():
	_drop(resident)
	_drop(relative)

func _place(model,age:String,who:String,spot:Vector3):
	if spot.is_finite() and model.mount(self,age,false,who):
		model.art.position=spot
		# The resident meshes face -Z. Face the tea table, not the wall.
		var toward:Vector3=cup.position-spot
		model.art.rotation.y=atan2(-toward.x,-toward.z)
		model.art.name="Household"+age.capitalize()

func _take_spot(kind:String,player,preferred:Vector3=Vector3.INF)->Vector3:
	var candidates:=SLOTS.duplicate()
	if preferred.is_finite():
		var at:=get_parent_node_3d().to_local(to_global(preferred))
		candidates.push_front(Vector2(at.x,at.z))
	for xy:Vector2 in candidates:
		var spot:=_floor(xy.x,xy.y,player,kind)
		if spot.is_finite() and floor_spots.all(func(v):return v.distance_squared_to(spot)>.78*.78):
			floor_spots.append(spot)
			return spot
	return Vector3.INF

# Each occupant owns one visual lease, independently of props or other
# people. A busy floor is transient: retry after a bounded delay instead of
# treating the absence as a permanent decision about this timeline.
func _arrange(zone:String,adult:String,age:String,animal:bool,hanging:bool,player,t:int):
	var look:=str([zone,adult,age,animal,hanging])
	var missed:bool=(not adult.is_empty() and not is_instance_valid(resident.art)) or (not age.is_empty() and not is_instance_valid(relative.art)) or (animal and not is_instance_valid(kitten)) or (hanging and not coat.visible)
	if look==signature and (not missed or (t<retry_tick and t>=retry_tick-120)): return
	signature=look
	retry_tick=t+120
	var last_pos:=Vector3.INF
	if is_instance_valid(relative.art) and relative.stage!=age:
		last_pos=relative.art.position
		_drop(relative)
	if is_instance_valid(resident.art) and resident.role!=adult: _drop(resident)
	if not animal and is_instance_valid(kitten):
		kitten.free()
		kitten=null
		tail=null
	if not hanging: coat.hide()
	floor_spots.clear()
	if is_instance_valid(relative.art): floor_spots.append(relative.art.position)
	if is_instance_valid(resident.art): floor_spots.append(resident.art.position)
	if is_instance_valid(kitten): floor_spots.append(base)
	if coat.visible: floor_spots.append(coat.position)
	if age and not is_instance_valid(relative.art): _place(relative,age,"",_take_spot(age,player,last_pos))
	if adult and not is_instance_valid(resident.art): _place(resident,"adult",adult,_take_spot("adult",player))
	if animal and not is_instance_valid(kitten):
		var there:=_take_spot("cat",player)
		if there.is_finite(): _adopt(player.life.encounters.notes,there)
	if hanging and not coat.visible:
		var there:=_take_spot("coat",player)
		if there.is_finite():
			coat.position=there
			coat.show()

func _adopt(notes,spot:Vector3):
	# Reuse only the authored cat mesh. Do not install a second encounter,
	# its input handler, journal, sound players, lights or world targets.
	var source:=Cat.new()
	source.notes=notes
	source.build()
	kitten=source.cat
	tail=source.tail
	source.remove_child(kitten)
	source.voice.free()
	source.light.free()
	source.free()
	add_child(kitten)
	kitten.position=spot
	base=spot

func refresh(life,zone:String,player,t:int):
	if not liquid: _details()
	if zone=="attic":
		if not is_instance_valid(attic_corner):
			attic_corner=preload("res://native/noctis_attic_reference.gd").new()
			attic_corner.setup(self)
		attic_corner.update_anchors(life)
	var here:bool=Home.address(life)==zone
	var adult:=""
	var age:=""
	var two:=false
	var married:=false
	var note:=false
	for w in life.Book.PARTNERS:
		var visiting:Dictionary=life.event(w,"guest")
		var paused:bool=not life.event(w,"pause").is_empty()
		if visiting and not paused and Home.ROOMS.find(zone)==visiting.amount and here: adult=w
		if not here or not life.event(w,"dinner"): continue
		two=true
		note=not life.event(w,"home").is_empty()
		married=not life.event(w,"wedding").is_empty()
		# Dinner is an invitation for one visit; it is not consent to move in.
		var visit_age:int=t-int(life.event(w,"dinner").tick)
		if adult=="" and not paused and (note or (visit_age>=0 and visit_age<Home.VISIT_TICKS)) and life.Pop.shift(life.pop.records[w],t)!=1: adult=w
		if life.event(w,"child"): age=Home.AGES[clampi(life.event(w,"age").get("amount",0),0,3)]
	if adult:
		var street=player.life.citizens.live.get(life.Book.PEOPLE[adult][2])
		if is_instance_valid(street) and street.is_visible_in_tree(): adult=""
	var animal:bool=here and not life.event("house","cat").is_empty()
	var hanging:bool=life.event(zone,"coat").get("amount")==1
	observer=player
	_arrange(zone,adult,age,animal,hanging,player,t)
	guest.visible=two or adult!=""
	art.visible=age!=""
	liquid.visible=life.event(zone,"coffee").get("amount")==1
	towel.visible=life.event(zone,"shower").get("amount")==1
	memo.visible=note or (here and not life.event("house","afterword").is_empty())
	rings.visible=married
	stroke=life.event("house","stroke").get("tick",-1000)
	cup.material_override.albedo_color=Color("d8b46c") if life.event(zone,"decor").get("amount")==1 else cup_tint
	clock=float(t)/60.
	set_process(is_instance_valid(kitten) or is_instance_valid(relative.art) or is_instance_valid(resident.art))

func _process(dt:float):
	clock+=dt
	if is_instance_valid(kitten):
		var touch:=clampf(1.-(clock-float(stroke)/60.)/5.,0.,1.)
		tail.rotation.x=(.34+.45*touch)*sin(clock*2.7)
		kitten.rotation.y=.55+sin(clock*.96)*(.12+.38*touch)
		kitten.position=base+Vector3(.09*touch*sin(clock*3.),0,0)
	if is_instance_valid(resident.art): _idle(resident,clock,dt)
	if is_instance_valid(relative.art): _idle(relative,clock+.36,dt)

func _idle(model,time:float,dt:float):
	# Greet someone nearby with a small head turn; keep feet planted. Never
	# turn the whole actor to follow someone behind them.
	if not is_instance_valid(model.skeleton): return
	var target:=0.
	if is_instance_valid(observer):
		var p:Vector3=model.art.to_local(observer.global_position)
		var horizontal:=Vector2(p.x,p.z)
		if p.z<-.1 and horizontal.length_squared()<2.3*2.3:
			target=clampf(atan2(-p.x,-p.z),-.43,.43)
	model.gaze=move_toward(model.gaze,target,dt*.85)
	model.show_pose(0.,time,false)
