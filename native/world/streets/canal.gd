extends RefCounted
## Low shophouse ranges on the yard side of a real lot. The old parcel
## still owns its address, roof plan, RNG sequence and water reflection.
const P=preload("res://native/horizon/parcel.gd")
const K=preload("res://native/architecture_mesh.gd")
const Bays=preload("res://native/urban_art/bays.gd")
const Join=preload("river_craft.gd")
const RUBY=Color("813d33")
const PLASTER=Color("c7b896")
const TEAK=Color("664535")
const TILE=Color("355451")
const DARK=Color("303737")
const SEA=Color("709190")
const SALT=Color("928982")
const PITCH=3.15
const DEPTH=6.35
const WIDTH=18.4

static func fit(r:P.Lot,key:Vector2i)->Array:
	# Retain the lock, ferry hall, express, garden pavilion and shipyard.
	if key.x==120 or r.kind!=P.Use.SOLID: return []
	var normal:=Vector3(0,0,signf(r.base.z))
	var rot:=Basis(Vector3.UP,atan2(normal.x,normal.z))
	var at:=r.position()+normal*(r.extent.z*.5-.06)-Vector3.UP*.09
	if key.y==0:
		# The two outer bays of the existing gallery have the head
		# clearances for a curved canopy, never the ferry slot.
		return [15,Transform3D(Basis(Vector3.UP,PI)*rot,r.position()-normal*10.-Vector3.UP*.09)]
	var existing:=Bays.bay(key,r.id.z,r.kind,r.position(),r.extent)
	if existing and existing[1].basis.z.dot(normal)>.05: return []
	if key.y>=2:
		return [16,Transform3D(rot,at)] if r.frontage%2==1 else []
	if (r.seed&3)==3: return []
	var floors:=2+int((key.y+key.x+r.frontage)&1)
	return [11+floors,Transform3D(rot,at)]

static func seat(body:StaticBody3D,r:P.Lot):
	var order:=fit(r,Vector2i(r.id.x,r.id.y))
	if not order or order[0]>14: return
	var storeys:int=order[0]-11
	var height:=PITCH*storeys
	var shape:=BoxShape3D.new()
	shape.size=Vector3(WIDTH,height,DEPTH)
	var pose:Transform3D=order[1]
	pose.origin-=body.position
	var id:=body.create_shape_owner(body)
	body.shape_owner_set_transform(id,pose.translated_local(Vector3(0,height*.5,DEPTH*.5)))
	body.shape_owner_add_shape(id,shape)
	body.set_meta("lane_units",body.get_meta("lane_units",0)+1)

static func profile(t:float,u:float,w:float,d:float,h:float)->Vector3:
	# Concave tiled pitch. Flare only the eave return at its two ends.
	var rise:=2.06*pow(1.-t,2.)+.9*pow(absf(u),4.)*(.18+.82*t)
	return Vector3(u*(w+.67*t),h+rise,d*t)

static func eave(m:K,h:float,w:float,d:float,lod:int):
	var steps:=[10,6,4][lod] as int
	var courses:=[4,2,1][lod] as int
	for j in steps:
		var s:=2./steps
		var u:=s*j-1.
		for i in courses:
			var t:=i/float(courses)
			var k:=(i+1.)/courses
			var a:=profile(t,u,w,d,h)
			var b:=profile(k,u,w,d,h)
			var c:=profile(k,u+s,w,d,h)
			var f:=profile(t,u+s,w,d,h)
			m.face(a,b,c,f,TILE,K.TILE)
			if not lod:
				m.strip(a+Vector3.UP*.023,b+Vector3.UP*.023,.092,Vector3.UP,SEA,K.TILE)
			if i==courses-1:
				m.face(b-Vector3.UP*.21,c-Vector3.UP*.21,c,b,TEAK,K.ASH)
				if lod==0: m.beam(b,c,.078,.11,TILE)
			if j in [0,steps-1]:
				var left:=a if not j else c
				var right:=b if not j else f
				var foot:=Vector3(left.x,h-.22,left.z)
				var toe:=Vector3(right.x,h-.22,right.z)
				m.face(foot,toe,right,left,PLASTER,K.STONE)
				if not lod: m.beam(left,right,.14,.17,DARK)
		if not lod:
			m.beam(profile(.92,u,w,d,h)-Vector3.UP*.2,profile(1.,u,w,d,h)-Vector3.UP*.14,.15,.12,RUBY,K.ASH)

static func shade(m:K,y:float,z:float,lod:int):
	var last:=Vector3(-9.6,y+.71,z)
	for j in 8:
		var a:=(j-4)*2.4
		var b:=a+2.4
		var p:=Vector3(a,y+.49*pow(absf(a/9.6),4.),z+1.52)
		var q:=Vector3(b,y+.49*pow(absf(b/9.6),4.),z+1.52)
		var next:=Vector3(b,y+.71,z)
		m.face(last,p,q,next,TILE,K.TILE)
		m.face(p-Vector3.UP*.19,q-Vector3.UP*.19,q,p,TEAK,K.ASH)
		if not lod:
			m.beam(Vector3(a,y-.42,z-.04),p-Vector3.UP*.12,.135,.145,RUBY)
			m.beam(Vector3(a,y-.17,z),p-Vector3.UP*.16,.107,.13,TEAK)
			if j in [1,3,6]:
				var bulb:=p+Vector3(0,-.89,-.25)
				m.taper(bulb,.57,.167,.21,SEA if j==3 else Color("b75b40"),K.PAINT,8)
				m.taper(bulb+Vector3.UP*.55,.07,.21,.057,TEAK,K.ASH,8)
				m.taper(bulb+Vector3.UP*.62,.23,.016,.016,TEAK,K.METAL,5)
		last=next

static func mesh(m:K,style:int,lod:int):
	if style==15:
		shade(m,4.82,0.,lod)
		if lod==0:
			for x in [-9.46,-4.8,0.,4.8,9.46]:
				Join.bracket(m,Vector3(x,4.71,.36),style)
		if lod<2:
			for j in 5:
				var t:=Vector3(-8.+j*4.,4.54,.13)
				m.jamb(t,Vector3(2.75,.68,.17),RUBY,K.ASH)
				if lod==0:
					for dx in [-1.,1.]: m.box(t+Vector3(dx*1.27,.0,.15),Vector3(.065,.74,.1),PLASTER,K.METAL)
		return
	if style==16:
		m.box(Vector3(0,6.1,.69),Vector3(21.,1.67,1.52),SALT,K.METAL)
		m.box(Vector3(0,7.01,.88),Vector3(21.37,.167,2.24),DARK,K.OXIDE)
		if lod==0:
			for j in 7:
				m.jamb(Vector3(3.*j-9.,5.319,1.58),Vector3(2.82,.133,.183),RUBY,K.OXIDE)
				m.box(Vector3(3.*j-9.,6.886,1.61),Vector3(.782,.076,.19),PLASTER,K.PAINT)
		if lod<2:
			for j in 7:
				var p:=Vector3(j*3.-9.,6.12,1.47)
				m.jamb(p,Vector3(2.88,1.11,.21),SEA,K.GLASS)
				m.beam(p+Vector3(-1.45,-.61,.21),p+Vector3(1.45,.61,.21),.17,.21,DARK)
				if not lod:
					m.beam(p+Vector3(-1.42,-1.57,-1.48),p+Vector3(-1.42,-.83,.1),.19,.24,RUBY)
					for dx in [-.52,.52]: m.jamb(p+Vector3(dx,0,.15),Vector3(.081,1.12,.09),DARK,K.OXIDE)
		return
	var n:=style-11
	var h:=PITCH*n
	m.box(Vector3(0,h*.5,DEPTH*.5),Vector3(WIDTH,h,DEPTH),PLASTER if n==2 else SALT,13)
	eave(m,h+.04,WIDTH*.5,DEPTH+.84,lod)
	if lod==2:
		# Return visible timber bands on the previous blank far end wall.
		for i in n:
			m.jamb(Vector3(0,1.77+PITCH*i,DEPTH),Vector3(17.4,1.54,.21),DARK,K.GLASS)
		return
	Join.ridge(m,h,WIDTH*.5,lod)
	shade(m,3.08,DEPTH,lod)
	m.jamb(Vector3(0,.265,DEPTH),Vector3(WIDTH+.21,.53,.37),SALT,K.STONE)
	for level in n:
		var y:=PITCH*level
		m.box(Vector3(0,y+3.,DEPTH+.12),Vector3(WIDTH+.34,.23,.56),TEAK,K.ASH)
		for j in 7:
			var x:=(j-3)*2.98
			m.jamb(Vector3(x,y+1.55,DEPTH+.16),Vector3(.21,3.09,.49),RUBY if n==2 else TEAK,K.ASH)
			if j==6: continue
			var p:=Vector3(x+1.49,y+1.79,DEPTH+.046)
			m.jamb(p,Vector3(2.83,1.93,.086),SEA if (j+level)%4==0 else DARK,K.GLASS)
			if not lod:
				for dx in [-.88,0.,.88]:
					m.jamb(p+Vector3(dx,0,.12),Vector3(.058,1.96,.14),TEAK,K.ASH)
				for dy in [-1.,.61]:
					m.jamb(p+Vector3(0,dy,.15),Vector3(2.78,.081,.21),TEAK,K.ASH)
				if level==0 and j in [1,4]:
					Join.lattice(m,p+Vector3(0,.23,.218),.381)
				if level==n-1 and j%2==0:
					Join.bracket(m,Vector3(x,y+2.59,DEPTH+.29),j+n)
				if level>0 and j%2==0:
					m.box(p+Vector3(0,-.77,.45),Vector3(2.89,.46,.15),RUBY,K.ASH)
					m.box(p+Vector3(0,-.5,.45),Vector3(2.94,.081,.22),TEAK,K.ASH)

# Paired timber booms project from the two masonry bank returns. The
# opening is above the live 14 m crossing, not the fixed roadway at X=0.
const Joinery=preload("res://native/xinhai_joinery.gd")
const Pier=preload("res://native/xinhai_port.gd")
# The optical table and collision still describe the same six stepped
# plates. Street-facing tiers follow the actual canal setback and lot height.
static func terraces(r:P.Lot,key:Vector2i)->Array:
	if r.kind!=P.Use.SOLID or key==P.CENTERS[9]: return []
	var row:=absi(key.y)
	var style:=21 if row==0 else (22 if row==1 or (row==2 and r.floors<15) else 23)
	var side:=-signf(r.base.z)
	if row>0: side=-signf(key.y)
	var yaw:=Basis(Vector3.UP,PI if side<0 else 0.)
	var at:=r.position()+Vector3(0,r.extent.y-.09,side*9.82)
	return [style,Transform3D(yaw,at)]

static func sky_court(m:K,style:int,lod:int):
	# River cornices turn up at each end, then flatten into shaded
	# balconies and the staggered copper sunbreaks of the outer range.
	var jade:=Color("426462")
	var bronze:=Color("ab8059")
	if style==21:
		for level in 2:
			var h:=-2.12-level*9.45
			eave(m,h,12.67,2.05,lod)
			m.box(Vector3(0,h-.47,.35),Vector3(25.55,.86,1.),TEAK,K.ASH)
			if lod==2: continue
			for j in 7:
				var foot:=Vector3(j*4.-12.,h-.91,.71)
				m.beam(foot,foot+Vector3(0,.68,1.24),.21,.25,RUBY,K.ASH)
				if not lod: Join.bracket(m,foot,level)
				if j%3==1: m.jamb(foot+Vector3(0,-.07,.53),Vector3(1.86,.12,.18),bronze,K.METAL)
		return
	var count:=3 if style==22 else 2
	for i in count:
		var h:=-.19-i*6.3
		var x:=(1. if i%2==0 else -1.)*(2.48 if style==22 else 5.18)
		var width:=19.6 if style==22 else 14.2
		var end:=Vector3(x,h,.8)
		m.box(end,Vector3(width,.49,2.13),jade if style==22 else bronze,K.METAL)
		m.jamb(end+Vector3(0,.77,.82),Vector3(width-.27,1.18,.16),DARK if style==22 else SEA,K.GLASS)
		if lod==2: continue
		m.box(end+Vector3(0,1.42,.85),Vector3(width+.11,.093,.28),bronze,K.METAL)
		for j in 6:
			if lod==1 and j in [1,3]: continue
			var p:=end+Vector3(width*(j*.2-.5),.0,.88)
			m.jamb(p+Vector3.UP*.74,Vector3(.113,1.36,.21),TEAK if style==22 else DARK,K.METAL)
			if style==22 and not lod: m.beam(p,p+Vector3(.0,-.95,-1.64),.155,.19,TEAK,K.ASH)
	if style==23:
		for i in 3:
			var root:=Vector3(8.8-1.53*i,-13.2,.47)
			var high:=Vector3.UP*(17.96-1.78*i)
			m.box(root+high*.5,Vector3(.58,high.y,1.24),jade,K.METAL)
			m.beam(root+high,root+high+Vector3(-2.21,-.74,-2.75),.42,.54,bronze)

static func gate(body:StaticBody3D,port:int,axis:float):
	var m:=Joinery.new()
	m.lod_error=.092
	var reach:=Pier.BERTH*.72
	var paint:=RUBY if port in [0,1] else TILE
	var top:=4.1+.18*port
	for bank:float in [-1.,1.]:
		m.pose=Transform3D(Basis(Vector3.UP,PI if bank>0 else 0.),Vector3(axis,0,bank*10.18))
		var out:=10.18-reach
		for hand:float in [-1.,1.]:
			var p:=Vector3(hand*3.91,-.1,0)
			m.taper(p,1.19,.39,.29,SALT,K.STONE,8)
			m.taper(p+Vector3.UP*1.16,top-.33,.24,.17,paint,K.PAINT,8)
			m.beam(p+Vector3.UP*1.26,p+Vector3(0,top,out),.27,.3,TEAK)
			m.beam(p+Vector3.UP*top,p+Vector3(0,top,out+.3),.33,.32,paint)
			m.beam(p+Vector3.UP*(top+.72),p+Vector3(0,top+.19,out),.12,.12,DARK)
			m.fine_detail=true
			for y:float in [1.23,top,top+.69]: m.taper(p+Vector3.UP*y,.09,.24,.24,DARK,K.METAL,8)
			m.fine_detail=false
		for i in 12:
			var a:=i*PI/12.
			var b:=(i+1)*PI/12.
			var v:=Vector3(3.91*cos(a),top+1.78*sin(a),out)
			var w:=Vector3(3.91*cos(b),top+1.78*sin(b),out)
			m.beam(v,w,.34,.45,paint)
			m.fine_detail=true
			m.beam(v+Vector3.UP*.21,w+Vector3.UP*.21,.092,.51,TEAK)
			if i in [2,10]:
				m.beam(v,v-Vector3.UP*.49,.043,.042,DARK)
				preload("res://native/xinhai_quay_ref.gd").lantern(m,v-Vector3.UP*.96,port%2==0,.87)
			m.fine_detail=false
		m.beam(Vector3(-3.91,top,0),Vector3(3.91,top,0),.26,.28,DARK)
	var piece:=Joinery.place(body,m.bake(),"FerryRibs",286.)
	piece.set_meta("slip",port)
	piece.set_meta("channel",axis)
