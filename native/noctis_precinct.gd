extends RefCounted
## The cloisters stand outside the 38 m courts. Only the existing bridges
## touch the walkable plane. Everything below deck follows its parent.
const Transepts = preload("res://native/horizon/transepts.gd")
const M = preload("res://native/noctis_masonry.gd")

static func build(body: Node3D, district: int):
	var fabric := M.new()
	var stone := M.new()
	var poses: Array[Transform3D] = []
	for s: int in [-1,1]:
		# Looking from the square, positive local Z always faces the nave.
		fabric.pose = Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(s*21.,0,21.5))
		_gallery(fabric,district,s)
		for j in 4:
			var h := preload("res://native/horizon/parcel.gd").pier(district,s,j).extent.y
			var origin := Vector3(17.*s,0,5.+j*11.)
			poses.append(Transform3D(fabric.pose.basis,origin))
			var head := origin+Vector3.UP*h
			if (j+district)%2==0:
				for dz: float in [-1.63,1.63]:
					fabric.pinnacle(fabric.pose.affine_inverse()*(head+Vector3(1.57*s,0,dz)),.64,5.4)
			else:
				fabric.taper(fabric.pose.affine_inverse()*head+Vector3.UP*1.4,.5,2.28,2.41,M.BRASS,M.METAL)
	fabric.pose = Transform3D.IDENTITY
	_sanctum(fabric,district)
	Transepts.course(fabric,district,false)
	M.place(body,fabric.bake(),"HighCloister",197.)
	# Four staggered stone courses, profiled splays and a pair of lights
	# framing the original responsive strip in the centre of each pier.
	for i in 7:
		var y := i*.68+.25
		for s: int in [-1,1]:
			var w := .85 if i%2 else 1.19
			stone.box(Vector3(s*(1.4-w*.5),y,1.53),Vector3(w,.64,.19 if i%2 else .27),M.SLATE if i%3 else M.ASHLAR)
	stone.box(Vector3(0,4.96,1.61),Vector3(3.3,.32,.55),M.ASHLAR)
	for s: int in [-1,1]:
		stone.lancet(Vector3(.68*s,5.28,1.54),.94,5.68,M.PANES[district])
		stone.beam(Vector3(s*1.36,4.,1.67),Vector3(s*.84,4.95,1.67),.19,.3,M.BRONZE)
	preload("res://native/urban_art/guilds.gd").drain(stone,district)
	stone.repeat_on(body,poses,"PierMasonry",54.)
	_distant(body,district)

static func _gallery(m: M, district: int, s: int):
	# Raised east span clears the player and the full approach to the lift.
	var floor_y := 7. if district==1 and s>0 else 4.
	var tint: Color = M.PANES[district]
	m.box(Vector3(0,floor_y-.38,0),Vector3(38,.76,3.4),M.SLATE)
	for k in 4:
		var x := k*11.-16.5
		m.taper(Vector3(x,-1.3,0),floor_y+1.3,2.13,1.77,M.BASALT,M.STONE,6)
		m.taper(Vector3(x,floor_y,0),9.,1.1,.72,M.SLATE,M.STONE,6)
		m.pinnacle(Vector3(x,floor_y+9,0),1.22,5.+posmod(k+s,3))
		m.beam(Vector3(x,floor_y+1,0),Vector3(x,floor_y+5,3.8),.72,.82,M.ASHLAR,M.STONE)
	for j in 3:
		var x := j*11.-11.
		var rise := 5.5
		var y := floor_y+rise*j
		# A sawtooth profile gives the stair flight a continuous underside.
		var start := Vector3(x-4.5,y,0)
		var end := Vector3(x+4.5,y+rise,0)
		m.beam(start-Vector3.UP*.26,end-Vector3.UP*.26,.62,2.24,M.SLATE,M.STONE)
		m.box(Vector3(end.x+1.,end.y-.25,0),Vector3(2.1,.5,2.5),M.ASHLAR)
		m.beam(start+Vector3(0,1,1.1),end+Vector3(0,1,1.1),.14,.14,M.BRASS)
		m.fine_detail = true
		for k in 18:
			var a := start.lerp(end,k/18.)
			var b := start.lerp(end,(k+1.)/18.)
			var c := Vector3(a.x,b.y,0)
			m.face(a+Vector3.BACK*1.11,c+Vector3.BACK*1.11,c+Vector3.FORWARD*1.11,a+Vector3.FORWARD*1.11,M.SLATE,M.STONE)
			m.face(c+Vector3.BACK*1.11,b+Vector3.BACK*1.11,b+Vector3.FORWARD*1.11,c+Vector3.FORWARD*1.11,M.ASHLAR,14)
			m.box(c+Vector3(.036,-.023,0),Vector3(.098,.074,2.265),M.BONE)
			m.box(c+Vector3(.11,.009,0),Vector3(.034,.024,2.22),M.BRONZE,M.METAL)
			if k%3==0: m.taper(a+Vector3.BACK*1.1,1.05,.085,.07,M.BRONZE,M.METAL,4)
		m.fine_detail = false
		if j!=1:
			var p := Vector3(x,floor_y+3.,-2.)
			m.box(p,Vector3(10,7.,.5),M.BASALT)
			for i in 3:
				m.lancet(p+Vector3((i-1)*2.6,-2.9,.28),2.,5.+float(i==1),tint)
	# The landing springs from the stair tower into the newel house.
	m.box(Vector3(17,floor_y+16.18,-6.4),Vector3(3.,.65,13.),M.SLATE)
	for dx: int in [-1,1]:
		m.beam(Vector3(17+dx,floor_y+15.92,-1),Vector3(17+dx,floor_y+9.,-10),.71,.94,M.ASHLAR,M.STONE)

static func _sanctum(m: M, district: int):
	# A fan of chapels, an open bell lantern and the broken astrolabe.
	var center := Vector3(0,14,-42)
	var tint: Color = M.PANES[district]
	for s: int in [-1,1]:
		var h := 16.+district*4.+(7. if district==2 and s>0 else 0.)
		var foot := Vector3(s*6.7,-11,-43)
		m.taper(foot,11.,3.61,3.42,M.BASALT)
		m.box(foot+Vector3.UP*(11.+h*.5),Vector3(5.1,h,5.),M.SLATE)
		m.pinnacle(foot+Vector3.UP*(11.+h),3.9,9.+district*2.)
		for x: int in [-1,1]:
			var pillar := Vector3(s*6.7+x*2.22,0,-40.4)
			m.taper(pillar,h,.63,.34,M.ASHLAR,M.STONE,5)
			m.pinnacle(pillar+Vector3.UP*h,.75,4.)
			m.lancet(Vector3(s*6.7+x*.93,2,-40.43),1.44,h*.56,tint)
		m.beam(Vector3(s*2.9,6,-31),Vector3(s*6.5,13,-43),.86,.86,M.ASHLAR,M.STONE)
		m.box(Vector3(s*6.7,h*.74,-40.42),Vector3(5.64,.53,.94),M.BRONZE,M.METAL)
	if district==0:
		m.box(center,Vector3(9.,8.4,1.2),M.BASALT)
		m.rose(center+Vector3.BACK*.64,4.,tint,16)
		for j in 7:
			var p := center+Vector3((j-3)*1.26,4.2,0)
			m.pinnacle(p,.83,9.-absf(j-3)*1.8,M.SLATE)
	elif district==1:
		m.box(center+Vector3.UP*5,Vector3(11,.78,4.),M.ASHLAR)
		m.pinnacle(center+Vector3.UP*5.39,5.,17.)
		m.taper(center+Vector3.UP*3,2.,.21,.21,M.BRONZE,M.METAL)
		m.taper(center,3.,1.55,1.02,M.BRONZE,M.METAL,12)
		m.taper(center-Vector3.UP,.99,2.24,1.55,M.BRASS,M.METAL,12)
		m.taper(center-Vector3.UP*1.86,.92,.24,.49,tint,M.LIGHT)
	else:
		for i in 3:
			var p := center+Vector3(0,2.,i*.45)
			var r := 5.-i*1.42
			for j in 2:
				var angle := j*PI+i*.74
				m.wheel(p,r,.45,M.BRONZE,M.METAL,14,2.69,angle)
				m.wheel(p+Vector3.BACK*.04,r-.15,.13,tint,M.LIGHT,14,2.69,angle)
		for j in 7:
			var p := center+Vector3.UP*2.+m.radial(j*TAU/7.)*6.6
			m.box(p,Vector3(.81,2.61,.94),M.ASHLAR,M.STONE,Basis(Vector3.BACK,j*TAU/7.-PI*.5))

# Solid parapet core is supplied by gameplay. Face it on both sides and
# key the deck to tapered piers, with a second cable only on opening spans.
static func span(m: M, length: float, half: float, top: float, suspended: bool):
	var frame := m.pose
	var bays := ceili(length/2.78)
	var step := length/bays
	var depth := minf(8.,length*.26)
	for s: int in [-1,1]:
		m.pose = frame*Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(s*half,0,0))
		m.box(Vector3(0,top,.095),Vector3(length,.16,.48),M.ASHLAR)
		m.box(Vector3(0,-.91,0),Vector3(length,.47,.72),M.SLATE)
		m.box(Vector3(0,top-.12,.089),Vector3(length,.085,.428),M.BRONZE,M.METAL)
		# Seat the openwork on a continuous inner shoe, flush with the posts.
		m.fine_detail = true
		m.box(Vector3(0,.1,.297),Vector3(length,.088,.084),M.IRON,M.METAL)
		m.fine_detail = false
		var a := Vector3(-length*.5,-1.04-depth,0)
		var line := Vector3(-length*.5,5.,0)
		for j in range(bays+1):
			var t := 2.*j/bays-1.
			var x := length*.5*t
			var p := Vector3(x,-1.04-depth*(1.-sqrt(maxf(0.,1.-t*t))),0)
			var cable := Vector3(x,top+.58+(4.42-top)*t*t,0)
			if j:
				m.beam(a,p,.62,.74,M.SLATE,M.STONE)
				if suspended: m.beam(line,cable,.114,.114,M.BRONZE)
			if j==0 or j==bays:
				var foot := Vector3(x,-depth-4.6,0)
				m.taper(foot,depth+4.,1.19,.92,M.SLATE,M.STONE,6)
				if suspended:
					m.taper(Vector3(x,-.71,0),5.74,.41,.215,M.SLATE,M.STONE,6)
					m.pinnacle(line if j==0 else cable,.48,2.04)
			m.fine_detail = true
			if absf(t)>.61 and absf(t)<.99:
				m.jamb((p+Vector3(x,-1.,0))*.5,Vector3(.28,-1.-p.y,.6),M.ASHLAR)
			var shoe := Vector3(x,top,0)
			if suspended and j and j<bays:
				m.taper(shoe,cable.y-top,.052,.046,M.IRON,M.METAL,5)
				m.taper(cable-Vector3.UP*.09,.17,.094,.099,M.BRASS,M.METAL,5)
			m.box(Vector3(x,(top-.63)*.5,.06),Vector3(.196,top+.72,.485),M.IRON,M.METAL)
			for y: float in [.11,top-.31]:
				m.taper(Vector3(x,y,.293),.078,.073,.057,M.BRASS,M.METAL,5)
			if j:
				var centre := Vector3(x-step*.5,top*.47,.32)
				m.wheel(centre,top*.302,.046,M.BRONZE,M.METAL,10)
				for sign_x: int in [-1,1]:
					var anchor := Vector3(x-step*.5+sign_x*step*.47,.1,.32)
					m.strip(anchor,centre+Vector3(sign_x*.16,top*.22,0),.059,Vector3.BACK,M.BRONZE)
			m.fine_detail = false
			a = p
			line = cable
	m.pose = frame
	for j in bays:
		m.box(Vector3(0,-.996,step*(j+.5)-length*.5),Vector3(half*2.,.33,.39),M.SLATE)

static func deck(body: Node3D, length: float, half: float, at: Vector3, across := false):
	var m := M.new()
	m.pose = Transform3D(Basis(Vector3.UP,PI*.5 if across else 0.),at)
	span(m,length,half,1.4 if across else .98,true)
	var detail:=M.place(body,m.bake(),"Suspension",116.)
	# The thin deck used to lose both spandrels at 116 m. The new
	# silhouette is a child of the *moving* bridge, never of the bed.
	var far:=M.new()
	far.pose=m.pose
	var depth:=minf(8.,length*.26)
	for side:int in [-1,1]:
		var x:=Vector3.RIGHT*half*side
		var outward:=Vector3.RIGHT*side
		var last:=x+Vector3(0,-1.04-depth,-length*.5)
		var line:=x+Vector3(0,5.,-length*.5)
		for j in 9:
			var t:=j*.25-1.
			var z:=length*.5*t
			var p:=x+Vector3(0,-1.04-depth*(1.-sqrt(maxf(0.,1.-t*t))),z)
			var cable:=x+Vector3(0,2.+3.*t*t,z)
			if j:
				far.strip(last,p,.91,outward,M.SLATE,M.STONE)
				far.strip(line,cable,.25,outward,M.BRONZE)
			if j==0 or j==8:
				far.taper(p-Vector3.UP*3.,depth+9.15,1.28,.39,M.SLATE,M.STONE,5)
			elif absf(t)>.4: far.strip(p,cable,.37,outward,M.ASHLAR,M.STONE)
			last=p
			line=cable
	far.cluster(body,"SpanProfile",[detail],94.,0.)

static func _distant(body: Node3D, district: int):
	# Keep the court's open bays, stepped skyline and the portal silhouette.
	var m := M.new()
	for s: int in [-1,1]:
		for j in 4:
			var h := preload("res://native/horizon/parcel.gd").pier(district,s,j).extent.y
			var p := Vector3(s*17.,h,5.+11.*j)
			m.taper(p-Vector3.UP*.48,.97,2.74,2.8,M.ASHLAR,M.STONE,6)
			m.taper(p+Vector3.UP*.49,7.91,2.8,.03,M.BASALT,M.STONE,6)
		m.pose = Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(s*17.,0,21.5))
		for j in 3:
			var crown := Vector3(j*11.-11.,12.6,0)
			for side: int in [-1,1]:
				m.beam(crown+Vector3(side*4.1,-6.8,0),crown,.89,2.5,M.SLATE,M.STONE)
		var rise:=7. if district==1 and s>0 else 4.
		m.box(Vector3(0,rise-.38,-4),Vector3(38.,.76,3.4),M.SLATE)
		for k in 4:
			m.taper(Vector3(k*11.-16.5,-1.3,-4),rise+1.3,2.13,1.77,M.BASALT,M.STONE,6)
		m.beam(Vector3(-16.5,rise,-4),Vector3(16.5,rise+16.2,-4),1.12,2.68,M.SLATE,M.STONE)
		m.box(Vector3(17,rise+16.18,-10.4),Vector3(3,.65,13.),M.SLATE)
		m.pose = Transform3D.IDENTITY
		var h := 16.+district*4.+(7. if district==2 and s>0 else 0.)
		var foot := Vector3(s*6.7,0,-43)
		m.taper(foot-Vector3.UP*11,h+11.,3.5,3.5,M.SLATE,M.STONE,4)
		m.pinnacle(foot+Vector3.UP*h,3.9,9.+district*2.)
		m.panel(foot+Vector3(0,8,2.53),2.,9.,M.PANES[district],M.LIGHT)
		m.beam(Vector3(s*3,5,-31),Vector3(0,9.5,-31),.81,1.62,M.ASHLAR,M.STONE)
	if district==1:
		m.pinnacle(Vector3(0,19.3,-42),5.,17.)
	else:
		m.wheel(Vector3(0,14,-42),4.,.69,M.PANES[district],M.LIGHT,12)
	Transepts.course(m,district,true)
	m.cluster(body,"DistantCloister",[body.get_node("CourtArcades"),body.get_node("HighCloister")],84.,0.)
