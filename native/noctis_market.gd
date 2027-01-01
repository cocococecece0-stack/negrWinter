extends RefCounted
## All shop fittings stay on the old stalls, counter footprints and walls.
const Kit = preload("res://assets/noctis/kit.gd")
const M = preload("res://native/noctis_masonry.gd")
const OAK := Color("976643")
const WALNUT := Color("503239")
const VELLUM := Color("dbbe94")
const CLOTH := [Color("943f39"),Color("356066"),Color("61375b")]
const MARKET_CLOTH := [Color("9b8867"),Color("667672"),Color("8a6650")]
const LINEN := [Color("b5a78d"),Color("a09b82"),Color("a39377")]

static func procession(parent: Node3D):
	# Keep the original five moving clusters and all 82 local pivots.
	for start in range(0,41,9):
		var poses: Array[Transform3D] = []
		for k in mini(9,41-start)*2:
			var j := start+(k>>1)
			var p := Vector3(j*5.,4.8+.85*cos(j*PI*.25),70.+(-2.65 if k%2 else 2.65))
			poses.append(Transform3D(Basis.IDENTITY,p))
		Kit.place(parent,"PR_Vesper","Procession%d"%start,poses,22.,111.)

static func _gear(m: M, p: Vector3, r: float, teeth: int):
	m.wheel(p,r,r*.18,M.BRASS,M.METAL,teeth)
	m.wheel(p,r*.26,r*.21,M.BRONZE,M.METAL,8)
	for j in teeth:
		var angle := TAU*j/teeth
		var a := m.radial(angle)
		var w := Vector3(-a.y,a.x,0)*r*1.42/teeth
		var tip := p+a*r*1.14
		m.face(p+a*r*.97-w,tip-w,tip+w,p+a*r*.97+w,M.BRONZE,M.METAL)
		if j%3==0: m.strip(p+a*r*.23,p+a*r*.85,r*.096,Vector3.BACK,M.BRASS)

# Warp follows two tensioned cross rails. Weft sags between the four uprights.
static func _sail(u: float, t: float) -> Vector3:
	var loose := sin(PI*u)
	# Tension the cloth over both rails, leave the centre loose.
	var free := 1.-smoothstep(1.65,2.6,absf((u-.5)*6.4))
	var sag := sin(PI*t)*free
	var pleat := sin(u*TAU*8.-.46*t)*(.034+.044*t)*free
	return Vector3((u-.5)*6.4,4.99-1.24*t-loose*(.31+.09*t)-.34*sag+pleat,5.18*t-2.54)

static func _awning(m: M, i: int, style: int):
	for j in 32:
		var a := j/32.
		var b := (j+1)/32.
		var worn := .041*cos(j*.42+i)
		var tone: Color = MARKET_CLOTH[style].lerp(MARKET_CLOTH[i],.12)
		var alternate: bool = j in [2,3,28,29] if style==0 else ((j>>2)%2==1 if style==1 else j%8 in [0,1])
		var tint := tone.lerp(LINEN[style],.56 if alternate else .08).lightened(worn)
		for k in 5:
			var t := k*.2
			var p := _sail(a,t)
			var q := _sail(b,t)
			var r := _sail(b,t+.2)
			var s := _sail(a,t+.2)
			m.face(p,q,r,s,tint,M.CLOTH)
			m.face(s,r,q,p,tint,M.CLOTH)
		var p := _sail(a,1.)
		var q := _sail(b,1.)
		var scallop: float = [.035,.15,.095][style]
		var depth: float = [.24,.18,.31][style]
		var hem := p+Vector3(0,-depth-scallop*absf(sin(8.*PI*a)),.058)
		var rim := q+Vector3(0,-depth-scallop*absf(sin(8.*PI*b)),.058)
		m.face(hem,rim,q,p,tint,M.CLOTH)
		m.face(p,q,rim,hem,tint,M.CLOTH)
		m.fine_detail = true
		m.strip(hem+Vector3.BACK*.012,rim+Vector3.BACK*.012,.033,Vector3.BACK,M.BRASS,M.CLOTH)
		m.fine_detail = false

static func _rafter(x: float, t: float) -> Vector3:
	return _sail(.5+x/6.4,t)-Vector3.UP*.108

static func _stall(i: int, style: int) -> M:
	var m := M.new()
	# Joined counter occupies the original 5.8 by 4 collision footprint.
	for j in 10:
		m.box(Vector3(0,1.,(j-4.5)*.41),Vector3(5.94,.17,.404),OAK if j%3 else Color("895e41"),M.ASH)
	for s: int in [-1,1]:
		var x := s*2.78
		for z: float in [-1.86,1.86]:
			var h := _rafter(x,(z+2.54)/5.18).y+.064
			m.box(Vector3(x,h*.5-.1,z),Vector3(.173,h,.17),OAK,M.ASH)
			m.box(Vector3(x,.082,z),Vector3(.237,.36,.25),M.IRON,M.METAL)
			m.beam(Vector3(x,h-1.06,z),_sail(.5+x*.67/6.4,0. if z<0 else 1.)-Vector3.UP*.16,.13,.13,WALNUT,M.ASH)
		m.box(Vector3(0,.419,1.81*s),Vector3(5.52,.93,.091),WALNUT,M.ASH)
		m.box(Vector3(x,.419,0),Vector3(.095,.93,3.57),WALNUT,M.ASH)
		m.beam(_rafter(x,0.),_rafter(x,1.),.11,.11,OAK,M.ASH)
		m.fine_detail = true
		for j in 9:
			m.box(Vector3((j-4)*.593,.429,1.878*s),Vector3(.576,.89,.084),OAK if j%2 else Color("805038"),M.ASH)
		for y: float in [.093,.806]:
			m.box(Vector3(0,y,1.936*s),Vector3(5.65,.112,.073),WALNUT,M.ASH)
		m.fine_detail = false
	for t: float in [0.,1.]:
		var at := _sail(0,t)-Vector3.UP*.16
		for j in 8:
			var to := _sail((j+1)/8.,t)-Vector3.UP*.16
			m.beam(at,to,.119,.123,OAK,M.ASH)
			at = to
	# Both rails and the side rafters stay fixed. The scalloped hem and
	# embroidered trim lie beyond the front rail and catch the full gust.
	var start := m.finishes.size()
	_awning(m,i,style)
	for j in range(start,m.finishes.size()):
		var p := m.vertices[j]
		var free := 1.-smoothstep(1.65,2.6,absf(p.x))
		var t := clampf((p.z+2.54)/5.18,0.,1.)
		var hem := .87*smoothstep(2.641,2.697,p.z)
		m.finishes[j].y = -maxf(hem,free*sin(PI*t))
	m.fine_detail = true
	for j in (0 if i==2 else 3):
		var p := Vector3((j-1)*1.22,1.09,1.31)
		if i==0: m.taper(p,.063,.155,.123,M.BRONZE,M.METAL,8)
		elif i==1:
			m.box(p+Vector3.UP*.5,Vector3(1.,1.,.25),WALNUT,M.ASH)
			_gear(m,p+Vector3(0,.5,.15),.39,12)
	return m

static func _stock(body: Node3D, poses: Array[Transform3D], i: int, row: int):
	preload("res://native/streetside/guild.gd").market(body,poses,i,row)
	var samples: Array[Transform3D] = []
	var ewers: Array[Transform3D] = []
	var basins: Array[Transform3D] = []
	var books: Array[Transform3D] = []
	var casks: Array[Transform3D] = []
	var sacks: Array[Transform3D] = []
	var coffers: Array[Transform3D] = []
	var trays: Array[Transform3D] = []
	var apples: Array[Transform3D] = []
	var fruit: Array[Transform3D] = []
	for j in poses.size():
		var pose := poses[j]
		var side := -1 if (i+j+row)%2 else 1
		var at_edge := Vector3(-side*2.12,1.086,1.62)
		ewers.append(pose*Transform3D(Basis(Vector3.UP,.56*j).scaled(Vector3.ONE*1.4),at_edge))
		basins.append(pose*Transform3D(Basis(Vector3.UP,.34*side).scaled(Vector3.ONE*1.25),at_edge+Vector3(.22*side,0,-.45)))
		if i==2:
			for k in 3:
				books.append(pose*Transform3D(Basis.from_scale(Vector3.ONE*1.47),Vector3(1.22*(k-1),1.086,1.42)))
		if i==0:
			for k in 3:
				var scale := .59+.14*posmod(j+k,3)
				var lamp := Vector3((k-1)*1.22,1.153+.7*scale,1.31)
				samples.append(pose*Transform3D(Basis.from_scale(Vector3.ONE*scale),lamp))
		coffers.append(pose*Transform3D(Basis(Vector3.UP,.22*side),Vector3(-side*2.11,1.088,.58)))
		if j%3==1:
			coffers.append(pose*Transform3D(Basis(Vector3.UP,-.14*side),Vector3(-side*2.11,1.434,.58)))
		var at := Vector3(1.85*side,1.085,-.86)
		casks.append(pose*Transform3D(Basis(Vector3.UP,.26*j),at))
		for k in 2:
			var scale := 1.+.13*cos(i+j+k)
			sacks.append(pose*Transform3D(Basis(Vector3.UP,2.*k+j).scaled(Vector3.ONE*scale),Vector3((.39-.84*k)*side,1.086,-.46+.14*j)))
		var tray := pose*Transform3D(Basis(Vector3.UP,.16*j).scaled(Vector3.ONE*1.58),Vector3(side*2.1,1.087,1.38))
		trays.append(tray)
		for k in 8:
			var top := k>4
			var phi := TAU*k/(3. if top else 5.)
			var offset := Vector3(cos(phi)*(.055 if top else .105),.092 if top else .029,sin(phi)*(.046 if top else .074))
			var item := tray*Transform3D(Basis(Vector3.UP,k*2.4)*Basis(Vector3.RIGHT,.24*cos(k)).scaled(Vector3.ONE*.81),offset)
			if (k+i+j)%4==0: fruit.append(item)
			else: apples.append(item)
	Kit.furnish(body,"Basin",basins)
	Kit.furnish(body,"Ewer",ewers)
	Kit.furnish(body,"Codices",books)
	if not samples.is_empty(): Kit.place(body,"PR_Vesper","Samples",samples,15.,40.)
	Kit.place(body,"PR_Cask","Casks",casks,16.,52.,"benches")
	Kit.place(body,"PR_Sack","Sacks",sacks,13.,41.,"benches")
	var stock := M.Surface.stock()
	Kit.place(body,"PR_Coffer","Cases",coffers,24.,56.,"cargo",stock)
	var basket := Kit.place(body,"PR_Pannier","Wicker",trays,18.,52.,"cargo",stock)
	var orchard := Kit.place(body,"PR_Apple","Apples",apples,16.,46.,"cargo",stock)
	var garnet := Kit.place(body,"PR_Grenade","Pomegranates",fruit,16.,46.,"cargo",stock)
	var props = preload("res://native/environment/props.gd")
	props.carry(basket,orchard,apples)
	props.carry(basket,garnet,fruit)

static func square(body: Node3D, i: int):
	var m := M.new()
	var poses: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var fires: Array[Transform3D] = []
	var drops: Array[Transform3D] = []
	var sails: Array[Transform3D] = []
	for x in [-4,0,4]:
		for z in [84,89,94]:
			drops.append(Transform3D(Basis.IDENTITY,Vector3(x,6.68,z)))
			m.taper(Vector3(x,7.54,z),.29,.024,.035,M.IRON,M.METAL,6)
	for s: int in [-1,1]:
		for j in 3:
			poses.append(Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(s*19,0,78.+j*8.)))
			var hook := Vector3(s*15.95,3.74,78.+j*8.)
			m.beam(hook+Vector3(s*.95,.29,0),hook,.065,.065,M.IRON,M.METAL)
			m.beam(hook,hook-Vector3.UP*.37,.034,.034,M.IRON,M.METAL)
			sails.append(Transform3D(Basis.from_scale(Vector3.ONE*.62),hook-Vector3.UP*.63))
		for j in 5:
			var p := Vector3(s*(6+j*4),0,65)
			posts.append(Transform3D(Basis.IDENTITY,p))
			lights.append(Transform3D(Basis.IDENTITY,p+Vector3.UP*4.22))
		m.box(Vector3(s*14,1.46,99.81),Vector3(28.,.18,.62),M.ASHLAR)
		m.box(Vector3(s*27.8,1.46,86.5),Vector3(.62,.18,27.),M.ASHLAR)
		for j in 7:
			var p := Vector3(s*27.8,1.5,74.+4.*j)
			fires.append(Transform3D(Basis.IDENTITY,p+Vector3.UP*.044))
	Kit.place(body,"PR_Standard","CastStandards",posts,20.,82.)
	Kit.place(body,"PR_Vesper","GuildLights",lights,21.,104.)
	Kit.place(body,"PR_Cresset","Cressets",fires,16.,56.)
	Kit.place(body,"PR_Vesper","Pendants",drops,14.,46.)
	Kit.place(body,"PR_Vesper","SailLanterns",sails,16.,61.)
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,79.))
	_roof(m,i)
	var torches: Array[Transform3D] = []
	for side: int in [-1,1]:
		for j in 2:
			var anchor := Vector3(side*(5.84+j*3.),1.98,-.03)
			m.box(anchor,Vector3(.22,.83,.13),M.IRON,M.METAL)
			var cup := anchor+Vector3(0,.16,.64)
			m.beam(anchor-Vector3.UP*.31,cup,.073,.076,M.BRONZE)
			m.beam(anchor+Vector3.UP*.16,cup,.084,.082,M.IRON)
			for h: float in [-.335,.335]:
				m.box(anchor+Vector3(0,h,.08),Vector3(.104,.105,.066),M.BRASS,M.METAL)
			m.taper(cup,.093,.123,.183,M.BRONZE,M.METAL)
			torches.append(m.pose*Transform3D(Basis.from_scale(Vector3.ONE*.88),cup+Vector3.UP*.088))
	Kit.place(body,"PR_Cresset","Sconces",torches,18.,65.)
	var walk := m.pose
	m.pose = Transform3D(Basis.IDENTITY,Vector3(9,0,53))
	preload("res://native/noctis_precinct.gd").span(m,14.,2.96,1.2,false)
	m.pose = walk
	# Double-sided iron trade sign hung clear of the six-metre doorway.
	for s: int in [-1,1]:
		var at := Vector3(s*5.,3.57,1.5)
		m.beam(at+Vector3(0,1.75,-1.7),at+Vector3(0,1.75,.4),.13,.13,M.IRON)
		m.beam(at+Vector3(0,2.5,-1.7),at+Vector3(0,1.75,.16),.095,.095,M.BRONZE)
		var hinge := m.finishes.size()
		m.beam(at+Vector3.UP,at+Vector3.UP*1.8,.08,.08,M.BRASS)
		m.box(at,Vector3(2.02,2.02,.19),WALNUT,M.ASH)
		m.wheel(at+Vector3.BACK*.13,.95,.076,M.BRASS)
		match i:
			0:
				for j in 8:
					var ray := m.radial(j*PI*.25)
					m.strip(at+ray*.44+Vector3.BACK*.16,at+ray*.79+Vector3.BACK*.16,.071,Vector3.BACK,M.BRASS)
				m.wheel(at+Vector3.BACK*.16,.43,.37,M.AMBER,M.LIGHT,12)
			1: _gear(m,at+Vector3.BACK*.16,.68,15)
			2:
				m.panel(at+Vector3.BACK*.15,.89,1.2,VELLUM)
				for j in 4: m.panel(at+Vector3(0,.36-j*.21,.18),.61,.062,M.IRON)
		# A separate rigid weight for the rod, plaque and inlaid crest.
		for k in range(hinge,m.finishes.size()): m.finishes[k].y = -2.
	# Separate AABBs keep the near tier reachable on either side of the square.
	for row in 2:
		var goods := Node3D.new()
		goods.name = "Wares%d"%row
		body.add_child(goods)
		_stock(goods,poses.slice(3*row,3*row+3),i,row)
	for style in 3:
		var pair: Array[Transform3D] = [poses[style],poses[style+3]]
		_stall(i,style).repeat_on(body,pair,"MerchantRows%d"%style,95.)
	M.place(body,m.bake(),"GuildFront",161.)

static func _roof(m: M, i: int, far := false):
	# Workshop local +Z faces the market. Each guild has a different roof.
	preload("res://native/noctis_rift/guild.gd").returns(m,i,far)
	for s: int in [-1,1]:
		m.face(Vector3(13*s,8.22,-11*s-10),Vector3(.04*s,14.,-11*s-10),Vector3(.04*s,14.,11*s-10),Vector3(13*s,8.22,11*s-10),M.SLATE,M.ROOF)
		m.face(Vector3(-13*s,8.22,11*s-10),Vector3(13*s,8.22,11*s-10),Vector3(.04*s,14.,11*s-10),Vector3(-.04*s,14.,11*s-10),M.BASALT,M.STONE)
		var x := s*13.
		m.box(Vector3(x,8.19,-10),Vector3(.34,.38,22.13),M.SLATE)
		if far: continue
		m.verge(13.,8.29,14.,11.*s-10.,10)
		m.fine_detail = true
		for j in 11:
			var z := -20.+j*2.
			m.beam(Vector3(x,8.32,z),Vector3(0,14.13,z),.094,.11,M.BRONZE)
			m.beam(Vector3(x,8.04,z),Vector3(11.93*s,7.18,z),.24,.31,M.ASHLAR,M.STONE)
		m.fine_detail = false
	if not far: m.crest(Vector3(0,14.07,-21),22.,22)
	match i:
		0:
			for j in 5:
				var p := Vector3(0,13.9,-j*4.)
				m.taper(p,2.51,1.1,.87,M.AMBER,M.LIGHT)
				m.pinnacle(p+Vector3.UP*2.51,1.66,4.+(j%2)*2.)
			if not far: m.rose(Vector3(0,11.1,1.18),2.14,M.AMBER)
		1:
			m.box(Vector3(0,14.4,-4),Vector3(7.,12.,7.),M.SLATE)
			m.pinnacle(Vector3(0,20.4,-4),5.51,10.4)
			var p := Vector3(0,16.37,-.39)
			preload("res://native/urban_art/guilds.gd").clock_face(m,p,far)
			# Keep the existing real clock/metal hands. A subdued illuminated
			# rim and twelve small index inlays read from the approach.
			var face:=p+Vector3.BACK*.232
			m.wheel(face,3.10,.044,Color("cba36a"),M.LIGHT,32)
			for j in 12:
				var ray:=m.radial(TAU*j/12.)
				m.strip(face+ray*2.28,face+ray*2.67,.072,Vector3.BACK,Color("d1ae79"),M.LIGHT)
		2:
			for j in 3:
				var p := Vector3(6.,10.,-4.-5.*j)
				m.taper(p,10.+j*2.,1.21,.82,M.BASALT)
				m.taper(p+Vector3.UP*(10.+j*2.),.78,1.02,1.26,M.BRONZE,M.METAL)
			for k in (0 if far else 5): m.lancet(Vector3((k-2)*1.6,9.,1.11),1.21,3.9-absf(k-2)*.71,M.PANES[2])

static func interior(body: Node3D, i: int, pivot: Node3D):
	var m := M.new()
	var volumes: Array[Transform3D] = []
	var tools: Array[Transform3D] = []
	var cases: Array[Transform3D] = []
	var examples: Array[Transform3D] = []
	var clamps: Array[Transform3D] = []
	var hammers: Array[Transform3D] = []
	var books: Array[Transform3D] = []
	var bowls: Array[Transform3D] = []
	var tables: Array[Transform3D] = []
	var fixtures := Node3D.new()
	fixtures.name = "Implements"
	body.add_child(fixtures)
	preload("res://native/streetside/guild.gd").workshop(fixtures,i)
	# Workbenches share the old 3 x 11 m collision volumes.
	for s: int in [-1,1]:
		m.pose = Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(7*s,0,90))
		m.box(Vector3(0,2.31,0),Vector3(11.2,.2,3.1),OAK,M.ASH)
		m.box(Vector3(0,1.075,-1.435),Vector3(10.89,2.27,.115),WALNUT,M.ASH)
		m.box(Vector3(0,.013,0),Vector3(10.96,.22,2.98),OAK,M.ASH)
		for edge: int in [-1,1]:
			m.box(Vector3(edge*5.38,1.095,0),Vector3(.19,2.26,2.96),WALNUT,M.ASH)
			for end: int in [-1,1]:
				m.box(Vector3(edge*5.413,1.08,end*1.414),Vector3(.248,2.32,.3),OAK,M.ASH)
		for k in 7:
			var front := Vector3(k*1.53-4.59,1.09,1.52)
			m.box(front-Vector3.BACK*.042,Vector3(1.51,2.21,.148),WALNUT,M.ASH)
			m.box(front+Vector3(0,-.44,.064),Vector3(1.305,.86,.097),OAK,M.ASH)
			m.box(front+Vector3(0,-.445,.112),Vector3(1.15,.69,.036),WALNUT,M.ASH)
			m.box(front+Vector3.UP*.52,Vector3(1.32,.63,.12),OAK,M.ASH)
			m.box(front+Vector3(0,.51,.124),Vector3(.41,.11,.13),M.BRASS,M.METAL)
		for k in 4:
			m.box(Vector3(k*3.5-5.25,4.13,-1.2),Vector3(.17,3.76,.24),M.BRONZE,M.METAL)
		for k in 3:
			m.box(Vector3(0,3.82+k*1.06,-.86),Vector3(10.85,.12,.98),OAK,M.ASH)
		for k in 6:
			var p := Vector3(k*1.71-4.3,2.41,.44)
			match i:
				0:
					var scale := .87 if k%2 else .69
					examples.append(m.pose*Transform3D(Basis.from_scale(Vector3.ONE*scale),p+Vector3.UP*scale*.7))
				1:
					m.box(p+Vector3.UP*.75,Vector3(1.42,1.5,.29),WALNUT,M.ASH)
					_gear(m,p+Vector3(0,.78,.17),.6,12)
				2:
					if k%2:
						cases.append(m.pose*Transform3D(Basis(Vector3.UP,.09*k),p))
					else:
						volumes.append(m.pose*Transform3D(Basis(Vector3.UP,-.22),p))
			m.fine_detail = true
			for tier in 2:
				var q := Vector3(p.x,3.88+tier*1.06,-.76)
				if (tier+k+i)%3==0:
					m.box(q+Vector3.UP*.38,Vector3(1.2,.76,.6),CLOTH[i],M.CLOTH)
					m.panel(q+Vector3(0,.42,.32),.55,.23,VELLUM)
				else:
					for j in 3:
						var h := .45+.09*posmod(k+tier+j,5)
						m.box(q+Vector3(j*.36-.36,h*.5,0),Vector3(.31,h,.52),CLOTH[(j+i)%3] if j else VELLUM,M.CLOTH)
			if k%2==0:
				tools.append(m.pose*Transform3D(Basis(Vector3.UP,-.78+.24*k),p+Vector3(-.31,0,.77)))
				m.fine_detail = false
				continue
			hammers.append(m.pose*Transform3D(Basis(Vector3.UP,.95+.08*k),p+Vector3(.33,0,.85)))
			m.fine_detail = false
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,97.65))
	for s: int in [-1,1]:
		for k in 3:
			m.lancet(Vector3(s*(4.12+2.72*k),.46,0),2.11,6.74,M.PANES[i])
		for j in 4:
			m.beam(Vector3(s*11.41,4.61,j*4.5+1.8),Vector3(s*6,7.61,j*4.5+1.8),.32,.38,M.BRONZE)
	var nave := m.pose
	for j in 4:
		var z := j*4.2+2.35
		for side: int in [-1,1]:
			var base := Vector3(5.39*side,4.96,z-2.15)
			m.taper(base,.38,.17,.47,M.BONE)
			m.beam(base,Vector3(11.37*side,4.87,base.z),.21,.23,WALNUT,M.ASH)
			m.beam(base+Vector3.UP*.23,base+Vector3(0,.23,4.32),.21,.28,WALNUT,M.ASH)
			if j==3:
				m.beam(base+Vector3(0,.23,4.32),Vector3(11.37*side,4.87,base.z+4.32),.21,.23,WALNUT,M.ASH)
		for angle: float in [-.38,.38]:
			m.pose = nave*Transform3D(Basis(Vector3.UP,angle),Vector3(0,0,z))
			preload("res://native/noctis_architecture.gd")._rib(m,Vector3.UP*5.26,5.81,2.36,.23,.42,M.ASHLAR,M.STONE,5)
		m.pose = nave
		m.taper(Vector3(0,7.31,z),.44,.17,.44,M.BRASS,M.METAL)
	for x in [-4,0,4]:
		for z in [84,89,94]:
			var p := Vector3(x,6.19,97.65-z)
			m.taper(p,.19,.09,.38,M.BRONZE,M.METAL,6)
			m.taper(p+Vector3.UP*.82,.46,.61,.08,M.BRONZE,M.METAL,6)
	# The counter lies between the worker and the live machinery.
	for side: int in [-1,1]:
		var foot := Vector3(.779*side,-.1,7.65)
		tables.append(m.pose*Transform3D(Basis.from_scale(Vector3(1.08,2.24,.889)),foot))
	# Fit the fixtures to the working edge, including the hanging vise handle.
	match i:
		0:
			bowls.append(m.pose*Transform3D(Basis.IDENTITY,Vector3(.46,1.153,8.01)))
			examples.append(m.pose*Transform3D(Basis.from_scale(Vector3.ONE*.55),Vector3(-1.19,1.538,7.68)))
		1:
			clamps.append(m.pose*Transform3D(Basis.IDENTITY,Vector3(.39,1.153,8.16)))
			hammers.append(m.pose*Transform3D(Basis(Vector3.UP,-.5),Vector3(-.065,1.153,8.04)))
		2:
			books.append(m.pose*Transform3D(Basis.from_scale(Vector3.ONE*1.49),Vector3(-1.084,1.153,8.05)))
	Kit.furnish(fixtures,"Taboret",tables,16.,34.)
	Kit.furnish(fixtures,"Hammer",hammers)
	Kit.furnish(fixtures,"Vice",clamps)
	Kit.furnish(fixtures,"Codices",books)
	Kit.furnish(fixtures,"Basin",bowls)
	volumes.append(m.pose*Transform3D(Basis(Vector3.UP,-.18),Vector3(-.58,1.152,7.93)))
	tools.append(m.pose*Transform3D(Basis(Vector3.UP,1.28),Vector3(.98,1.152,7.96)))
	Kit.place(fixtures,"PR_Folio","Registers",volumes,16.,32.,"benches")
	Kit.place(fixtures,"PR_Plane","Planes",tools,15.,33.,"benches")
	if not examples.is_empty(): Kit.place(fixtures,"PR_Vesper","Apprentice",examples,17.,36.)
	if not cases.is_empty():
		Kit.place(fixtures,"PR_Coffer","TypeCases",cases,14.,32.,"cargo",M.Surface.stock())
	for j in 4:
		m.box(Vector3(.135,1.159+j*.013,7.41),Vector3(.39,.012,.52),VELLUM,M.CLOTH,Basis(Vector3.UP,.052*j))
	m.taper(Vector3(-1.38,1.15,8.115),.13,.093,.06,M.IRON,M.METAL)
	m.beam(Vector3(-1.38,1.21,8.115),Vector3(-1.31,1.61,8.115),.019,.019,M.BRASS)
	var machine := M.new()
	m.pose.origin.z = 94.
	match i:
		0:
			m.rose(Vector3(0,4.52,-3.5),2.82,M.PANES[0])
			var vesper: Array[Transform3D] = []
			machine.taper(Vector3.DOWN*2.55,5.37,.15,.1,M.BRASS,M.METAL)
			for j in 8:
				var ray := Vector3(cos(j*PI*.25),0,sin(j*PI*.25))
				var hook := ray*2.+Vector3.UP*1.76
				machine.beam(Vector3.UP*2.43,hook,.119,.138,M.BRONZE)
				machine.beam(hook,ray*2.+Vector3.UP*.89,.052,.053,M.BRASS)
				machine.beam(hook,Vector3(cos((j+1)*PI*.25)*2.,1.76,sin((j+1)*PI*.25)*2.),.11,.13,M.IRON)
				vesper.append(Transform3D(Basis.from_scale(Vector3.ONE*1.26),ray*2.))
			Kit.place(pivot,"PR_Vesper","Carousel",vesper,17.,37.)
		1:
			var p := Vector3(0,4,-.36)
			m.wheel(p,3.05,.32,M.BRASS,M.METAL,36)
			m.wheel(p,2.76,2.69,M.BASALT,M.STONE,36)
			m.wheel(p+Vector3.BACK*.05,2.16,.066,M.AMBER,M.LIGHT,36)
			for j in 60:
				var ray := m.radial(j*TAU/60.)
				m.strip(p+ray*2.57+Vector3.BACK*.08,p+ray*2.7+Vector3.BACK*.08,.048,Vector3.BACK,M.BRASS)
			for s: int in [-1,1]:
				_gear(m,Vector3(s*2.,1.7,.49),.98,18)
				m.beam(Vector3(3.*s,1.24,-.51),Vector3(2.6*s,4.,-.51),.25,.33,M.BRONZE)
			machine.pose = Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
			_gear(machine,Vector3.BACK*.18,.43,12)
			machine.beam(Vector3.BACK*.43,Vector3(0,2.19,.43),.118,.105,M.BRASS)
			machine.beam(Vector3.BACK*.58,Vector3(-1.53,0,.58),.19,.11,M.BRONZE)
			machine.wheel(Vector3(0,2.15,.51),.163,.08,M.AMBER,M.LIGHT,9)
		2:
			m.box(Vector3(0,1.55,0),Vector3(4.44,.16,3.52),WALNUT,M.ASH)
			m.box(Vector3(0,1.67,.12),Vector3(2.88,.054,2.6),VELLUM,M.CLOTH)
			m.box(Vector3(0,6.84,0),Vector3(4.83,.54,1.12),WALNUT,M.ASH)
			_gear(m,Vector3(0,6.59,.68),.9,15)
			for s: int in [-1,1]:
				m.beam(Vector3(2*s,5.,.18),Vector3(s,6.7,.18),.24,.27,M.BRASS)
				machine.box(Vector3(0,s*.36,0),Vector3(3.79,.11,3.08),M.BRONZE,M.METAL)
			machine.box(Vector3.ZERO,Vector3(3.68,.61,2.98),OAK,M.ASH)
			machine.taper(Vector3.UP*.4,3.2,.277,.26,M.IRON,M.METAL)
			for j in 8:
				machine.taper(Vector3.UP*(.43+j*.33),.14,.42,.39,M.BRONZE,M.METAL,6)
	M.place(body,m.bake(),"GuildTools",32.)
	M.place(pivot,machine.bake(),"MovingWorks",29.)

static func distant(body: Node3D, i: int):
	var m := M.new()
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,79.))
	_roof(m,i,true)
	m.fine_detail = false
	for side: int in [-1,1]:
		for j in 3:
			var x := side*(4.36+3.*j)
			m.panel(Vector3(x,3.46,-.51),1.42,3.28,Color("ab723a"),M.LIGHT)
			var seat:=Vector3(19.*side,0,1.-8.*j)
			m.box(seat+Vector3.UP*.44,Vector3(4.,1.08,5.8),WALNUT,M.ASH)
			for s in [-1,1]:
				m.box(seat+Vector3(side*1.92*s,2.34,2.71),Vector3(.24,4.+.89*s,.27),OAK,M.ASH)
				m.box(seat+Vector3(side*1.92*s,2.34,-2.71),Vector3(.24,4.+.89*s,.27),OAK,M.ASH)
			m.box(Vector3(19.*side,4.32,1.-8.*j),Vector3(5.46,.14,6.72),MARKET_CLOTH[j],M.CLOTH,Basis(Vector3.BACK,side*.23))
	m.cluster(body,"DistantGuild",[body.get_node("MerchantRows0"),body.get_node("MerchantRows1"),body.get_node("MerchantRows2"),body.get_node("GuildFront"),body.get_node("LanternHall")],61.,0.)

# A workshop has opaque side walls, back and ceiling, with a single north
# opening. Only suppress trim without shadows. Never touch a gameplay parent.
var outside: Array[Node3D] = []
var inside: Array[Node3D] = []
var center_x := 0.
var exterior_visible := true
var interior_visible := true

func bind(body: Node3D, pivot: Node3D):
	center_x = body.position.x
	for part in ["MerchantRows0","MerchantRows1","MerchantRows2","GuildFront","LanternHall","DistantGuild","CastStandards","GuildLights","SailLanterns","Cressets","Sconces","Wares0","Wares1","MarketArcades"]:
		outside.append(body.get_node(part))
	inside.append(body.get_node("GuildTools"))
	inside.append(body.get_node("Implements"))
	inside.append(body.get_node("Pendants"))
	inside.append(pivot.get_node("MovingWorks"))

func update_view(eye: Vector3, forward: Vector3):
	var x := eye.x-center_x
	var within := absf(x)<11.35 and eye.y>0. and eye.y<7.7 and eye.z>80.35 and eye.z<97.7
	# The support point of the doorway rectangle gives the greatest depth
	# of any point in the opening, even with a rolled or pitched camera.
	var depth := -forward.x*x+absf(forward.x)*3.1+forward.z*(80.3-eye.z)
	depth += forward.y*(3.86-eye.y)+absf(forward.y)*4.01
	var show_front := not within or depth>-.1
	if exterior_visible!=show_front:
		exterior_visible = show_front
		for part in outside: part.visible = show_front
	var show_tools := eye.z<80.35 or (absf(x)<12.1 and eye.z<98.4 and eye.y<8.4 and eye.y>-.25)
	if interior_visible!=show_tools:
		interior_visible = show_tools
		for part in inside: part.visible = show_tools
