extends Node3D
## Occupied shop only. SCALE and TILL, the actor, oven window, schedule,
## rolls and evidence remain entirely under life/encounters/bread.gd.
const M=preload("millwork.gd")
const A=preload("addresses.gd")
const Power=preload("res://native/morozov_reference/north_detail.gd")
const KEY="interior_v1/morozov/shop/espresso"
const SWITCH=Vector3(-2.943,1.372,2.968)
# Brass shelf at 1.020, top of drip grille .075 + .009/2 above it.
const CUP=Vector3(-2.943,1.0995,3.053)
const SHELF=.26
const BACK_TOP=.9525
const IVORY=Color("e4d9bd")
const COPPER=Color("b47b49")
const CAFE=Color("623a29")
var world
var button:Node3D
var lighting:ShaderMaterial
var case_light:OmniLight3D
var crema:MeshInstance3D
var pour:MeshInstance3D
var rising:MeshInstance3D
var fill:=0.
var heat:=0.
var on:=false
var filled:=false

func install(fixture):
	name="MorningShift"
	fixture.add_child(self)
	world=fixture.world
	var shop:Node3D=fixture.get_parent().demo.interiors.suites.shop.get_parent_node_3d()
	global_transform=shop.global_transform
	var m:=M.new()
	casework(m)
	espresso(m)
	table(m)
	var fitted:=M.place(self,m.bake(),"BakeryService",14.)
	lighting=preload("finishes.gd").bind(fixture.area)
	lighting.set_shader_parameter("daylight",0.)
	lighting.set_shader_parameter("bakery",true)
	fitted.material_override=lighting
	button=Node3D.new()
	button.name="GroupSwitch"
	add_child(button)
	button.position=SWITCH
	if world.states.has(KEY): world.register_object(KEY,button,1.)
	world.state_changed.connect(changed)
	filled=bool(world.states.get(KEY,{}).get("active",false))
	fill=float(filled)
	changed()
	tick(0.)

func _exit_tree():
	if is_instance_valid(world):
		if world.state_changed.is_connected(changed): world.state_changed.disconnect(changed)
		if world.objects.get(KEY,{}).get("node")==button: world.objects.erase(KEY)

func changed(key:String="",_state:Dictionary={}):
	if key!="" and key!=KEY and key!=Power.ROOM_LIGHT and key!=Power.POWER: return
	on=bool(world.states.get(Power.POWER,{}).get("active",true))
	var lit:=on and bool(world.states.get(Power.ROOM_LIGHT,{}).get("active",true))
	lighting.set_shader_parameter("power",float(lit))
	lighting.set_shader_parameter("reading",float(on))
	case_light.visible=lit
	filled=bool(world.states.get(KEY,{}).get("active",false))
	if not filled: heat=0.
	tick(0.)

func aimed(player)->bool:
	return not is_instance_valid(player.seat_owner) and A.aimed(player,to_global(SWITCH),.211,1.73)

func request()->Dictionary:
	var caption:="Выпить эспрессо" if filled else ("Сварить эспрессо" if on else "Кофемашина без питания")
	if filled and fill<1.: caption="Остановить подачу"
	return {"label":caption,"history":KEY}

func use(rewind:bool)->bool:
	if rewind: return world.rewind_object(KEY)
	if not filled and not on: return false
	if not world.objects.has(KEY): world.register_object(KEY,button,1.)
	var state:Dictionary=world.states[KEY].duplicate()
	state.active=not filled
	return world.set_object_state(KEY,state)

func tick(dt:float):
	if dt>0. and not filled and fill==0.: return
	if dt>0. and filled and fill==1. and heat==0.: return
	if filled:
		if on and fill<1.:
			fill=move_toward(fill,1.,dt/2.35)
			heat=1.
		else: heat=move_toward(heat,0.,dt/24.)
	else: fill=0.
	crema.visible=fill>.012
	crema.position=CUP+Vector3.UP*(.009+.061*fill)
	pour.visible=filled and on and fill<1.
	pour.position=crema.position
	pour.scale.y=1.223-crema.position.y
	rising.visible=heat>.025 and fill>.32
	if rising.visible:
		rising.position=crema.position
		rising.mesh.material.set_shader_parameter("heat",heat)

func casework(m:M):
	# Enclose the pre-existing fifteen loaves. Glass fronts lean back at
	# the top and stop short of the shelf fronts. No extra collision in the aisle.
	var glass:=M.new()
	for side in [-1.,1.]:
		var x:float=-2.27+side*1.154
		m.box(Vector3(x,1.,-2.665),Vector3(.067,1.664,.49),M.JADE,M.ASH)
		m.box(Vector3(x,1.003,-2.412),Vector3(.023,1.62,.026),COPPER,M.METAL)
	m.box(Vector3(-2.27,1.824,-2.747),Vector3(2.39,.065,.589),M.DARK,M.ASH)
	m.box(Vector3(-2.27,1.874,-2.493),Vector3(2.34,.108,.062),M.JADE,M.PAINT)
	m.lettering("03:40    СВЕЖАЯ ВЫПЕЧКА",Vector3(-2.27,1.872,-2.459),1.78,.084,IVORY,M.PAINT)
	for side in [-1.,1.]:
		var x:float=-2.27+side*1.019
		m.box(Vector3(x,1.872,-2.452),Vector3(.056,.056,.011),M.GOLD,M.METAL,Basis(Vector3.BACK,PI*.25))
	for j in 3:
		var y:=SHELF-.02+j*.5
		m.box(Vector3(-2.27,y,-2.456),Vector3(2.264,.058,.059),COPPER,M.METAL)
		m.box(Vector3(-2.27,y+.449,-2.506),Vector3(2.206,.019,.031),Color("ffbb6d"),M.LIGHT)
		# One transparent surface, three distinct panes.
		glass.face(Vector3(-3.39,y+.028,-2.431),Vector3(-1.15,y+.028,-2.431),Vector3(-1.15,y+.476,-2.489),Vector3(-3.39,y+.476,-2.489),IVORY,M.GLASS)
		# Baked croissants already sit directly on 260/760/1260 mm shelves.
		# Keep the timber contact and fold only the edges of the liners.
		for i in 5:
			var x:float=-3.10+i*.41
			for side in [-1.,1.]:
				m.box(Vector3(x,y+.029,-2.74+.126*side),Vector3(.382,.018,.013),Color("c7975f"),M.ASH)
		# One pull and one enamel ticket per opening, rather than fifteen
		# tessellated labels giving three different names to the same scan.
		m.box(Vector3(-2.27,y+.051,-2.421),Vector3(.471,.088,.017),M.JADE,M.PAINT)
		m.lettering("КРУАССАНЫ",Vector3(-2.27,y+.052,-2.411),.398,.049,IVORY,M.PAINT)
		for x in [-1.376,-1.55]:
			m.beam(Vector3(x,y+.099,-2.448),Vector3(x,y+.099,-2.385),.015,.013,COPPER)
		m.beam(Vector3(-1.376,y+.099,-2.385),Vector3(-1.55,y+.099,-2.385),.019,.018,COPPER)
	var skin:=StandardMaterial3D.new()
	skin.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color=Color(.64,.84,.87,.109)
	skin.roughness=.082
	skin.cull_mode=BaseMaterial3D.CULL_DISABLED
	M.place(self,glass.bake(),"PastryFronts",10.).material_override=skin
	case_light=OmniLight3D.new()
	add_child(case_light)
	case_light.position=Vector3(-2.235,1.252,-2.281)
	case_light.light_color=Color("ffbe83")
	case_light.light_energy=.64
	case_light.omni_range=1.85
	case_light.shadow_enabled=false
	# Fluted front, oval leaf inlay and foot rail below the till.
	for i in 35:
		var x:float=-3.142+i*.077
		m.jamb(Vector3(x,.491,1.517),Vector3(.048,.698,.041),Color("855332"),M.ASH)
	m.box(Vector3(-1.83,.941,1.537),Vector3(2.697,.037,.053),IVORY,11)
	m.beam(Vector3(-3.09,.167,1.614),Vector3(-.563,.167,1.614),.041,.042,COPPER)
	for x in [-3.072,-1.84,-.59]:
		m.beam(Vector3(x,.17,1.487),Vector3(x,.17,1.614),.04,.04,COPPER)
	for x in [-2.932,-1.27]:
		m.taper(Vector3(x,2.455,.978),.608,.009,.009,M.DARK,M.METAL)
		m.turn(Vector3(x,2.208,.978),[Vector2(.209,0),Vector2(.213,.019),Vector2(.186,.072),Vector2(.078,.207),Vector2(.039,.231),Vector2(.028,.263)],M.JADE,M.METAL,24)
		m.turn(Vector3(x,2.198,.978),[Vector2(.001,0),Vector2(.167,.022),Vector2(.195,.009)],Color("ffcc92"),M.LIGHT,24)
		m.turn(Vector3(x,2.202,.978),[Vector2(.217,0),Vector2(.216,.016)],COPPER,M.METAL,24)

func mug(m:M,at:Vector3,tone:Color):
	var first:=m.vertices.size()
	m.turn(at,[Vector2(.027,0),Vector2(.035,.012),Vector2(.043,.072),Vector2(.042,.078),Vector2(.038,.078),Vector2(.026,.011),Vector2(.001,.01)],tone,13,20)
	# Subtle foot and inner glaze occlusion on the existing rings only.
	for i in range(first,m.vertices.size()):
		var h:=m.vertices[i].y-at.y
		if h<.013:m.colors[i]=tone.darkened(.27 if h<.003 else .105)
	for i in 10:
		var a:=i*PI/10.
		var b:=a+PI/10.
		var grip:=at+Vector3(.034,.042,0)
		m.beam(grip+.024*Vector3(sin(a),cos(a),0),grip+.024*Vector3(sin(b),cos(b),0),.006,.007,tone,13)

func espresso(m:M):
	mug(m,CUP,IVORY)
	mug(m,CUP-Vector3(.234,0,0),M.JADE)
	for i in 3:
		mug(m,Vector3(-3.225+.154*i,1.442,3.127),IVORY)
	m.box(Vector3(-2.477,.476,3.17),Vector3(2.161,.925,.397),M.JADE,M.ASH)
	for i in 4:
		var x:float=-3.279+.535*i
		m.box(Vector3(x,.486,2.953),Vector3(.523,.769,.047),Color("5c4335"),M.ASH)
		m.box(Vector3(x,.731,2.904),Vector3(.123,.024,.052),COPPER,M.METAL)
	m.box(Vector3(-2.467,.926,2.892),Vector3(2.16,.027,.044),Color("ffcb8c"),M.LIGHT)
	m.box(SWITCH,Vector3(.046,.036,.012),M.GOLD,15)
	var foam:=M.new()
	foam.turn(Vector3.ZERO,[Vector2(.001,0),Vector2(.026,.0003),Vector2(.033,.001),Vector2(.038,.003)],Color("b87941"),M.PAINT,20)
	foam.turn(Vector3.ZERO,[Vector2(.001,.001),Vector2(.019,.001)],CAFE,M.PAINT,18)
	crema=M.place(self,foam.bake(),"Crema",7.)
	var jet:=M.new()
	jet.taper(Vector3.ZERO,1.,.0026,.004,CAFE,M.PAINT,8)
	pour=M.place(self,jet.bake(),"CoffeeStream",7.)
	var plume:=QuadMesh.new()
	plume.size=Vector2(.21,.294)
	plume.center_offset=Vector3.UP*.147
	var steam:=ShaderMaterial.new()
	steam.shader=preload("breath.gdshader")
	plume.material=steam
	rising=M.place(self,plume,"WarmCup",5.)
	rising.rotation.y=PI
	# A cold return on the inside of the sash. Recessed putty, transom
	# and stop are part of this lease, clear of the actual window opening.
	for x in [-3.459,-2.792,-2.688,-1.562]:
		m.box(Vector3(x,1.74,3.354),Vector3(.019,1.419,.038),Color("815941"),M.ASH)
	for y in [1.071,2.09,2.185,2.404]:
		m.box(Vector3(-2.5,y,3.36),Vector3(1.864,.016,.045),Color("815941"),M.ASH)
	m.box(Vector3(-1.634,1.68,3.347),Vector3(.048,.116,.018),COPPER,M.METAL)
	m.beam(Vector3(-1.634,1.705,3.35),Vector3(-1.634,1.705,3.286),.021,.022,COPPER)
	m.beam(Vector3(-1.634,1.705,3.286),Vector3(-1.747,1.705,3.286),.018,.019,COPPER)
	# Tapered milk pitcher next to the mill, behind the server's towel.
	var pitcher:=Vector3(-2.094,1.02,3.145)
	m.turn(pitcher,[Vector2(.057,0),Vector2(.066,.012),Vector2(.051,.142),Vector2(.048,.142),Vector2(.046,.018),Vector2(.001,.018)],IVORY,M.METAL,20)
	for i in 9:
		var a:=PI*i/9.
		var b:=PI*(i+1)/9.
		var grip:=pitcher+Vector3(-.053,.079,0)
		m.beam(grip+Vector3(-.042*sin(a),.047*cos(a),0),grip+Vector3(-.042*sin(b),.047*cos(b),0),.011,.014,COPPER)
	# Stack porcelain saucers on the bar where the barista can reach them.
	for i in 5:
		m.turn(Vector3(-2.375,1.02+i*.018,3.11),[Vector2(.042,0),Vector2(.082,.017),Vector2(.083,.024),Vector2(.001,.008)],IVORY,13,18)
	m.linen(Vector3(-1.848,0,0),.261,[Vector2(1.032,3.23),Vector2(1.039,2.891),Vector2(.96,2.832),Vector2(.684,2.824)],M.RUSSET)

func table(m:M):
	# Racks and tongs on the existing back counter, clear of the seating.
	for i in 3:
		var at:=Vector3(.956+.76*i,BACK_TOP+.0085,-2.347)
		m.box(at,Vector3(.508,.017,.317),M.DARK,M.ASH)
		for j in 4:
			m.box(at+Vector3(.046*j-.081,.014,.009),Vector3(.033,.012,.267),M.CREAM,M.ASH)
		m.turn(at+Vector3(.15,.0085,0),[Vector2(.052,0),Vector2(.054,.072),Vector2(.043,.074),Vector2(.037,.009)],IVORY,13,16)
		m.beam(at+Vector3(-.165,.031,.055),at+Vector3(.12,.031,.038),.018,.019,COPPER)
