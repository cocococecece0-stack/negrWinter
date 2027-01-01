extends RefCounted
const M=preload("millwork.gd")
const Rest=preload("repose.gd")
const Address=preload("addresses.gd")
const EXIT=Vector3(2.58,0,7.29)
const TABLE=Vector3(0,.80,0)
const TOP=TABLE.y+.052
# Local contact footprints of scanned Craft 06/30/39/51 at room scale.
const PLACE=[Vector4(.69,-.04,.112,.103),Vector4(.76,-.04,.054,.079),
	Vector4(.74,-.099,.081,.081),Vector4(.71,.02,.098,.098)]
const TEA_Z=.221
const WOOD=[Color("947b63"),Color("b7a28a"),Color("92694c"),Color("776050")]

static func on_table(region:int)->Vector3:
	var spot:Vector4=PLACE[region]
	return Vector3(spot.x,TOP,spot.y)
const DYES=[Color("486a68"),Color("47535c"),Color("668887"),Color("506177"),Color("785242"),Color("456260"),Color("775840"),Color("574953")]

static func furnish(s,id:String):
	# Reuse the room atlas, including a solid, usable seat. No second inventory.
	var desk:=Vector3(-1.996,0,3.244)
	# The west aisle keeps a full approach to the actual drawer/hinge.
	if id in ["panel","depot"]:
		var top:float=s.cabinet(2,Vector3(-2.127,0,3.614),PI*.5,.91)
		s.put(14 if id=="depot" else 4,Vector3(-2.12,top,3.67),PI*.5,.73)
	elif id in ["studio","bay"]:
		s.cabinet(19,Vector3(-2.183,0,3.793),PI*.5,.704)
	elif id in ["canal","workshop"]:
		s.cabinet(33,Vector3(6.95,0,5.382),-PI*.5,.895)
	else:
		s.cabinet(48,Vector3(-2.005,0,3.573),PI*.5,.816)
	match id:
		"panel","depot":
			s.chair(0,Vector3(-1.45,0,1.98),-.68,.95,.47)
			s.put(6,on_table(0),-.75,.85)
			if id=="panel":
				s.put(1,Vector3(1.474,0,3.72),PI,.856)
				s.put(5,Vector3(6.207,.931,6.963),.61,1.)
				s.put(15,Vector3(-2.37,1.27,1.12),PI*.5,.93)
				s.put(4,Vector3(-1.85,1.403,7.106),PI,.84)
			if id=="depot":
				s.put(13,Vector3(6.77,0,6.46),PI,.94,true)
				s.put(11,Vector3(5.43,.901,.0),.04,.96)
		"studio","bay":
			s.put(17,Vector3(1.474,0,3.72),PI,1.06)
			s.put(27,Vector3(.03,2.335,.06),0.,1.)
			s.put(24 if id=="studio" else 25,Vector3(3.68,0,.03),.25,.89,true)
			s.chair(16,Vector3(-1.37,0,1.92),-.79,.93,.43)
			s.put(30,on_table(1),-.37,.91)
			if id=="studio":
				s.put(21,Vector3(5.41,0,6.11),.1,.97,true)
				s.put(29,Vector3(6.99,.915,4.17),.2,.82)
			else:
				s.put(31,desk+Vector3(0,.513,-.63),1.39,.87)
				s.put(26,Vector3(7.11,0,4.64),-PI*.5,.86,true)
			s.put(18,Vector3(1.36,0,2.27),.09,.82,true)
			s.put(28,desk+Vector3(0,0,-.63),PI*.5,.93,true)
		"canal","workshop":
			s.chair(32,Vector3(-1.42,0,1.95),-.72,.85,.51)
			s.put(39,on_table(2),-.27,.75)
			var top:float=s.put(36,Rest.TEA,0.,.86,true)
			s.put(37,Rest.TEA+Vector3.UP*top,.045,.685)
			if id=="workshop":
				s.put(42,Vector3(5.26,0,6.68),PI,.97,true)
				s.put(45,Vector3(6.75,0,6.54),.15,.86,true)
				s.put(46,Vector3(5.262,.632,6.68),-.32,.81)
				s.put(44,Vector3(5.244,1.943,7.14),PI,.92)
			else:
				s.put(34,Vector3(-1.98,0,3.34),PI*.5,.84,true)
				s.put(38,Vector3(5.826,.765,6.988),PI,.76)
				s.put(40,Vector3(-1.979,.553,3.79),-.23,.907)
		"cell","attic":
			s.chair(55,Vector3(-1.33,0,1.96),.22,.84,.48)
			s.put(49,Vector3(5.67,0,6.91),PI,1.,true)
			s.bindery(Vector3.ZERO,1.)
			var shelves:=Transform3D(Basis(Vector3.UP,PI),Vector3(5.67,0,6.91))
			for j in s.volumes.size(): s.volumes[j]=shelves*s.volumes[j]
			s.put(51,on_table(3),.27,.91)
			s.put(63,Vector3(1.18,0,2.036),.02,.73,true)
			s.put(54,Vector3(6.97,0,.0),-PI*.5,.85,true)
			s.put(53,Vector3(4.979,.921,5.145),-.052,.85)
			s.put(56 if id=="cell" else 57,Vector3(1.184,.409,2.036),.236,.735)
			s.put(62 if id=="attic" else 61,Vector3(-1.987,1.929,3.677),1.07,.73)

static func build(r):
	var m:=M.new()
	var id:String=r.id
	var stone:bool=r.area==3
	var dye:Color=DYES[Address.BOOK.ROOMS.find(id)]
	var wall:=Color("9b907f") if stone else Color("dccfb7").lerp(dye,.21)
	var material:=M.STONE if stone else M.PAINT
	var floor_finish:=M.TILE if id in ["cell","depot"] else M.PARQUET
	# Shell datum is the kitchen table. 10 x 8 m net between the four linings.
	r.fixed(m,Vector3(2.5,-.099,3.35),Vector3(10.32,.198,8.32),WOOD[r.area],floor_finish)
	r.fixed(m,Vector3(2.5,1.65,7.43),Vector3(10.32,3.30,.16),wall,material)
	for x in [-2.58,7.58]:
		r.fixed(m,Vector3(x,1.65,3.35),Vector3(.16,3.3,8.),wall,material)
		m.box(Vector3(x+(.097 if x<0 else -.097),.106,3.35),Vector3(.05,.206,8.),M.DARK,M.ASH)
	# Solid sill, glass guard, lintel and two real openings onto the active city.
	var openings:=[[.50,4.64]]
	if id in ["studio","bay"]: openings.append([6.04,1.8])
	if r.area==2: openings=[[1.16,5.63]]
	if stone: openings=[[.83,4.88]]
	preload("finishes.gd").windows(r,m,openings[0][0],openings[0][1],dye)
	var x0:=-2.5
	for hole in openings:
		var center:float=hole[0]
		var width:float=hole[1]
		var left:=center-width*.5
		m.box(Vector3((x0+left)*.5,1.65,-.73),Vector3(left-x0,3.30,.16),wall,material)
		x0=left+width
		m.box(Vector3(center,.473,-.73),Vector3(width,.946,.16),wall,material)
		m.box(Vector3(center,3.055,-.73),Vector3(width,.49,.16),wall,material)
		m.box(Vector3(center,.955,-.49),Vector3(width+.16,.09,.58),M.CREAM if not stone else M.DARK,M.ASH)
		for y in [.988,2.385,2.81]:
			m.box(Vector3(center,y,-.661),Vector3(width,.056,.141),dye,M.METAL)
		var steps:=4 if width>2. else 2
		for j in steps+1:
			var x:=left+width*float(j)/steps
			m.jamb(Vector3(x,1.903,-.642),Vector3(.063,1.82,.143),M.DARK,M.ASH)
			m.box(Vector3(x,1.90,-.567),Vector3(.013,1.789,.019),M.GOLD,M.METAL)
			if j==steps or not stone: continue
			for side in [-1.,1.]:
				m.beam(Vector3(x+.61,2.76,-.591),Vector3(x+.61+side*.53,2.41,-.591),.046,.042,M.GOLD)
			var jewel=r.pane(Vector3(x+.608,2.59,-.614),Vector2(1.145,.332),0.,0.)
			jewel.set_shader_parameter("tint",[Color("855042"),Color("2c6880")][j%2])
			jewel.set_shader_parameter("vapour",.69)
		r.windows.append(r.pane(Vector3(center,1.875,-.716),Vector2(width,1.86),0.,.47 if r.area==0 else 0.))
	m.box(Vector3((7.5+x0)*.5,1.65,-.73),Vector3(7.5-x0,3.30,.16),wall,material)
	r.solid(Vector3(2.5,1.65,-.73),Vector3(10,3.3,.16))
	if stone:
		gable(r,m)
	else:
		r.fixed(m,Vector3(2.5,3.39,3.35),Vector3(10.32,.18,8.32),M.CREAM,M.PAINT)
		for z in [-.5,7.20]: m.box(Vector3(2.5,3.229,z),Vector3(10,.14,.14),dye,M.ASH)
	m.threshold(EXIT,PI,dye)
	M.sign_at(r,EXIT+Vector3(0,1.61,-.089),PI,"НА ЛЕСТНИЦУ")
	# The kitchen projection owns the cups and household actors. Respect its layout.
	r.finish.set_shader_parameter("place",PLACE[r.area])
	r.finish.set_shader_parameter("top",TOP)
	m.box(TABLE,Vector3(1.98,.104,.80),Color("a7754a"),M.ASH)
	for x in [-.87,.87]:
		for z in [-.31,.31]: m.box(Vector3(x,.398,z),Vector3(.084,.796,.084),M.DARK,M.ASH)
	r.solid(Vector3(0,TOP*.5,0),Vector3(1.97,TOP,.793))
	Rest.furnish(r,m,dye)
	m.bed(Vector3(-1.32,0,6.012),dye,r.area)
	r.solid(Vector3(-1.32,.407,6.012),Vector3(1.78,.814,2.15))
	if r.area==2:
		# A reading lantern fastened to the high post, out of the walking line.
		# Its real contact, light source, housing and post move together.
		r.LAMP=Rest.SETTLE+Vector3(.977,1.56,.343)
		var base:Vector3=r.LAMP-Vector3.UP*.625
		m.taper(base,.49,.025,.019,M.GOLD,M.METAL,12)
		m.turn(base,[Vector2(.047,0),Vector2(.061,.06),Vector2(.023,.096)],M.DARK,M.ASH,12)
		m.turn(base+Vector3.UP*.427,[Vector2(.044,0),Vector2(.138,.043),Vector2(.152,.264),Vector2(.119,.325),Vector2(.05,.337)],Color("ffbb78"),15,16)
		for y in [.447,.741]: m.taper(base+Vector3.UP*y,.024,.135,.135,M.DARK,M.ASH,16)
		for i in 8:
			var rib:=Vector3(cos(i*PI*.25),0,sin(i*PI*.25))
			m.beam(base+rib*.14+Vector3.UP*.47,base+rib*.152+Vector3.UP*.69,.01,.012,M.DARK,M.ASH)
		r.solid(base+Vector3.UP*.37,Vector3(.058,.74,.058))
		r.lounge=r.light(r.LAMP+Vector3(-.15,.06,-.23),3.31,1.11,Color("ffb575"))
	else:
		var x:float=r.LAMP.x
		m.taper(Vector3(x,0,3.92),.046,.23,.18,M.GOLD,M.METAL,20)
		m.taper(Vector3(x,.034,3.92),1.493,.024,.017,M.GOLD,M.METAL,12)
		m.turn(Vector3(x,1.46,3.92),[Vector2(.26,0),Vector2(.263,.036),Vector2(.168,.42),Vector2(.157,.42),Vector2(.246,.01)],M.CREAM,12)
		r.solid(Vector3(x,.87,3.92),Vector3(.226,1.74,.226))
		r.lounge=r.light(Vector3(3.12,1.59,3.68),3.35,1.19,Color("ffbc81"))
	r.sky_base=[.81,.92,.68,.39][r.area]
	r.sky_fill=r.light(Vector3(.5,2.57,-.04),4.74,r.sky_base,[Color("adcef6"),Color("b1d6ed"),Color("94d5d2"),Color("8b96cb")][r.area])
	r.light(Vector3(-1.929,1.751,6.031),2.845,.81,Color("ffbb89"))
	preload("keepsakes.gd").fit(r,m,dye)
	if id=="depot":
		garage(r,m)
		parked(r)
	elif not stone:
		preload("washroom.gd").build(r,m)
	if r.area==0:
		fridge(r,m)
		m.box(Vector3(-1.32,1.37,7.123),Vector3(1.962,.064,.386),M.DARK,M.ASH)
		for x in [-2.04,-.61]:
			m.beam(Vector3(x,1.11,7.326),Vector3(x,1.34,6.99),.026,.03,M.GOLD)
	if r.area==2 or stone:
		gramophone(r,m,stone)
		preload("night_rooms.gd").install(r,m)
	if id in ["studio","bay","panel"]:
		preload("galley.gd").install(r,m,dye)
	if r.area==2:
		for x in [-1.49,3.82]:
			for j in 6: m.box(Vector3(x+j*.061,1.83,-.45),Vector3(.036,1.75,.049),M.RUSSET,M.ASH)
		for j in 11:
			m.box(Vector3(-1.41+j*.51,2.59,-.56),Vector3(.023,.41,.026),M.GOLD,M.METAL)
		for x in [.54,.85]:
			m.turn(Vector3(x,TOP,TEA_Z),[Vector2(.038,0),Vector2(.039,.015),Vector2(.072,.064),Vector2(.071,.071),Vector2(.066,.071),Vector2(.031,.016)],M.CREAM,M.PAINT)
			m.taper(Vector3(x,TOP+.056,TEA_Z),.002,.058,.061,Color("864621"),M.GLASS,24)
	r.shell=M.place(r,m.bake(),"JoineryAndShell",0.)
	r.shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func gable(r,m:M):
	r.solid(Vector3(2.5,3.39,3.35),Vector3(10.35,.18,8.33))
	for sign_x in [-1.,1.]:
		var a:=Vector3(2.5+5.19*sign_x,3.14,3.35)
		var b:=Vector3(2.5,5.32,3.35)
		var angle:float=sign_x*.398
		m.box((a+b)*.5,Vector3(5.72,.147,8.32),M.DARK,M.ASH,Basis(Vector3.BACK,-angle))
		for z in [-.44,1.51,3.48,5.3,7.13]:
			m.beam(Vector3(a.x,3.017,z),Vector3(2.5,5.14,z),.19,.22,Color("795035"),M.ASH)
		for z in [-.73,7.42]:
			for j in 20:
				var h:=1.98*(1.-j/20.)
				m.box(Vector3(2.5+sign_x*(.125+j*.25),3.298+h*.5,z),Vector3(.26,h,.159),Color("9b907f"),M.STONE)
		for i in 6:
			m.box(Vector3(2.5+4.94*sign_x,.26+.47*i,3.35),Vector3(.044,.022,7.95),M.DARK,M.STONE)
	for z in [1.51,5.3]:
		m.beam(Vector3(-2.5,3.028,z),Vector3(7.5,3.028,z),.145,.132,Color("825538"),M.ASH)
	if r.id=="cell":
		r.fixed(m,Vector3(7.16,.65,3.61),Vector3(.68,1.31,1.52),M.DARK,M.STONE)
		for x in [6.94,7.25]:
			for j in 4: m.taper(Vector3(x,1.32,3.15+.25*j),.12+j*.041,.043,.042,M.CREAM,M.PAINT,12)

static func fridge(r,m:M):
	var at:=Vector3(.754,0,6.842)
	r.fixed(m,at+Vector3.UP*.932,Vector3(.884,1.863,.81),Color("cbc7ad"),M.METAL)
	for row in [[.28,.462],[1.18,1.238]]:
		m.box(at+Vector3(0,row[0],-.418),Vector3(.864,row[1],.047),M.CREAM,M.PAINT)
		m.box(at+Vector3(.34,row[0],-.49),Vector3(.028,.285,.061),M.GOLD,M.METAL)
	for x in [-.13,.13]:
		m.taper(at+Vector3(x,1.642,-.468),.049,.027,.027,M.RUSSET,M.PAINT,16)

static func garage(r,m:M):
	m.box(Vector3(5.68,.004,3.69),Vector3(3.12,.008,5.48),Color("6e7473"),M.TILE)
	for x in [4.163,7.197]:
		m.box(Vector3(x,.011,3.69),Vector3(.085,.008,5.52),M.CREAM,M.PAINT)
		m.box(Vector3(x,1.58,-.546),Vector3(.14,3.17,.17),M.IRON,M.METAL)
	for i in 12: m.box(Vector3(5.67,.137+i*.26,-.598),Vector3(2.956,.249,.071),M.JADE,M.METAL)
	r.fixed(m,Vector3(5.62,.449,.03),Vector3(2.85,.897,.68),M.DARK,M.ASH)
	for i in 9:
		var x:=4.55+i*.29
		m.beam(Vector3(x,1.14,-.418),Vector3(x,1.49,-.418),.041,.052,M.GOLD)
		for s in [-1.,1.]: m.beam(Vector3(x,1.46,-.42),Vector3(x+.055*s,1.57,-.42),.034,.049,M.GOLD)
	m.box(Vector3(3.9,1.11,-.576),Vector3(.18,.227,.14),M.IRON,M.METAL)
	m.box(Vector3(3.9,1.11,-.487),Vector3(.111,.131,.057),M.RUSSET,M.PAINT)
	for z in [1.46,3.68,5.92]:
		m.box(Vector3(5.68,3.211,z),Vector3(1.97,.123,.198),M.IRON,M.METAL)
		m.box(Vector3(5.68,3.133,z),Vector3(1.74,.049,.15),M.CREAM,M.PAINT)
	r.work_point=Vector3(4.587,1.024,.32)
	m.box(Vector3(4.587,.964,.276),Vector3(.184,.134,.152),M.IRON,M.METAL)
	m.box(r.work_point,Vector3(.072,.033,.065),M.RUSSET,14)
	m.box(Vector3(5.674,1.846,-.42),Vector3(2.181,.068,.197),M.IRON,M.METAL)
	m.box(Vector3(5.674,1.807,-.36),Vector3(2.08,.02,.058),M.CREAM,14)
	r.task_light=r.light(Vector3(5.521,1.681,.222),2.44,1.23,Color("ffe3bf"))
	r.task_light.hide()
	r.bay_light=r.light(Vector3(4.33,2.86,2.74),4.7,1.47,Color("cedeed"))

static func gramophone(r,m:M,radio:bool):
	var origin:=Vector3(4.57,.92,5.13)
	r.fixed(m,origin-Vector3.UP*.46,Vector3(1.26,.92,.554),M.DARK,M.ASH)
	if radio:
		m.jamb(origin+Vector3(0,.236,0),Vector3(.67,.44,.34),M.RUSSET,M.ASH)
		for i in 19: m.box(origin+Vector3(-.27+i*.016,.235,.179),Vector3(.007,.29,.027),M.GOLD,M.METAL)
		for y in [.14,.27]: m.box(origin+Vector3(.177,y,.183),Vector3(.175,.056,.023),M.CREAM,M.PAINT)
	else:
		m.box(origin+Vector3(0,.06,0),Vector3(.77,.12,.5),M.RUSSET,M.ASH)
		m.taper(origin+Vector3(0,.12,0),.031,.187,.19,M.IRON,M.METAL,40)
		m.taper(origin+Vector3(0,.151,0),.011,.174,.174,Color("282434"),M.GLASS,48)
		m.taper(origin+Vector3(0,.162,0),.004,.056,.056,M.RUSSET,M.PAINT,24)
		m.beam(origin+Vector3(.261,.201,-.167),origin+Vector3(.11,.182,.04),.018,.019,M.GOLD)
		m.box(origin+Vector3(.112,.18,.04),Vector3(.036,.026,.058),M.CREAM,M.PAINT)

# Borrow only the authored service mesh. A parked job has no AI, driver,
# traffic callbacks, engine loop or garage ledger row. See assets/transport/README.md.
static func parked(r):
	var tier:="mobile" if preload("res://native/morozov_visual_profile.gd").mobile() else "pc"
	var instance:Node=load("res://assets/transport/service_%s.glb"%tier).instantiate()
	var body:=instance as MeshInstance3D
	if not body: body=instance.find_children("*","MeshInstance3D",true,false)[0]
	var van:=M.place(r,body.mesh,"OvernightService",0.)
	instance.free()
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://native/transport/service.gdshader")
	finish.set_shader_parameter("panel",load("res://assets/transport/service.png"))
	finish.set_shader_parameter("grain",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	finish.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	finish.set_shader_parameter("paint",Color("437066"))
	finish.set_shader_parameter("snow",.08)
	van.material_override=finish
	var box:=van.mesh.get_aabb()
	var center:=Vector3(5.717,box.size.y*.5+.011,3.407)
	van.position=center-box.get_center()
	r.solid(center,box.size-Vector3(.064,.002,.03))
	var plane:=PlaneMesh.new()
	plane.size=Vector2(box.size.x+.49,box.size.z+.32)
	var contact:=ShaderMaterial.new()
	contact.shader=preload("res://native/aurelia_art/contact.gdshader")
	plane.material=contact
	M.place(r,plane,"InspectionPad",0.).position=Vector3(center.x,.026,center.z)
