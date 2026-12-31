extends Node3D
## Small original, visual-only additions for the existing North district.
## All meshes share the existing PBR art library. No new collision, save,
## schedule or encounter records. Parent lifetime follows the old sector,
## room fittings or destructible balcony.
const Kit=preload("res://native/architecture_mesh.gd")
const Maps=preload("res://native/morozov_surface_detail.gd")
const TRAY="res://assets/interior_world/tray_"
const INK=Color("303f43")
const WOOD=Color("825c3e")
const OXIDE=Color("665044")
const IVORY=Color("dfd5b9")
const SNOW=Color("dce4ed")
const AMBER=Color("edc18c")
const POWER="morozov/north/demo/power/main"
const ROOM_LIGHT="morozov/north/demo/shop/light"
var circuit:Node
var bulb:OmniLight3D
var surface:ShaderMaterial
var puffs:Array[GPUParticles3D]=[]

static func exterior(sector:Node3D,at:Transform3D,world:Node):
	var art:=new()
	art.name="Bakery0340Display"
	sector.add_child(art)
	art.transform=at
	art.circuit=world
	art.build_window()

static func interior(parent:Node3D,world:Node):
	var art:=new()
	art.name="Bakery0340Counter"
	parent.add_child(art)
	art.circuit=world
	art.build_counter()

func power_changed(_id:String="",_state:Dictionary={}):
	# Same authoritative shop circuit. Keep the day/night encounter separate:
	# these are display goods, never the two interactive rolls on the scale.
	var on:bool=not is_instance_valid(circuit) or (bool(circuit.states.get(POWER,{}).get("active",true)) and bool(circuit.states.get(ROOM_LIGHT,{}).get("active",true)))
	if is_instance_valid(bulb):bulb.visible=on
	if surface:surface.set_shader_parameter("service_power",1. if on else 0.)
	for steam in puffs:
		if is_instance_valid(steam):steam.emitting=on

func watch_power():
	if is_instance_valid(circuit): circuit.state_changed.connect(power_changed)
	power_changed()

func crusts(poses:Array[Transform3D],distance_m:float):
	# The real pastry scan and material already ship in the 03:40 encounter.
	# Copy only its Mesh reference; one shared surface, no duplicate GLB or nodes.
	var donor:Node=load(TRAY+("mobile" if preload("res://native/morozov_visual_profile.gd").mobile() else "pc")+".glb").instantiate()
	var sample:MeshInstance3D=donor.find_child("Pastry",true,false)
	if not sample:
		donor.free()
		return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=sample.mesh
	donor.free()
	mm.instance_count=poses.size()
	for i in poses.size():mm.set_instance_transform(i,poses[i])
	var mat:=ORMMaterial3D.new()
	mat.albedo_texture=Maps.vram_plate(TRAY+"diff.jpg")
	mat.normal_enabled=true
	mat.normal_texture=Maps.vram_plate(TRAY+"nor_gl.jpg",true)
	mat.orm_texture=Maps.vram_plate(TRAY+"arm.jpg")
	mat.ao_enabled=true
	mat.roughness=.87
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var node:=MultiMeshInstance3D.new()
	node.name="BreadDisplay"
	node.multimesh=mm
	node.material_override=mat
	node.visibility_range_end=distance_m
	node.visibility_range_end_margin=2.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func build_window():
	# Existing Oven footprint: x ±1.76, local +Z faces street, glass z=2.033.
	# The original counter, shelf and exterior pane remain in place.
	var m:=Kit.new()
	m.lod_error=.055
	m.box(Vector3(0,2.522,2.139),Vector3(3.26,.36,.067),INK,Kit.ASH)
	m.lettering("ПЕКАРНЯ   03:40",Vector3(0,2.52,2.177),2.97,.224,AMBER,Kit.LIGHT)
	# Timber framed display behind the old pane, not on the pedestrian path.
	for x in [-1.49,0.,1.49]:
		m.box(Vector3(x,1.47,2.069),Vector3(.064,1.68,.07),OXIDE,Kit.ASH)
	m.box(Vector3(0,2.307,2.068),Vector3(3.14,.071,.09),OXIDE,Kit.ASH)
	m.box(Vector3(0,.939,1.888),Vector3(3.09,.085,.16),WOOD,Kit.ASH)
	m.box(Vector3(0,1.418,1.14),Vector3(2.99,.072,.67),WOOD,Kit.ASH)
	m.box(Vector3(0,1.846,.91),Vector3(2.92,.072,.48),WOOD,Kit.ASH)
	for x in [-1.45,1.45]:
		m.box(Vector3(x,1.59,1.13),Vector3(.059,1.19,.69),INK,Kit.METAL)
	m.box(Vector3(0,2.242,1.46),Vector3(2.62,.035,.09),AMBER,Kit.LIGHT)
	for i in 6:
		var px:float=(i-2.5)*.44
		for y in [1.42,1.85]:
			m.box(Vector3(px,y+.05,1.424 if y<1.5 else 1.14),Vector3(.13,.056,.02),IVORY,Kit.PAINT)
	var fitted:=Kit.place(self,m.bake(),"WarmShopJoinery",62.)
	surface=fitted.mesh.surface_get_material(0).duplicate()
	fitted.material_override=surface
	bulb=OmniLight3D.new()
	bulb.position=Vector3(0,2.13,1.31)
	bulb.omni_range=2.8
	bulb.light_color=Color("ffd099")
	bulb.light_energy=1.74
	bulb.shadow_enabled=false
	bulb.distance_fade_enabled=true
	bulb.distance_fade_begin=17.
	bulb.distance_fade_length=8.
	add_child(bulb)
	var loaves:Array[Transform3D]=[]
	for row in 2:
		for i in 7:
			var k:=1.65+.32*((i+row)%3)
			var at:=Vector3((i-3)*.4,[1.455,1.885][row],[1.21,.93][row])
			loaves.append(Transform3D(Basis(Vector3.UP,.10*float((i%3)-1)).scaled(Vector3(k,k,1.84*k/1.7)),at))
	crusts(loaves,28.)
	watch_power()

func mug(m:Kit,at:Vector3,glaze:Color,flip:float):
	# 97 mm ceramic mug, dark coffee surface and an actual rounded handle.
	m.taper(at,.015,.102,.103,IVORY,Kit.PAINT,16)
	m.taper(at+Vector3.UP*.015,.087,.035,.047,glaze,Kit.PAINT,16)
	m.taper(at+Vector3.UP*.102,.008,.047,.046,IVORY,Kit.PAINT,16)
	m.taper(at+Vector3.UP*.110,.003,.040,.039,Color("503522"),Kit.PAINT,16)
	for i in 7:
		var ang:=lerpf(-1.29,1.29,float(i)/7.)
		var next:=lerpf(-1.29,1.29,float(i+1)/7.)
		var a:=at+Vector3(flip*(.043+.033*cos(ang)),.061+.031*sin(ang),0)
		var b:=at+Vector3(flip*(.043+.033*cos(next)),.061+.031*sin(next),0)
		m.beam(a,b,.012,.012,glaze,Kit.PAINT)

func build_counter():
	# Counter at local (-1.83,.98,1.08). Right-hand margin is clear of the
	# existing scale, till, interaction rays and the 1.52 m door stroke.
	var m:=Kit.new()
	m.lod_error=.028
	mug(m,Vector3(-.88,1.023,.86),Color("b2c7c3"),1.)
	mug(m,Vector3(-.72,1.023,1.19),IVORY,-1.)
	m.taper(Vector3(-1.09,1.023,1.24),.018,.145,.15,IVORY,Kit.PAINT,20)
	m.box(Vector3(-1.04,1.025,.87),Vector3(.084,.004,.169),Color("d9d0b1"),Kit.PAINT,Basis(Vector3.UP,-.23))
	# Four small printed shelf price strips, actual wooden ledges left untouched.
	for row in 3:
		var y:=.23+.5*row
		for i in 5:
			m.box(Vector3(-3.1+.41*i,y+.039,-2.532),Vector3(.134,.049,.027),IVORY,Kit.PAINT)
	Kit.place(self,m.bake(),"CoffeeForTwo",13.)
	var bread:Array[Transform3D]=[Transform3D(Basis(Vector3.UP,.27).scaled(Vector3.ONE*1.18),Vector3(-1.09,1.041,1.24))]
	for row in 3:
		for i in 5:
			var factor:=1.34+.25*((i+row)%3)
			bread.append(Transform3D(Basis(Vector3.UP,.13*((i%3)-1)).scaled(Vector3(factor,factor,1.22*factor)),Vector3(-3.1+.41*i,.26+.5*row,-2.74)))
	crusts(bread,13.)
	for at in [Vector3(-.88,1.149,.86),Vector3(-.72,1.149,1.19)]:steam_at(at)
	watch_power()

func steam_at(at:Vector3):
	# Seven soft, local billboards per cup. No simulation when the supply
	# breaker is off, and no particles owned by a separate global manager.
	var steam:=GPUParticles3D.new()
	steam.amount=7
	steam.lifetime=1.42
	steam.preprocess=.8
	steam.position=at
	steam.visibility_aabb=AABB(Vector3(-.13,0,-.13),Vector3(.26,.47,.26))
	var motion:=ParticleProcessMaterial.new()
	motion.direction=Vector3(.08,1.,.05).normalized()
	motion.spread=15.
	motion.initial_velocity_min=.12
	motion.initial_velocity_max=.24
	motion.gravity=Vector3(0,.03,0)
	motion.scale_min=.6
	motion.scale_max=1.5
	steam.process_material=motion
	var cloud:=QuadMesh.new()
	cloud.size=Vector2(.065,.095)
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color(.93,.9,.85,.19),Color(1,1,1,0)])
	var map:=GradientTexture2D.new()
	map.gradient=gradient
	map.fill=GradientTexture2D.FILL_RADIAL
	map.fill_from=Vector2(.5,.5)
	map.fill_to=Vector2(.99,.5)
	map.width=24
	map.height=24
	var haze:=StandardMaterial3D.new()
	haze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.albedo_texture=map
	haze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	cloud.material=haze
	steam.draw_pass_1=cloud
	steam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.visibility_range_end=7.5
	add_child(steam)
	puffs.append(steam)

static func balcony(support:Node3D,level:int,column:int):
	# The parent is the existing separately destructible balustrade, not
	# the building shell. These details disappear/wake with that component.
	var m:=Kit.new()
	var tone:=Color("516a74") if (level+column)%3==1 else Color("6a5140") if level%2 else Color("59635d")
	for i in 7:
		var x:float=(i-3)*.354
		m.box(Vector3(x,0,.059),Vector3(.278,.604,.04),tone.darkened(.055*float(i%3)),Kit.PAINT)
		m.box(Vector3(x,.328,.064),Vector3(.29,.037,.06),SNOW,Kit.SNOW)
	# One localized flower box stays inside the existing 1.09 m slab envelope.
	if (level+column)%2==1:
		m.box(Vector3(.59,.412,-.125),Vector3(.88,.21,.243),WOOD,Kit.ASH)
		m.box(Vector3(.59,.518,-.125),Vector3(.84,.043,.23),SNOW,Kit.SNOW)
	for x in [-1.11,1.11]:
		m.box(Vector3(x,-.296,.08),Vector3(.039,.048,.03),OXIDE,Kit.METAL)
	Kit.place(support,m.bake(),"NorthBalconyCassette",58.)

static func street_wires(parent:Node3D):
	var m:=Kit.new()
	# The twelve six-metre spans are between the actual cast-iron M10
	# lamps at X ±8.8, Z -18…18. No new wires through crossing clearance.
	for side in [-1.,1.]:
		for i in 6:
			var z:float=-18.+i*6.
			for strand in 2:
				var x:float=side*(8.8+.07*strand)
				for j in 5:
					var a:float=j/5.
					var b:float=(j+1)/5.
					var p:=Vector3(x,3.47-.24*sin(PI*a)-strand*.055,z+a*6.)
					var q:=Vector3(x,3.47-.24*sin(PI*b)-strand*.055,z+b*6.)
					m.beam(p,q,.028,.028,INK,Kit.METAL)
	Kit.place(parent,m.bake(),"NorthOverheadLines",65.)

static func shelter(parent:Node3D):
	var m:=Kit.new()
	# Only a narrow fascia band and weather-battered under-roof edge.
	# Existing shelter, glass, bench, route UI and collision remain intact.
	m.box(Vector3(0,3.407,3.493),Vector3(2.86,.271,.047),INK,Kit.METAL)
	m.lettering("М10  ·  СЕВЕРНАЯ",Vector3(0,3.409,3.523),2.72,.158,IVORY,Kit.PAINT)
	for i in 12:
		var x:=.49*(i-5.5)
		m.taper(Vector3(x,3.395-.022*(i%4),3.494),.09+.031*(i%3),.028,.006,SNOW,Kit.SNOW,6)
	Kit.place(parent,m.bake(),"NorthShelterFascia",46.)
