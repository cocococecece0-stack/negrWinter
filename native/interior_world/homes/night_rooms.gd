extends RefCounted
## One batched fit per address. The memory board itself is still owned by
## KitchenMemories. Nothing here creates a card, label, anchor or story key.
const M=preload("millwork.gd")
const BRONZE=Color("ad7946")
const TIMBER=Color("68392b")
const FIRE=Color("f7b767")

static func install(r,m:M):
	if r.area==2:
		canal(r,m)
	else:
		vault(r,m)

static func ribs(m:M,at:Vector3,radius:float,y:float):
	# Two ogee halves with narrow brass inlays.
	for side in [-1.,1.]:
		var last:Vector3=at+Vector3.RIGHT*radius*side
		for i in range(1,10):
			var t:=i/9.
			var p:=at+Vector3(side*radius*(1.-t*t),y*(t+.106*sin(t*TAU)),0)
			m.beam(last,p,.051,.046,M.DARK,M.ASH)
			m.beam(last+Vector3.BACK*.029,p+Vector3.BACK*.029,.012,.012,BRONZE)
			last=p

static func vault(r,m:M):
	var attic:bool=r.id=="attic"
	for column in [0.,1.,2.,3.]:
		var above:=Vector3(-1.0+column*1.22,2.414,-.535)
		ribs(m,above,.56,.382)
		for side in [-1.,1.]:
			m.beam(above+Vector3(side*.22,.036,0),above+Vector3(0,.184,0),.015,.019,BRONZE)
			m.beam(above+Vector3(side*.22,.036,0),above+Vector3(0,-.102,0),.015,.019,BRONZE)
	# Wall plates at the beam pockets with pegged braces.
	for x in [-2.408,7.408]:
		for z in [1.51,5.3]:
			if x>0. and attic: continue
			var post:=Vector3(x,2.32,z)
			m.box(post+Vector3.UP*.264,Vector3(.158,.915,.147),M.DARK,M.ASH)
			m.beam(post,post+Vector3(.766 if x<0 else -.766,.651,0),.128,.121,TIMBER,M.ASH)
			for y in [-.217,.214]:
				m.box(post+Vector3.UP*y,Vector3(.175,.072,.161),M.IRON,M.METAL)
	# Worn reading alcove, edge-gilded breviary volumes and a candle well.
	var old:=m.pose
	m.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-1.32,0,7.289))
	var h:=2.18 if attic else 1.9
	for side in [-1.,1.]:
		m.box(Vector3(.967*side,h*.5,.06),Vector3(.105,h,.154),M.DARK,M.ASH)
		m.turn(Vector3(.961*side,h-.074,.068),[Vector2(.067,0),Vector2(.087,.071),Vector2(.054,.099),Vector2(.013,.214)],BRONZE,M.METAL,12)
	m.box(Vector3(0,h,.095),Vector3(2.04,.105,.23),TIMBER,M.ASH)
	ribs(m,Vector3(0,1.374,.147),.869,h-1.405)
	if attic:
		m.linen(Vector3(-.327,0,0),.654,[Vector2(1.544,.087),Vector2(2.155,.085),Vector2(2.22,.231),Vector2(1.477,.241)],Color("6a3034"))
	else:
		m.box(Vector3(0,1.343,.194),Vector3(1.84,.053,.364),M.DARK,M.ASH)
		for j in 8:
			var ht:=.174+.079*absf(cos(j))
			m.box(Vector3(-.371+.103*j,1.37+ht*.5,.182),Vector3(.096,ht,.238),TIMBER if j%3 else M.JADE,M.CLOTH)
			m.box(Vector3(-.371+.103*j,1.416,.305),Vector3(.093,.014,.018),M.GOLD,M.METAL)
	m.pose=old
	# High transom and restrained blue inlay below the actual clerestory.
	for i in 3:
		var base:=Vector3(1.44+.936*i,3.478,-.612)
		ribs(m,base,.417,.66 if i!=1 else .934)
		m.box(base+Vector3.UP*.159,Vector3(.329,.329,.026),Color("416282") if i!=1 else Color("a95035"),M.GLASS,Basis(Vector3.BACK,.785))
	if not attic:
		r.work_point=Vector3(6.826,1.443,3.733)
		m.turn(Vector3(6.827,1.306,3.733),[Vector2(.116,0),Vector2(.082,.046),Vector2(.047,.119),Vector2(.022,.148)],BRONZE,M.METAL)
		for x in [6.94,7.25]:
			for j in 4:
				m.turn(Vector3(x,1.439+.041*j,3.15+.25*j),[Vector2(.006,0),Vector2(.021,.025),Vector2(.002,.082)],FIRE,14,9)
		r.task_light=r.light(Vector3(6.65,1.65,3.567),2.78,1.18,FIRE)
		r.task_light.hide()
	else:
		# The lamp is fixed to the rail, never to an anchor card.
		r.work_point=Vector3(7.223,1.36,.98)
		m.beam(Vector3(7.486,1.36,.98),r.work_point,.052,.064,BRONZE)
		m.turn(r.work_point-Vector3.UP*.068,[Vector2(.054,0),Vector2(.069,.056),Vector2(.037,.13)],M.CREAM,13)
		r.task_light=r.light(Vector3(6.893,2.375,2.26),2.56,.98,FIRE)
		r.task_light.hide()

static func archive(board:Node3D,finish:ShaderMaterial):
	# The board already publishes the occupied cards in sorted order. Read
	# only their count, never create a pin or a second copy of its caption.
	var filled:int=board.actual_ids.size()
	if board.get_meta(&"finished_slots",-1)!=filled:
		board.set_meta(&"finished_slots",filled)
		finish.set_shader_parameter("seals",filled)
	if board.has_node("ArchivistJoinery"): return
	var m:=M.new()
	for side in [-1.,1.]:
		var x:float=side*1.17
		m.turn(Vector3(x,-.812,.04),[Vector2(.071,0),Vector2(.068,.076),Vector2(.038,.1),Vector2(.038,1.463),Vector2(.076,1.522),Vector2(.059,1.59)],TIMBER,M.ASH,12)
		for h in [-.645,.513]:
			m.turn(Vector3(x,h,.04),[Vector2(.051,0),Vector2(.06,.026),Vector2(.047,.059)],BRONZE,M.METAL,12)
	m.box(Vector3(0,-.798,.092),Vector3(2.607,.079,.353),M.DARK,M.ASH)
	m.box(Vector3(0,.805,.102),Vector3(2.593,.071,.294),TIMBER,M.ASH)
	m.box(Vector3(0,.744,.233),Vector3(2.13,.026,.024),FIRE,14)
	for i in board.cards.size():
		var at:Vector3=board.cards[i].position
		# Six brass wells set into the upper margins, forward of the paper
		# and outside the text box. Only occupied wells show sealing wax.
		m.pose=Transform3D(Basis(Vector3.RIGHT,PI*.5),at+Vector3(.183,.163,-.031))
		m.turn(Vector3.ZERO,[Vector2(.041,0),Vector2(.039,.012),Vector2(.032,.012)],BRONZE,M.METAL,12)
		m.turn(Vector3.ZERO,[Vector2(.033,.01),Vector2(.024,.014),Vector2(.001,.014)],M.RUSSET,16+i,12)
		m.pose=Transform3D.IDENTITY
		for side in [-1.,1.]:
			for horizontal in [-1.,1.]:
				var p:Vector3=at+Vector3(horizontal*.246,.024+side*.181,-.013)
				m.beam(p,p-Vector3.RIGHT*.071*horizontal,.014,.009,BRONZE)
				m.beam(p,p-Vector3.UP*.064*side,.014,.009,BRONZE)
	# One material and one surface, including the six seals.
	M.place(board,m.bake(),"ArchivistJoinery",14.).material_override=finish

static func canal(r,m:M):
	var studio:bool=r.id=="workshop"
	var old:=m.pose
	# Two tiers of lintel and a pier of open fretwork frame a view right
	# through the room. The screen stops at the headboard, outside the aisle.
	for y in [2.998,3.112]:
		m.box(Vector3(1.16,y,-.352),Vector3(6.21,.087,.146),TIMBER,M.ASH)
	for x in [-1.611,3.802]:
		var drop:=.21 if studio else .0
		var base:=Vector3(x,2.146-drop,-.106)
		m.taper(base+Vector3.UP*.583,.306+drop,.009,.01,M.DARK,M.METAL)
		m.turn(base,[Vector2(.088,0),Vector2(.173,.096),Vector2(.20,.253),Vector2(.185,.422),Vector2(.094,.539)],Color("df834d") if studio else FIRE,3,24)
		for j in 8:
			var a:=TAU*j/8.
			var axis:=Vector3(cos(a),0,sin(a))
			m.beam(base+axis*.095,base+axis*.206+Vector3.UP*.26,.009,.011,TIMBER,M.ASH)
			m.beam(base+axis*.206+Vector3.UP*.26,base+axis*.094+Vector3.UP*.531,.009,.011,TIMBER,M.ASH)
		for y in [-.041,.531]: m.taper(base+Vector3.UP*y,.063,.112,.112,BRONZE,M.METAL,16)
		m.taper(base-Vector3.UP*.237,.206,.026,.011,M.RUSSET,M.CLOTH)
	m.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-1.32,0,7.26))
	for x in [-.93,0.,.93]:
		m.box(Vector3(x,1.667,0),Vector3(.063,3.143,.081),M.DARK,M.ASH)
	for y in [1.259,2.618,3.02]:
		m.box(Vector3(0,y,0),Vector3(1.922,.063,.099),M.DARK,M.ASH)
	for j in 7:
		var x:float=(j-3)*.255
		m.box(Vector3(x,1.967,0),Vector3(.027,1.327,.051),TIMBER,M.ASH)
		for y in [1.61,2.273]:
			m.box(Vector3(x,y,.024),Vector3(.159,.159,.021),BRONZE,M.METAL,Basis(Vector3.BACK,.785))
			m.box(Vector3(x,y,.041),Vector3(.128,.128,.018),M.JADE,M.ASH,Basis(Vector3.BACK,.785))
	m.pose=old
	# The console is clear of both record player and cabinet swing.
	if not studio:
		r.fixed(m,Vector3(5.825,.383,6.992),Vector3(2.128,.765,.518),TIMBER,M.ASH)
		for i in 3:
			m.box(Vector3(5.16+i*.66,.44,6.706),Vector3(.637,.53,.038),M.RUSSET,M.ASH)
			m.box(Vector3(5.16+i*.66,.48,6.673),Vector3(.074,.066,.035),BRONZE,M.METAL)
	else:
		m.box(Vector3(5.425,1.382,7.228),Vector3(2.1,.083,.217),TIMBER,M.ASH)
		for j in 7:
			var x:float=4.622+j*.264
			m.beam(Vector3(x,1.349,7.144),Vector3(x+.07*cos(j),.922+.121*sin(j),7.144),.022,.02,BRONZE)
			m.box(Vector3(x+.07*cos(j),.874+.121*sin(j),7.144),Vector3(.067,.128,.05),M.DARK,M.ASH)
	r.work_point=Vector3(4.361,1.036,5.364)
	m.box(r.work_point,Vector3(.111,.037,.067),BRONZE,M.METAL)
	m.box(Vector3(4.357,1.039,5.364),Vector3(.041,.043,.037),FIRE,14)
	r.task_light=r.light(Vector3(4.46,1.824,5.085),2.414,.87,Color("ffbf74"))
	r.task_light.hide()
	m.beam(Vector3(4.074,.921,4.935),Vector3(4.074,1.713,4.935),.024,.027,BRONZE)
	m.turn(Vector3(4.074,1.467,4.935),[Vector2(.173,0),Vector2(.19,.039),Vector2(.12,.24),Vector2(.09,.263)],Color("db9862"),14,20)
