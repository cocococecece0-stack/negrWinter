extends RefCounted
## Mesh origins follow the streamed cell, the train and the ferry respectively.
const Kit = preload("res://native/xinhai_joinery.gd")
const Roof = preload("res://native/xinhai_roofs.gd")
const JADE := Color("26756c")
const INK := Color("183445")
const RED := Color("a4412d")
const BRASS := Color("d8a458")
const PALE := Color("dedac2")
const LIGHT := Color("ffbd77")
const ICE := Color("80cbd3")

# The station at z=32 is unloaded as soon as the train reaches either
# terminus. Keep its mesh until the city exit, never rebake on a return trip.
static func place(body: StaticBody3D, stop: int, cache: Dictionary):
	if not cache.has(stop):
		var meshes := [_station(stop)]
		if stop!=1:
			meshes.append(_viaduct(stop))
			meshes.append(_plaza(stop))
		# The canopy casts two sloping shadow panels. Keep clocks, signs,
		# individual rafters and glass out of directional shadow cascades.
		var shade := Kit.new()
		for side: float in [-1.,1.]:
			shade.box(Vector3(2.94*side,12.57,0),Vector3(6.08,.14,12.4),INK,Kit.METAL,Basis(Vector3.BACK,side*.295))
		meshes.append(shade.bake(true))
		cache[stop] = meshes
	var pieces: Array = cache[stop]
	Kit.place(body,pieces[0],"WingStation",159.,pieces.back()).position = Vector3(8,0,32 if stop==1 else 0)
	if stop==1: return
	var node := Kit.place(body,pieces[1],"CloudPagoda" if stop==0 else "DockCrane",231.)
	node.position.z = -26. if stop==0 else 26.
	Kit.place(body,pieces[2],"BambooWalk" if stop==0 else "GantryWalk",95.)

static func _station(stop: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .135
	var paint: Color = [JADE,INK,RED][stop]
	preload("res://native/xinhai_transit_art.gd").station(m,paint)
	# Folded wing canopy, held by the original four platform piers.
	for side in [-1.,1.]:
		for end in [-1.,1.]:
			var base := Vector3(4.4*side,8,5*end)
			m.box(base+Vector3.UP*2.1,Vector3(.29,4.2,.29),paint,Kit.METAL)
			m.beam(base-Vector3.UP*3,base+Vector3(0,2,-2.5*end),.18,.22,BRASS)
			m.beam(base-Vector3.UP*3,base+Vector3(0,-1.4,-2.5*end),.18,.22,paint)
			m.box(base-Vector3.UP*7.68,Vector3(.46,.83,.47),INK)
			m.box(base-Vector3.UP*7.21,Vector3(.47,.095,.49),LIGHT,Kit.LIGHT)
			m.box(Vector3(side*3.8,4.07,end*2.87),Vector3(3.3,.16,4.3),paint,Kit.METAL)
			m.box(Vector3(side*3.8,3.97,end*2.87),Vector3(2.78,.05,.14),LIGHT,Kit.LIGHT)
		for i in 6:
			var u := i/6.
			var v := (i+1)/6.
			var a := Vector3(side*u*5.9,11.96+1.84*u*u,0)
			var b := Vector3(side*v*5.9,11.96+1.84*v*v,0)
			var e := Vector3.BACK*6.71
			m.face(a-e,b-e,b+e,a+e,paint,Kit.METAL)
			m.face(a+e,b+e,b-e,a-e,paint,Kit.METAL)
			for z in [-1.,1.]:
				m.beam(a+e*z,b+e*z,.19,.18,BRASS)
				m.strip(a+e*z-Vector3.UP*.16,b+e*z-Vector3.UP*.16,.079,Vector3.BACK*z,ICE,Kit.LIGHT)
		m.box(Vector3(side*4.4,12.81,0),Vector3(.31,.43,13.4),paint,Kit.METAL)
		m.box(Vector3(side*3.36,3.7,0),Vector3(4,.12,.45),BRASS,Kit.METAL)
		# Illuminated tactile edges on the platforms, leaving the boarding gap.
		for edge in [-1.,1.]:
			m.box(Vector3(side*3.4+edge*1.4,-.035,0),Vector3(.11,.02,3.8),LIGHT,Kit.LIGHT)
			if side>0: m.box(Vector3(4.66,8.46,edge*3.55),Vector3(.09,1.09,4.88),INK,Kit.GLASS)
			if side>0: m.box(Vector3(4.66,9.04,edge*3.55),Vector3(.14,.084,4.94),BRASS,Kit.METAL)
		m.fine_detail = true
		for j in 7:
			m.box(Vector3(side*3.4,-.036,j*.45-1.36),Vector3(1.68,.017,.065),PALE,Kit.METAL)
		m.fine_detail = false
	for s in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,0. if s>0 else PI),Vector3(0,12,s*6.81))
		m.box(Vector3.ZERO,Vector3(4.57,1.03,.22),paint,Kit.PAINT)
		m.lettering(["САДЫ","КАНАЛ","ВЕРФЬ"][stop],Vector3(0,0,.13),4.1,.68,LIGHT)
	return m.bake()

static func _viaduct(stop: int) -> ArrayMesh:
	# The two transfer bridges cross above the full car envelope (11.31 m).
	var m := Kit.new()
	m.lod_error = .079
	var frame := JADE if stop==0 else RED
	m.box(Vector3(0,14.2,0),Vector3(26,.75,5.2),INK,Kit.METAL)
	m.box(Vector3(0,18.1,0),Vector3(26,.32,5.37),frame,Kit.PAINT)
	for s in [-1.,1.]:
		m.box(Vector3(0,15.1,2.32*s),Vector3(26,1.17,.19),INK,Kit.GLASS)
		m.box(Vector3(0,14.18,2.63*s),Vector3(26,.14,.096),LIGHT,Kit.LIGHT)
		for j in 9:
			var at := Vector3((j-4)*3.2,14.32,s*2.4)
			m.box(at+Vector3.UP*1.82,Vector3(.19,3.64,.24),frame,Kit.METAL)
			if j<8: m.beam(at,at+Vector3(3.2,3.65,0),.14,.19,BRASS)
	if stop==0:
		for tier in 3:
			var w := 1.12-tier*.24
			m.pose = Transform3D(Basis.from_scale(Vector3(w,.87,w*1.45)),Vector3(0,16.22+tier*3.1,0))
			m.box(Vector3(0,3.44,0),Vector3(7.,2.81,3.),RED,Kit.PAINT)
			for s in [-1.,1.]:
				m.box(Vector3(0,3.31,1.52*s),Vector3(6.35,1.77,.13),INK,Kit.GLASS)
				for j in 5: m.box(Vector3(j*1.46-2.92,3.3,1.64*s),Vector3(.14,1.95,.13),BRASS,Kit.METAL)
			Roof._roof(m)
		m.pose = Transform3D.IDENTITY
		m.taper(Vector3(0,28,0),4.,.93,.07,BRASS,Kit.METAL)
	else:
		# Swing the jib over the working square instead of burying its
		# counterweight and hook in the two adjacent office towers.
		m.pose = Transform3D(Basis(Vector3.UP,PI*.5),Vector3.ZERO)
		for s in [-1.,1.]:
			m.beam(Vector3(s*4.,18,0),Vector3(0,33,0),.85,1.58,RED)
			m.beam(Vector3(-20,23,s*.91),Vector3(24,25,s*.91),.38,.36,BRASS)
			m.beam(Vector3(0,33,0),Vector3(23*s,24+s,s*.91),.08,.08,INK)
		m.box(Vector3(0,25.21,0),Vector3(48,.31,2.5),RED,Kit.METAL)
		m.box(Vector3(-18,24.41,0),Vector3(5.3,4.08,3.4),INK,Kit.METAL)
		m.box(Vector3(4,23.58,0),Vector3(3.4,2.83,3.),JADE,Kit.GLASS)
		m.box(Vector3(0,33,0),Vector3(1.1,.56,1.63),LIGHT,Kit.LIGHT)
		for j in 20:
			var p := Vector3(-20+j*2,23+j*.09,0)
			m.beam(p,Vector3(p.x+2,25,0),.18,.23,RED)
		for s in [-1.,1.]:
			m.box(Vector3(20,20,s*.72),Vector3(.074,9.1,.074),INK,Kit.METAL)
		m.box(Vector3(20,15.6,0),Vector3(1.23,.78,2.3),BRASS,Kit.METAL)
	return m.bake()

static func _plaza(stop: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .083
	preload("res://native/xinhai_ateliers.gd").workshops(m,stop)
	for s in [-1.,1.]:
		# Leave the centre aisle, irrigation frame, hoist and worker loops clear.
		if stop==0:
			for j in 5:
				var p := Vector3(-32+j*6,.77,s*7.)
				m.box(p,Vector3(4.86,.12,3.47),INK)
				if j%2==0: Roof._bamboo(m,p+Vector3(1.81,0,.86*s),s)
				for k in 3:
					var at := p+Vector3(k-1.5,0,-.91*s)
					m.taper(at,.64,.46,.72,Color("638853"),Kit.PAINT,6)
					m.taper(at+Vector3.UP*.64,.48,.72,.02,JADE,Kit.PAINT,6)
			for j in 3:
				var a := Vector3(-32+12*j,4.56,s*7.)
				m.box(a,Vector3(1.77,.24,3.4),RED,Kit.PAINT)
				for x in [-.76,.76]: m.box(a+Vector3(x,-1.78,0),Vector3(.13,3.48,.16),BRASS,Kit.METAL)
				Roof._lantern(m,a-Vector3(0,1.55,1.18*s))
			m.box(Vector3(-20,4.87,s*7),Vector3(26,.49,2.87),JADE,Kit.INLAY)
			m.box(Vector3(-20,4.6,s*5.58),Vector3(26,.11,.16),BRASS,Kit.METAL)
		else:
			for j in 3:
				var p := Vector3(-32+j*12,0,s*7.)
				for d in [-1.,1.]:
					m.beam(p+Vector3(0,6,0),p+Vector3(3.66*d,11,0),.35,.39,RED)
					m.box(p+Vector3(.43*d,6.,-.73*s),Vector3(.08,11.9,.09),BRASS,Kit.METAL)
				m.fine_detail = true
				for k in 23:
					m.box(p+Vector3(0,.4+k*.49,-.73*s),Vector3(.86,.056,.09),BRASS,Kit.METAL)
				m.fine_detail = false
			for j in 4:
				var p := Vector3(-29+j*6,1,s*5.45)
				for k in 9:
					m.jamb(p+Vector3(k*.5-2,0,0),Vector3(.09,2,.13),INK,Kit.METAL)
				m.box(p+Vector3.UP*.85,Vector3(4.86,.11,.18),PALE,Kit.PAINT)
		for j in 12:
			m.box(Vector3(-3+j*.54,-.079,s*5.),Vector3(.26,.014,2.36),PALE,Kit.PAINT)
		m.box(Vector3(-18,-.077,3.87*s),Vector3(29,.017,.12),BRASS,Kit.METAL)
		m.box(Vector3(26,-.077,2.2*s),Vector3(25,.017,.13),BRASS,Kit.METAL)
	return m.bake()

static func carriage(car):
	var library := preload("res://assets/xinhai_world/library.gd").new()
	library.setup(car.get_parent())
	var m := Kit.new()
	m.lod_error = .086
	preload("res://native/xinhai_transit_art.gd").carriage(m)
	for s in [-1.,1.]:
		m.box(Vector3(0,.71,s*5.05),Vector3(2.95,.08,.08),ICE,Kit.LIGHT)
		m.box(Vector3(0,2.44,s*5.05),Vector3(1.52,.24,.08),INK,Kit.GLASS)
		m.box(Vector3(s*.69,2.76,0),Vector3(.083,.066,9.76),LIGHT,Kit.LIGHT)
		m.box(Vector3(s*.82,2.35,0),Vector3(.06,.06,9.86),BRASS,Kit.METAL)
		for end in [-1.,1.]:
			m.box(Vector3(s*1.53,.78,end*3.),Vector3(.09,.19,3.84),RED,Kit.METAL)
			m.box(Vector3(s*1.18,.79,end*3.),Vector3(.32,.64,3.4),INK,Kit.CLOTH)
			for j in 4:
				var p := Vector3(s*.82,2.35,end*(1.46+j*.84))
				m.box(p-Vector3.UP*.14,Vector3(.04,.35,.04),INK,Kit.PAINT)
				m.box(p-Vector3.UP*.33,Vector3(.049,.058,.22),BRASS,Kit.METAL)
	var shadow := Kit.new()
	shadow.box(Vector3(0,2.91,0),Vector3(3.2,.23,10.),INK)
	shadow.box(Vector3(0,.18,0),Vector3(3.1,.92,10.),INK)
	Kit.place(car,m.bake(),"ExpressCabin",81.,shadow.bake(true))
