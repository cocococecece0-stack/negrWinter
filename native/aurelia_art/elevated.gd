extends RefCounted
## Profiled precast portal, bearings and twin running rails on a continuous
## trough. Local origin is the same guide axis as the original moving consist.
const K = preload("res://native/architecture_mesh.gd")
const INK := Color("333c42")
const OX := Color("736356")
const STONE := Color("a49e90")
const ZINC := Color("aab7ba")
const BRASS := Color("dc9a44")
const COOL := Color("c9edff")

static func beam_section(m: K, poly: Array, half: float, c: Color, finish: int):
	for i in poly.size():
		var p: Vector2 = poly[i-1]
		var q: Vector2 = poly[i]
		var a := Vector3(p.x,p.y,-half)
		var b := Vector3(q.x,q.y,-half)
		var run := Vector3.BACK*half*2.
		m.face(a,b,b+run,a+run,c,finish)

static func span() -> Mesh:
	var m := K.new()
	m.lod_error = .097
	var foot := [Vector2(-.74,-1),Vector2(.74,-1),Vector2(1,-.76),Vector2(1,.76),Vector2(.74,1),Vector2(-.74,1),Vector2(-1,.76),Vector2(-1,-.76)]
	var last := []
	for level in [Vector3(.53,-.09,.643),Vector3(.53,.43,.643),Vector3(.407,.64,.52),Vector3(.42,5.23,.53),Vector3(.62,5.66,.57),Vector3(2.22,6.53,.63),Vector3(2.26,6.96,.64)]:
		var row := []
		for p in foot: row.append(Vector3(p.x*level.x,level.y,p.y*level.z))
		if not last.is_empty():
			for k in 8: m.face(last[k-1],row[k-1],row[k],last[k],STONE if level.y>.64 else OX,K.STONE)
		last = row
	# Flag only the cast-in-place shaft for rain streaks. Other joinery and
	# the moving coach use the same shader and keep their previous finish.
	for j in m.finishes.size():
		m.finishes[j].y = 1.
	# Close the cap, including the chamfered wings.
	for i in 3: m.face(last[i],last[7-i],last[6-i],last[i+1],STONE,K.STONE)
	for s in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,PI if s<0. else 0.),Vector3(1.39*s,0,0))
		m.box(Vector3(0,7.057,0),Vector3(.88,.213,.87),INK,K.METAL)
		beam_section(m,[Vector2(-.411,7.14),Vector2(.411,7.14),Vector2(.411,7.31),Vector2(.094,7.424),Vector2(.094,7.805),Vector2(.446,7.85),Vector2(.446,7.99),Vector2(-.446,7.99),Vector2(-.446,7.85),Vector2(-.094,7.805),Vector2(-.094,7.424),Vector2(-.411,7.31)],10.,INK,K.METAL)
		m.box(Vector3(0,8.24,0),Vector3(.159,.22,20),ZINC,K.METAL)
		m.box(Vector3(.52,8.255,0),Vector3(.17,.339,20),OX,K.METAL)
		m.fine_detail = true
		# Half-splice at each end, clamped around the web between flanges.
		for end in [-1.,1.]:
			var center := Vector3(.112,7.61,end*9.752)
			m.box(center,Vector3(.056,.312,.475),OX,K.METAL)
			for dz in [-.137,.137]:
				for y in [-.089,.089]:
					m.box(center+Vector3(.043,y,dz),Vector3(.041,.065,.065),ZINC,K.METAL)
			m.box(Vector3(.0,7.137,end*9.973),Vector3(.841,.053,.049),ZINC,K.METAL)
		# Elastomer bearing shims on the cap, recessed from the rail guide.
		for y in [6.998,7.086]:
			m.box(Vector3(0,y,0),Vector3(.917,.024,.909),ZINC,K.METAL)
		m.box(Vector3(.587,7.89,0),Vector3(.13,.091,20),ZINC,K.METAL)
		for j in 5:
			var p := Vector3(.116,7.47,-8.+j*4)
			m.beam(p,p+Vector3(.506,.417,0),.083,.082,OX)
			m.box(p+Vector3(.014,.108,0),Vector3(.053,.45,.48),OX,K.METAL)
			for z in [-.16,.16]:
				m.box(p+Vector3(.046,.232,z),Vector3(.039,.058,.058),ZINC,K.METAL)
		m.fine_detail = false
	m.pose = Transform3D.IDENTITY
	m.box(Vector3(0,8.064,0),Vector3(4.03,.171,20.),STONE,K.STONE)
	for z in [-8.,-4.,0.,4.,8.]:
		m.beam(Vector3(-1.28,7.711,z),Vector3(1.28,7.711,z),.18,.27,OX)
	m.box(Vector3(-.387,2.914,0),Vector3(.132,5.78,.183),INK,K.METAL)
	for h in [1.,3.,5.]: m.box(Vector3(-.418,h,0),Vector3(.109,.064,.34),ZINC,K.METAL)
	# Conduit inspection cover, flange and anchors on the pedestrian face.
	m.fine_detail = true
	m.box(Vector3(-.486,1.56,0),Vector3(.111,.62,.37),INK,K.METAL)
	m.box(Vector3(-.55,1.56,0),Vector3(.024,.56,.32),OX,K.METAL)
	for h in [1.34,1.78]:
		for z in [-.123,.123]:
			m.box(Vector3(-.571,h,z),Vector3(.022,.034,.034),ZINC,K.METAL)
	m.fine_detail = false
	return m.bake()

static func coach(access := false) -> Mesh:
	var m := K.new()
	m.lod_error = .064
	# Shoulder rolls into the roof. End hoops taper into the windshield.
	var half := [Vector2(0,-1.42),Vector2(1.39,-1.42),Vector2(1.793,-1.21),Vector2(1.926,-.88),Vector2(1.96,-.417),Vector2(1.895,.949),Vector2(1.72,1.29),Vector2(1.34,1.48),Vector2(.73,1.58),Vector2(0,1.58)]
	for s in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,PI if s<0 else 0.),Vector3.ZERO)
		var last := []
		var rings := [-5.82,-5.45,-4.85,4.85,5.45,5.82]
		if access: rings = [-5.82,-5.45,-4.85,-.9,.9,4.85,5.45,5.82]
		for z in rings:
			var row := []
			var taper := maxf(0.,absf(z)-4.85)
			for p in half: row.append(Vector3(p.x*(1.-.224*taper*taper),p.y*(1.-.145*taper),z-signf(z)*maxf(p.y,0.)*.37*taper))
			if not last.is_empty():
				for i in range(1,half.size()):
					if access and z> -4.85 and z<=4.85:
						if i==5: continue # Real side glazing in the passenger coach.
						if s<0. and z==.9 and i>=2 and i<=4: continue
					var glass := i==5
					m.face(last[i-1],last[i],row[i],row[i-1],INK if glass or i<3 else (BRASS if i==4 else ZINC),K.GLASS if glass else K.PAINT)
			last = row
		for j in range(1,half.size()):
			var a: Vector3 = last[j-1]
			var b: Vector3 = last[j]
			if absf(a.y-b.y)<.001: continue
			m.face(Vector3(0,a.y,a.z),a,b,Vector3(0,b.y,b.z),INK if j==5 else ZINC,K.GLASS if j==5 else K.PAINT)
		for k in range(-3,4):
			if access and s<0. and k==0: continue
			var z := 1.536*k
			m.beam(Vector3(1.965,-.48,z),Vector3(1.903,.995,z),.095,.115,INK)
			if abs(k)==2:
				for off in [-.59,.59]:
					m.beam(Vector3(1.943,-.91,z+off),Vector3(1.924,1.03,z+off),.052,.067,ZINC)
				m.box(Vector3(1.946,-.67,z),Vector3(.058,.492,1.13),ZINC,K.PAINT)
		m.box(Vector3(.972,-.702,5.838),Vector3(.588,.086,.045),COOL if s>0 else Color("ff5036"),K.LIGHT)
		m.box(Vector3(0,-1.532,3.17),Vector3(3.02,.41,1.69),INK,K.METAL)
		m.fine_detail = true
		for j in 9:
			m.box(Vector3(.44,1.598,j*.152-1.6),Vector3(.762,.08,.088),INK,K.METAL)
		m.fine_detail = false
	return m.bake()

static func station() -> Mesh:
	var m := K.new()
	m.lod_error = .078
	# Clad the original accessible stop at -11,26 without spanning its entrance.
	m.pose = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-7.671,0,26))
	m.jamb(Vector3(0,3.37,0),Vector3(6.72,.46,.137),INK,K.METAL)
	m.lettering("A    /    EXCHANGE",Vector3(0,3.39,.08),4.33,.276,COOL)
	for z in [-2.97,2.97]:
		m.taper(Vector3(z,-.09,-.67),3.344,.113,.091,ZINC,K.METAL)
		m.beam(Vector3(z,2.24,-.67),Vector3(z,3.2,0),.087,.09,ZINC)
	# Suspended ribs over the accessible street entrance. +Z faces the
	# plaza. The lowest edge is 2.96 m clear of the pavement.
	for j in 7:
		var x:=j*1.04-3.12
		m.beam(Vector3(x,3.08,-.66),Vector3(x,3.29,1.54),.073,.11,ZINC)
		if j==6: break
		var a:=Vector3(x+.04,3.11,-.66)
		var b:=a+Vector3.RIGHT*.962
		var rise:=Vector3(0,.21,2.20)
		m.face(a,a+rise,b+rise,b,Color("526979"),K.GLASS)
		m.face(a,b,b+rise,a+rise,Color("647575"),K.GLASS)
	m.box(Vector3(0,3.286,1.538),Vector3(6.4,.133,.126),BRASS,K.METAL)
	for side:float in [-1.,1.]:
		m.box(Vector3(2.32*side,3.022,.48),Vector3(.063,.085,1.41),COOL,K.LIGHT)
	m.pose = Transform3D(Basis.IDENTITY,Vector3(-13.34,0,26))
	m.box(Vector3(0,8.234,0),Vector3(2.38,.43,19.6),STONE,K.STONE)
	m.box(Vector3(1.,8.458,0),Vector3(.202,.019,19.59),BRASS,K.PAINT)
	m.box(Vector3(.089,11.863,0),Vector3(2.613,.146,19.94),ZINC,K.METAL,Basis(Vector3.BACK,.083))
	for i in range(-4,5):
		var z := 2.4*i
		var a := Vector3(-1.063,8.36,z)
		m.beam(a,a+Vector3.UP*3.429,.116,.102,INK)
		m.beam(a+Vector3.UP*2.478,a+Vector3(2.,3.575,0),.108,.109,OX)
		if i<4: m.box(a+Vector3(0,1.41,1.2),Vector3(.055,2.67,2.343),Color("637b83"),K.GLASS)
		if i%2==0:
			m.box(a+Vector3(1.21,3.366,1.),Vector3(.12,.079,1.86),COOL,K.LIGHT)
	for x in [-.72,.77]: m.beam(Vector3(x,7.99,-9.79),Vector3(x,7.99,14.12),.206,.29,INK)
	for z in [-6.,14.]:
		m.beam(Vector3(0,7.97,z),Vector3(2.64,5.86,z),.35,.37,INK)
		m.beam(Vector3(-.94,7.91,z),Vector3(3.44,7.91,z),.231,.34,OX)
	return m.bake()

static func build(chapter, train: Node3D):
	var track := MultiMesh.new()
	track.transform_format = MultiMesh.TRANSFORM_3D
	track.mesh = span()
	track.instance_count = 23
	for i in 23:
		track.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(-10,0,i*20-220)))
	var piers := MultiMeshInstance3D.new()
	piers.name = "Guideway"
	piers.multimesh = track
	chapter.skyline.batches.guideway = track
	piers.material_override = chapter.art.lobby
	chapter.add_child(piers)
	var platform := K.place(chapter,station(),"ExchangePlatform",138.)
	platform.material_override = chapter.art.lobby
	platform.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var unit := coach()
	for i in 4:
		var cab := K.place(train,coach(true) if i==1 else unit,"Express",248.)
		cab.material_override = chapter.art.lobby
		cab.position.z = i*12.
		cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if i==1: chapter.exchange.install(chapter,cab)
