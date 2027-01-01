extends RefCounted
## Clear faces x=4.5..7.5, z=-.65..3.35. Door slides into a separate pocket.
const M=preload("millwork.gd")
const DOOR=Vector3(4.424,1.134,1.578)
const MIXER=Vector3(6.233,1.117,2.978)
const SWITCH=Vector3(4.33,1.253,2.52)
const SHOWER=Vector3(7.295,1.044,.308)
const STONE=Color("968e80")
const STEEL=Color("bbc1bd")

static func build(r,m:M):
	r.fixed(m,Vector3(6,1.65,3.43),Vector3(3.27,3.3,.16),STONE,M.STONE)
	# Split the facing around the leaf. The front stop leaves an exposed pull.
	for side in [-1.,1.]:
		r.fixed(m,Vector3(4.424+side*.068,1.65,.135),Vector3(.028,3.30,1.57),STONE,M.STONE)
	r.fixed(m,Vector3(4.43,1.65,2.788),Vector3(.14,3.30,1.124),STONE,M.STONE)
	r.fixed(m,Vector3(4.43,2.782,1.57),Vector3(.14,1.036,1.31),STONE,M.STONE)
	m.box(Vector3(6,.008,1.35),Vector3(3,.016,4),Color("a39c8d"),M.TILE)
	m.box(Vector3(4.445,2.27,1.04),Vector3(.224,.086,2.92),M.GOLD,M.METAL)
	for z in [.924,2.223]: m.jamb(Vector3(4.427,1.132,z),Vector3(.18,2.264,.043),M.DARK,M.ASH)
	m.box(SWITCH,Vector3(.061,.185,.13),M.CREAM,M.PAINT)
	m.box(SWITCH-Vector3.RIGHT*.034,Vector3(.029,.105,.06),M.JADE,M.PAINT)
	r.bath=r.light(Vector3(5.98,2.68,1.89),3.15,1.15,Color("ffdfb4"))
	r.door=AnimatableBody3D.new()
	r.door.name="BathSlider"
	r.door.sync_to_physics=false
	r.door.collision_mask=0
	r.add_child(r.door)
	r.solid(Vector3.ZERO,Vector3(.06,2.261,1.33),r.door)
	var leaf:=M.new()
	leaf.box(Vector3.ZERO,Vector3(.058,2.252,1.33),M.JADE,M.ASH)
	for sign_x in [-1.,1.]:
		for i in 14: leaf.box(Vector3(sign_x*.032,0,i*.092-.60),Vector3(.014,2.08,.028),Color("52736c"),M.ASH)
		leaf.box(Vector3(sign_x*.051,.037,.567),Vector3(.023,.274,.084),M.GOLD,M.METAL)
	M.place(r.door,leaf.bake(),"ReededOak",0.)
	r.door.position=DOOR
	# Basin, trap, swan-neck spout and two colour-coded brushes.
	r.fixed(m,Vector3(6.168,.492,3.018),Vector3(1.85,.79,.628),M.DARK,M.ASH)
	m.box(Vector3(6.168,.921,3.01),Vector3(1.94,.083,.66),M.CREAM,11)
	m.turn(Vector3(6.18,.962,2.952),[Vector2(.126,0),Vector2(.224,.102),Vector2(.245,.162),Vector2(.226,.17),Vector2(.188,.101),Vector2(.049,.025)],Color("dfded1"),M.PAINT,32)
	# Recessed waste and a return on the lip. A single surface follows the bowl.
	m.turn(Vector3(6.18,.962,2.952),[Vector2(.049,.025),Vector2(.033,.019),Vector2(.016,.019)],M.IRON,M.METAL,24)
	var wet:=M.new()
	wet.turn(Vector3(6.18,.964,2.952),[Vector2(.224,.17),Vector2(.186,.101),Vector2(.048,.025),Vector2(.001,.025)],M.CREAM,1,24)
	var water:=M.new()
	water.turn(Vector3(6.18,.995,3.007),[Vector2(.013,0),Vector2(.006,.011),Vector2(.007,.073),Vector2(.009,.173)],M.CREAM,0,12)
	water.turn(Vector3(6.18,.996,3.007),[Vector2(.001,0),Vector2(.025,.002),Vector2(.041,.005)],M.CREAM,3,20)
	r.flow=water_finish(Vector3(6.18,.994,3.007))
	r.running=surface(r,water,r.flow,"BasinFlow")
	r.running.hide()
	r.film=surface(r,wet,r.flow,"BasinFilm")
	r.film.hide()
	m.taper(Vector3(6.18,.977,2.952),.016,.053,.053,STEEL,M.METAL)
	m.taper(Vector3(6.18,.958,3.241),.216,.033,.031,STEEL,M.METAL,16)
	for i in 14:
		var a:=PI*i/14.
		var b:=PI*(i+1)/14.
		var p:=Vector3(6.18,1.173,3.124)
		m.beam(p+.117*Vector3(0,sin(a),cos(a)),p+.117*Vector3(0,sin(b),cos(b)),.024,.029,STEEL)
	m.taper(Vector3(6.18,1.164,3.007),.025,.015,.015,STEEL,M.METAL,16)
	var handle:=M.new()
	handle.beam(Vector3.ZERO,Vector3(.102,.028,-.114),.023,.028,M.GOLD)
	handle.taper(Vector3(.102,.014,-.114),.034,.019,.019,M.RUSSET,M.PAINT,12)
	r.lever=M.place(r,handle.bake(),"MixerLever",9.)
	r.lever.position=Vector3(6.206,1.12,3.228)
	m.turn(Vector3(5.539,.965,2.975),[Vector2(.048,0),Vector2(.061,.118),Vector2(.051,.119),Vector2(.037,.02)],M.JADE,M.PAINT)
	for sign_x in [-1.,1.]:
		var v:=Vector3(5.54+sign_x*.071,1.218,2.97)
		m.beam(Vector3(5.54,.99,2.97),v,.011,.017,M.RUSSET if sign_x>0 else M.GOLD,M.PAINT)
		m.box(v,Vector3(.02,.052,.03),M.CREAM,M.CLOTH)
	m.box(Vector3(6.18,1.764,3.305),Vector3(1.55,1.019,.074),M.GOLD,M.METAL)
	m.box(Vector3(6.18,1.764,3.255),Vector3(1.488,.959,.042),Color("91a2a0"),M.GLASS)
	r.mirror=r.pane(Vector3(6.18,1.764,3.222),Vector2(1.48,.95),PI,0.)
	r.mirror.shader=preload("silver.gdshader")
	r.mirror.set_shader_parameter("tile",load("res://assets/streets/marble_01_diff_1k.jpg"))
	r.mirror.set_shader_parameter("bay_window",r.area==1)
	var lamps:=M.new()
	for x in [5.407,6.953]:
		lamps.box(Vector3(x,1.764,3.218),Vector3(.022,.979,.021),Color("ffebcd"),M.LIGHT)
	for x in [5.506,5.947,6.389,6.831]:
		m.box(Vector3(x,.475,2.691),Vector3(.425,.687,.033),M.JADE,M.ASH)
		m.box(Vector3(x,.744,2.658),Vector3(.153,.023,.033),M.GOLD,M.METAL)
	for x in [5.15,6.48]:
		lamps.box(Vector3(x,3.275,1.3),Vector3(.06,.043,3.42),M.CREAM,M.LIGHT)
	r.strip=M.place(r,lamps.bake(),"RecessedLighting",0.)
	r.strip.hide()
	m.turn(Vector3(6.837,.964,2.925),[Vector2(.045,0),Vector2(.047,.128),Vector2(.031,.151),Vector2(.012,.152)],M.RUSSET,M.PAINT,20)
	m.taper(Vector3(6.837,1.116,2.925),.044,.012,.012,STEEL,M.METAL)
	m.box(Vector3(6.819,1.158,2.925),Vector3(.076,.014,.019),STEEL,M.METAL)
	for j in 3:
		m.cushion(Vector3(5.84,1.012+.086*j,3.10),Vector3(.243,.089,.238),M.CREAM if j!=1 else M.JADE)
	m.beam(Vector3(7.29,1.39,1.073),Vector3(7.29,1.39,2.07),.028,.028,M.GOLD)
	m.pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(7.29,1.39,1.892))
	m.linen(Vector3.ZERO,.49,[Vector2(-.412,-.054),Vector2(.03,-.035),Vector2(.043,.031),Vector2(-.62,.046)],M.JADE)
	m.pose=Transform3D.IDENTITY
	# Glass screen is sealed; a full metre remains clear in front of the shower.
	r.solid(Vector3(6.215,1.12,.061),Vector3(.054,2.24,1.417))
	r.screen=r.pane(Vector3(6.215,1.12,.061),Vector2(1.417,2.24),-PI*.5,0.)
	for z in [-.604,.768]: m.taper(Vector3(6.215,0,z),2.26,.021,.021,STEEL,M.METAL)
	m.taper(Vector3(7.362,.924,-.025),1.25,.024,.024,STEEL,M.METAL)
	m.beam(Vector3(7.362,2.17,-.025),Vector3(6.921,2.17,-.025),.045,.048,STEEL)
	m.taper(Vector3(6.921,2.132,-.025),.04,.17,.107,STEEL,M.METAL,24)
	for i in 12: m.box(Vector3(7.062,.023,-.317+i*.031),Vector3(.39,.007,.012),M.IRON,M.METAL)
	m.beam(SHOWER,SHOWER+Vector3(.12,0,0),.057,.053,STEEL)
	m.beam(SHOWER,SHOWER+Vector3(0,.09,.031),.031,.035,M.GOLD)
	m.beam(Vector3(7.362,1.044,-.025),SHOWER+Vector3(.067,0,0),.031,.032,STEEL)
	var spray:=M.new()
	# Two annular rows of jets, no emitter or physics bodies.
	for ring in [10,16]:
		for i in ring:
			var axis:=Vector3(cos(TAU*i/ring),0,sin(TAU*i/ring))
			var nozzle:Vector3=Vector3(6.921,2.132,-.025)+axis*ring*.008
			m.taper(nozzle-Vector3.UP*.008,.01,.005,.007,M.IRON,M.METAL)
			spray.beam(nozzle,nozzle-Vector3.UP*2.11+axis*ring*.01,.003,.003,M.CREAM,0)
	spray.box(Vector3(6.921,.018,-.025),Vector3(1.12,.002,1.12),M.CREAM,2)
	r.rain_finish=water_finish(Vector3(6.921,.022,-.025))
	r.spray=surface(r,spray,r.rain_finish,"RainHead")
	r.spray.hide()

static func water_finish(hit:Vector3)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("water.gdshader")
	mat.set_shader_parameter("strike",hit)
	return mat

static func surface(r,m:M,mat:ShaderMaterial,label:String)->MeshInstance3D:
	var piece:=M.place(r,m.bake(),label,0.)
	piece.material_override=mat
	return piece

static func update(r,dt:float):
	var tap:=float(r.on(3))
	var shower:=float(r.on(7))
	var humidity:=maxf(.65*tap,shower)
	var level:=float(r.bath.visible)
	if r.strip.visible!=r.bath.visible or dt==0.:
		r.strip.visible=r.bath.visible
		r.mirror.set_shader_parameter("circuit",level)
	if r.running.visible!=r.on(3) or dt==0.:
		r.running.visible=r.on(3)
		r.flow.set_shader_parameter("flow",tap)
		r.lever.rotation.z=tap*.64
	if dt==0. or r.spray_on!=shower:
		r.spray_on=shower
		r.rain_finish.set_shader_parameter("flow",shower)
	if r.fog!=humidity or dt==0.:
		r.fog=move_toward(r.fog,humidity,dt*(.27 if humidity>0. else .095)) if dt else humidity
		r.mirror.set_shader_parameter("vapour",r.fog)
	if r.damp!=tap or dt==0.:
		r.damp=move_toward(r.damp,tap,dt*(1.7 if tap else .056)) if dt else tap
		r.flow.set_shader_parameter("film",r.damp)
		r.film.visible=r.damp>0.
	if r.tray!=shower or dt==0.:
		r.tray=move_toward(r.tray,shower,dt*(.86 if shower else .044)) if dt else shower
		r.rain_finish.set_shader_parameter("film",r.tray)
		r.screen.set_shader_parameter("wet",r.tray)
		r.spray.visible=r.tray>0.
