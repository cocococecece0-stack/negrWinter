extends Node3D
const G=preload("geo.gd")
const PLATES:="res://assets/country/"
const Scan=preload("../street_finish.gd")
var material:ShaderMaterial
var cache:={}
var layout:=[]
var live:={}
var selected:=-1
# Attachments share the original building datum. Indices 0,10,12 remain
# the stove, beacon and receiver. No extra action or save IDs.
const ANNEX=["winter_porch","fuel_shed","keeper","winter_porch","fuel_shed",
	"warehouse_pier","davit","warehouse_pier","davit","davit",
	"watch_platform","keeper","receiver","keeper","cutwater"]
var timer:=0.
var scene
var plume:GPUParticles3D
var glow:OmniLight3D

func add_model(id:String,p:Vector3,yaw:float,tip:=0.,extent:=460.):
	layout.append([id,p,Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tip),extent])

func setup(manager):
	scene=manager.scene
	G.prepare()
	# Foundation heights coincide with the terraces in watershed.py.
	for item in [[-1234,6232,PI],[-1209,6228,PI],[-1187,6244,-1.27],[-1202,6274,.11],[-1231,6270,.04]]:
		add_model("wayhouse",Vector3(item[0],-6,item[1]),item[2])
	for item in [[148,7180,.26],[144,7158,-.22],[214,7164,.1],[222,7194,-.51],[131,7217,.73]]:
		add_model("inundated",Vector3(item[0],-34.12,item[1]),item[2],.06)
	add_model("beacon",Vector3(1059,-23,8180),0.,0.,1400.)
	add_model("wayhouse",Vector3(1032,-23,8197),-.34)
	add_model("array",Vector3(5990,218,4090),.8,0.,1400.)
	add_model("wayhouse",Vector3(5967,218,4075),PI)
	add_model("vault",Vector3(5746,7,2636),PI*.41,0.,710.)
	for i in [11,12]:
		var path:=G.tracks[i]
		for j in [4,path.size()-5]:
			var tangent:Vector3=(path[j+1]-path[j-1]).normalized()
			var right:=Vector3.UP.cross(tangent).normalized()
			var theta:=atan2(tangent.x,tangent.z)
			var pos:Vector3=path[j]+right*4.78
			add_model("shelter",pos,theta,-asin(tangent.y))
	# Three adjacent vaults on the approach to the high ridge.
	var road:=G.tracks[1]
	for j in [69,71,73]:
		var tangent:Vector3=(road[j+1]-road[j-1]).normalized()
		add_model("vault",road[j],atan2(tangent.x,tangent.z),-asin(tangent.y),730.)

	# Append without changing the order of existing switches or shelters.
	for lot in G.Compounds.LOTS:
		add_model(lot[0],lot[1],lot[2],0.,380.)

func plates():
	material=ShaderMaterial.new()
	material.shader=preload("wayside.gdshader")
	Scan.bind(material,"wood","dark_wood")
	Scan.bind(material,"wall","concrete_slab_wall_02")
	for ext in ["","_n","_arm"]:
		var suf:String={"":"diff","_n":"nor_gl","_arm":"arm"}[ext]
		material.set_shader_parameter("frost"+ext,load("res://assets/north/snow_02_"+suf+".jpg"))
	for key in ["metal","slate"]:
		for ext in ["","_n","_arm"]:
			var channel:String={"":"diff","_n":"nor_gl","_arm":"arm"}[ext]
			var file:="noctis/castle_wall_slates_" if key=="slate" else ("architecture/" if ext=="_arm" else "")+"blue_metal_plate_"
			material.set_shader_parameter(key+ext,load("res://assets/"+file+channel+"_1k.jpg"))

func mesh_for(id:String) -> Mesh:
	if not cache.has(id):
		if not material: plates()
		var model=load(PLATES+id+".glb").instantiate()
		var part=model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
		cache[id]={"mesh":part.mesh,"shape":part.mesh.create_trimesh_shape()}
		model.free()
	return cache[id].mesh

func _build(index:int):
	var spec:Array=layout[index]
	var id:String=spec[0]
	var root:=StaticBody3D.new()
	root.name=id+"_"+str(index)
	root.transform=Transform3D(spec[2],spec[1])
	var view:=MeshInstance3D.new()
	view.mesh=mesh_for(id)
	view.material_override=material
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(view)
	var hit:=CollisionShape3D.new()
	hit.shape=cache[id].shape
	root.add_child(hit)
	if index<ANNEX.size():
		var part:String=ANNEX[index]
		var addition:=MeshInstance3D.new()
		addition.name=part
		addition.mesh=mesh_for(part)
		addition.material_override=material
		addition.visibility_range_end=328. if id in ["array","beacon","vault"] else 230.
		addition.visibility_range_end_margin=14.
		root.add_child(addition)
		var contact:=CollisionShape3D.new()
		contact.shape=cache[part].shape
		root.add_child(contact)
	add_child(root)
	live[index]=root
	if index==0:
		plume=GPUParticles3D.new()
		plume.position=Vector3(-3.18,5.46,-1.65)
		plume.local_coords=true
		plume.amount=18
		plume.lifetime=4.
		plume.visibility_aabb=AABB(Vector3(-3,-1,-3),Vector3(12,13,9))
		var drift:=ParticleProcessMaterial.new()
		drift.gravity=Vector3(.42,.13,0.)
		drift.direction=Vector3.UP
		drift.spread=12
		drift.initial_velocity_min=1.25
		drift.initial_velocity_max=1.84
		var growth:=CurveTexture.new()
		growth.curve=Curve.new()
		growth.curve.add_point(Vector2(0,.13))
		growth.curve.add_point(Vector2(1,1))
		drift.scale_curve=growth
		plume.process_material=drift
		var puff:=QuadMesh.new()
		puff.size=Vector2(2.,2.)
		var mist:=ShaderMaterial.new()
		mist.shader=preload("plume.gdshader")
		puff.material=mist
		plume.draw_pass_1=puff
		plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(plume)
	if id=="beacon":
		glow=OmniLight3D.new()
		glow.position=Vector3(0,27,0)
		glow.omni_range=14.
		glow.light_color=Color("ffb267")
		root.add_child(glow)

func update(p:Vector3,dt:float,wet:float):
	timer+=dt
	if not scene: return
	var progress:Dictionary=scene.world.progress
	var beam:=.53 if not progress.get("lightwatch_v1",false) else 2.91+2.2*pow(maxf(0.,cos(timer*1.1)),12.)
	if material:
		material.set_shader_parameter("beacon",beam)
		material.set_shader_parameter("wetness",clampf(wet,0,1))
	if is_instance_valid(glow): glow.light_energy=beam*.58
	if is_instance_valid(plume): plume.emitting=not progress.get("stove_v1",false)
	selected=-1
	for i in layout.size():
		var item:Array=layout[i]
		var d:=p.distance_to(item[1])
		if d<item[3] and not live.has(i): _build(i)
		elif d>item[3]+45. and live.has(i):
			remove_child(live[i])
			live[i].queue_free()
			live.erase(i)
		if live.has(i):
			var root:Node3D=live[i]
			root.get_child(0).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d<92. else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i<ANNEX.size(): root.get_child(2).cast_shadow=root.get_child(0).cast_shadow
			root.collision_layer=1 if d<124. else 0
		if i==0 and p.distance_to(item[1]+Vector3(3.18,1,1.65))<2.8: selected=i
		if item[0]=="beacon" and d<6.5: selected=i
		if item[0]=="array" and d<5.3: selected=i

func action() -> String:
	if selected<0: return ""
	match layout[selected][0]:
		"beacon": return "Погасить огонь" if scene.world.progress.get("lightwatch_v1",false) else "Зажечь маяк"
		"array": return "Сигнал · 22:37" if scene.world.progress.get("echo_v1",false) else "Принять сигнал"
		"wayhouse": return "Открыть заслонку" if scene.world.progress.get("stove_v1",false) else "Прикрыть заслонку"
	return ""

func use() -> bool:
	if selected<0: return false
	var key:String={"wayhouse":"stove_v1","array":"echo_v1","beacon":"lightwatch_v1"}[layout[selected][0]]
	scene.world.progress[key]=not scene.world.progress.get(key,false)
	if key=="echo_v1" and scene.world.progress[key]:
		var voice:=AudioStreamPlayer3D.new()
		voice.stream=preload("res://native/core/packs/district.gd").door()
		voice.pitch_scale=.63
		voice.finished.connect(voice.queue_free)
		live[selected].add_child(voice)
		voice.play()
	scene.world.save_world()
	return true
