extends RefCounted
## Clear faces x=4.5..7.5, z=-.65..3.35. Door slides into a separate pocket.
const M=preload("millwork.gd")
const DOOR=Vector3(4.424,1.134,1.578)
const MIXER=Vector3(6.233,1.117,2.978)
const SWITCH=Vector3(4.33,1.253,2.52)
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
	m.jamb(Vector3(6.168,.921,3.01),Vector3(1.94,.083,.66),M.CREAM,M.STONE)
	m.turn(Vector3(6.18,.962,2.952),[Vector2(.126,0),Vector2(.224,.102),Vector2(.245,.162),Vector2(.226,.17),Vector2(.188,.101),Vector2(.049,.025)],Color("dfded1"),M.PAINT,32)
	var water:=M.new()
	water.taper(Vector3(6.184,.991,3.004),.185,.013,.009,Color("88bfd5"),M.GLASS,12)
	r.running=M.place(r,water.bake(),"BasinFlow",9.)
	r.running.hide()
	m.taper(Vector3(6.18,.977,2.952),.016,.053,.053,STEEL,M.METAL)
	m.taper(Vector3(6.18,.958,3.241),.216,.033,.031,STEEL,M.METAL,16)
	for i in 14:
		var a:=PI*i/14.
		var b:=PI*(i+1)/14.
		var p:=Vector3(6.18,1.173,3.124)
		m.beam(p+.117*Vector3(0,sin(a),cos(a)),p+.117*Vector3(0,sin(b),cos(b)),.024,.029,STEEL)
	m.beam(Vector3(6.21,1.12,3.228),Vector3(6.312,1.148,3.114),.021,.026,M.GOLD)
	m.turn(Vector3(5.539,.965,2.975),[Vector2(.048,0),Vector2(.061,.118),Vector2(.051,.119),Vector2(.037,.02)],M.JADE,M.PAINT)
	for sign_x in [-1.,1.]:
		var v:=Vector3(5.54+sign_x*.071,1.218,2.97)
		m.beam(Vector3(5.54,.99,2.97),v,.011,.017,M.RUSSET if sign_x>0 else M.GOLD,M.PAINT)
		m.box(v,Vector3(.02,.052,.03),M.CREAM,M.CLOTH)
	m.box(Vector3(6.18,1.764,3.305),Vector3(1.55,1.019,.074),M.GOLD,M.METAL)
	m.box(Vector3(6.18,1.764,3.255),Vector3(1.488,.959,.042),Color("91a2a0"),M.GLASS)
	r.mirror=r.pane(Vector3(6.18,1.764,3.222),Vector2(1.48,.95),PI,0.)
	r.mirror.set_shader_parameter("wet",0.)
	m.beam(Vector3(7.29,1.39,1.073),Vector3(7.29,1.39,2.07),.028,.028,M.GOLD)
	m.pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(7.29,1.39,1.892))
	m.linen(Vector3.ZERO,.49,[Vector2(-.412,-.054),Vector2(.03,-.035),Vector2(.043,.031),Vector2(-.62,.046)],M.JADE)
	m.pose=Transform3D.IDENTITY
	# Glass screen is sealed; a full metre remains clear in front of the shower.
	r.solid(Vector3(6.215,1.12,.061),Vector3(.054,2.24,1.417))
	r.pane(Vector3(6.215,1.12,.061),Vector2(1.417,2.24),-PI*.5,0.).set_shader_parameter("wet",.47)
	for z in [-.604,.768]: m.taper(Vector3(6.215,0,z),2.26,.021,.021,STEEL,M.METAL)
	m.taper(Vector3(7.362,.924,-.025),1.25,.024,.024,STEEL,M.METAL)
	m.beam(Vector3(7.362,2.17,-.025),Vector3(6.921,2.17,-.025),.045,.048,STEEL)
	m.taper(Vector3(6.921,2.132,-.025),.04,.17,.107,STEEL,M.METAL,24)
	for i in 12: m.box(Vector3(7.062,.023,-.317+i*.031),Vector3(.39,.007,.012),M.IRON,M.METAL)
