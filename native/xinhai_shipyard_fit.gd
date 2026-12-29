extends "res://native/xinhai_shipyard_steel.gd"
## Two benches and a parked electric forklift. Local footprint matches
## the old cargo colliders, +/-2.4 m across, +/-1.5 m in depth.
func workbench() -> ArrayMesh:
	lod_error = .036
	# Service chest, access leaves and a two-depth maintenance bench.
	box(Vector3(0,.32,-.28),Vector3(4.72,.817,2.32),BLUE,OXIDE)
	box(Vector3(0,.387,1.08),Vector3(4.67,.85,.67),RED,OXIDE)
	box(Vector3(0,.846,0),Vector3(4.77,.108,2.98),STEEL,METAL)
	for i in 4:
		var x := (i-1.5)*1.13
		for j in 3:
			var at := Vector3(x,.129+j*.238,1.416)
			box(at,Vector3(1.099,.212,.065),RED,METAL)
			box(at+Vector3(0,.044,.052),Vector3(.63,.038,.064),STEEL,METAL)
	box(Vector3(0,1.44,-.55),Vector3(4.68,1.1,1.76),BLUE,OXIDE)
	for j in 5:
		var x := (j-2)*.925
		box(Vector3(x,1.47,.34),Vector3(.897,1.03,.082),STEEL,OXIDE)
		box(Vector3(x,1.59,.394),Vector3(.53,.167,.023),WHITE,PAINT)
		box(Vector3(x+.32,1.29,.414),Vector3(.052,.267,.121),CHARCOAL,METAL)
		fine_detail = true
		for i in 4:
			box(Vector3(x,1.79+.044*i,.389),Vector3(.521,.024,.035),BLUE,METAL)
		fine_detail = false
	box(Vector3(0,2.02,-.25),Vector3(4.8,.156,2.37),BLUE,METAL)
	box(Vector3(0,1.923,.756),Vector3(3.82,.061,.085),Color("ffd997"),LIGHT)
	for k in 3:
		var a := Vector3(1.82,.905,.67+.227*k)
		tube(a+Vector3.UP*.103-Vector3.RIGHT*.45,a+Vector3.UP*.103+Vector3.RIGHT*.45,.103,STEEL)
		tube(a+Vector3.UP*.103-Vector3.RIGHT*.455,a+Vector3.UP*.103+Vector3.RIGHT*.455,.075,CHARCOAL)
	return bake()

# Cross sections of the cast rear counterweight. The cab narrows at the
# waist and the wraparound shoulders leave room for the steering axle.
func _counterweight():
	var plan := [Vector3(-.28,0,-.7),Vector3(.49,0,-.7),Vector3(.49,0,.7),
		Vector3(-.28,0,.7),Vector3(-.45,0,.625),Vector3(-.55,0,.462),
		Vector3(-.55,0,-.462),Vector3(-.45,0,-.625)]
	var sections := [Vector2(.92,.467),Vector2(1.,.612),Vector2(1.,.994),
		Vector2(.966,1.087),Vector2(.884,1.133)]
	var center := Vector3(-1.73,0,0)
	for i in plan.size():
		var a: Vector3 = plan[i]
		var b: Vector3 = plan[(i+1)%plan.size()]
		for j in range(1,sections.size()):
			var lower: Vector2 = sections[j-1]
			var upper: Vector2 = sections[j]
			var lo := center+Vector3.UP*lower.y
			var hi := center+Vector3.UP*upper.y
			face(lo+a*lower.x,hi+a*upper.x,hi+b*upper.x,lo+b*lower.x,SAFETY,OXIDE)
	var top := center+Vector3.UP*1.133
	for i in [1,3,5]:
		face(top+plan[0]*.884,top+plan[i+2]*.884,top+plan[i+1]*.884,top+plan[i]*.884,SAFETY,METAL)
	# Vent returns and a recessed towing eye below the radiator.
	for i in 6:
		var edge := Vector3(-2.287,.656+.058*i,0)
		strip(edge-Vector3.BACK*.386,edge+Vector3.BACK*.386,.031,Vector3.LEFT,CHARCOAL,METAL)
		strip(edge-Vector3.BACK*.39,edge+Vector3.BACK*.39,.023,Vector3.UP,STEEL,METAL)
	tube(Vector3(-2.22,.162,0),Vector3(-2.22,.449,0),.044,STEEL)

# Revolve the tyre shoulders, sidewall and recessed pressed-steel rim.
func _tyre(at: Vector3, side: float):
	var profile := [Vector2(.22,-.149),Vector2(.338,-.149),Vector2(.372,-.109),
		Vector2(.372,.107),Vector2(.337,.157),Vector2(.218,.157),
		Vector2(.205,.179),Vector2(.178,.174),Vector2(.144,.137),Vector2(.073,.137)]
	var axle := Vector3.BACK*side
	for i in 16:
		var angle := TAU*i/16.
		var a := Vector3.RIGHT.rotated(axle,angle)
		var b := Vector3.RIGHT.rotated(axle,angle+TAU/16.)
		for j in range(1,profile.size()):
			var inner: Vector2 = profile[j-1]
			var outer: Vector2 = profile[j]
			var lo := at+axle*inner.y
			var hi := at+axle*outer.y
			face(lo+a*inner.x,lo+b*inner.x,hi+b*outer.x,hi+a*outer.x,
				CHARCOAL if j<6 else STEEL,18 if j<6 else METAL)
		fine_detail = true
		var tread := at+a*.374
		strip(tread-axle*.104,tread+axle*.104,.033,a,Color("111519"),18)
		fine_detail = false
	wheel(at+axle*.15,axle,.079,.09,RED)
	fine_detail = true
	for j in 6:
		var nut := at+axle*.137+Vector3.UP.rotated(axle,j*TAU/6.)*.115
		tube(nut,nut+axle*.031,.019,CHARCOAL,6)
	fine_detail = false

func forklift() -> ArrayMesh:
	lod_error = .057
	# Tines point along X. A short pallet occupies the remainder of the bay.
	box(Vector3(-.8,.399,0),Vector3(2.62,.59,1.39),SAFETY,OXIDE)
	box(Vector3(-.8,.075,0),Vector3(2.69,.183,1.22),CHARCOAL,METAL)
	_counterweight()
	for side: float in [-1.,1.]:
		for x: float in [-1.68,.11]:
			var p := Vector3(x,.291,.687*side)
			_tyre(p,side)
			box(p+Vector3.UP*.423,Vector3(.984,.101,.367),SAFETY,METAL)
		# Tubular handhold, anti-slip access tread, ram and paired lift hoses.
		var z := side*.702
		var grab := Vector3(-1.348,1.02,z)
		tube(grab,grab+Vector3(.086,.596,0),.024,CHARCOAL)
		for h: float in [0.,1.]:
			var end := grab+Vector3(.086,.596,0)*h
			tube(end,end-Vector3.BACK*side*.14,.024,CHARCOAL)
		for j in 6:
			var step_at := Vector3(-1.12+.121*j,.319,z)
			strip(step_at,step_at+Vector3.BACK*side*.135,.088,Vector3.UP,STEEL)
		fine_detail = true
		# Hinge pins, cooling slots, mast clamps and reversing mirrors.
		for vent in 6:
			var slot := Vector3(-1.238+vent*.108,.579,side*.701)
			jamb(slot,Vector3(.057,.144,.014),CHARCOAL,OXIDE)
		var arm := Vector3(.106,1.935,.58*side)
		var mirror := arm+Vector3(.116,.024,.24*side)
		tube(arm,mirror,.019,BLUE,6)
		jamb(mirror,Vector3(.041,.235,.143),CHARCOAL,METAL)
		box(mirror-Vector3.RIGHT*.023,Vector3(.008,.206,.119),STEEL,GLASS)
		for h: float in [.74,1.76]:
			var clamp_at := Vector3(.422,h,.385*side)
			taper(clamp_at,.051,.086,.086,STEEL,METAL,8)
			tube(clamp_at,clamp_at+Vector3(.196,0,.061*side),.027,RED,6)
		fine_detail = false
		var ram := Vector3(.422,.47,.385*side)
		tube(ram,ram+Vector3.UP*1.34,.075,CHARCOAL)
		tube(ram+Vector3.UP*1.34,ram+Vector3.UP*1.94,.046,STEEL)
		for j in 2:
			var start := Vector3(.456,.56,side*(.24+.054*j))
			for k in 9:
				var a := (k-1)*PI/6.
				var point := Vector3(.636-.18*cos(a),2.279+.18*sin(a),start.z)
				if k==0: point = Vector3(.456,2.279,start.z)
				if k==8: point = Vector3(.816,.88,start.z)
				tube(start,point,.016,CHARCOAL,6)
				start = point
		beam(Vector3(-1.35,.84,.579*side),Vector3(-1.17,2.11,.58*side),.088,.098,BLUE)
		beam(Vector3(.22,.66,.58*side),Vector3(.093,2.11,.58*side),.088,.098,BLUE)
		var mast := Vector3(.616,-.032,side*.447)
		box(mast+Vector3.UP*1.28,Vector3(.169,2.56,.161),BLUE,OXIDE)
		tube(mast+Vector3(.12,.08,0),mast+Vector3(.12,2.541,0),.047,STEEL)
		box(Vector3(.14,2.01,.47*side),Vector3(.18,.154,.23),WHITE,GLASS)
		var tail := Vector3(-2.177,.925,.613*side)
		var outward := Vector3(-.7,0,.7*side)
		var lens := Basis(Vector3.UP,side*.785)
		box(tail,Vector3(.135,.172,.208),CHARCOAL,METAL,lens)
		box(tail+outward*.077,Vector3(.029,.105,.164),RED,PAINT,lens)
	for y: float in [.33,1.12,2.42]:
		box(Vector3(.64,y,0),Vector3(.18,.13,1.07),BLUE,METAL)
	for j in 5:
		box(Vector3(-.55,2.114,.303*(j-2)),Vector3(1.57,.087,.142),BLUE,METAL)
	taper(Vector3(-1.11,2.158,0),.171,.088,.071,SAFETY,PAINT)
	box(Vector3(-.934,.831,0),Vector3(.602,.193,.72),CHARCOAL,METAL)
	box(Vector3(-1.217,1.158,0),Vector3(.153,.669,.74),CHARCOAL,METAL,Basis(Vector3.BACK,.14))
	tube(Vector3(.03,.636,0),Vector3(-.341,1.306,0),.052,STEEL)
	for i in 10:
		var a := TAU*i/10.
		var b := a+TAU/10.
		var pivot := Vector3(-.341,1.306,0)
		beam(pivot+.212*Vector3(cos(a),.48*cos(a),sin(a)),pivot+.212*Vector3(cos(b),.48*cos(b),sin(b)),.031,.03,CHARCOAL)
	return bake()

func lift_frame() -> ArrayMesh:
	lod_error = .047
	for side in [-1.,1.]:
		var mast := Vector3(.616,-.032,side*.447)
		box(mast+Vector3(.248,.647,0),Vector3(.131,1.31,.14),CHARCOAL,METAL)
		box(mast+Vector3(.95,.068,0),Vector3(1.47,.076,.144),STEEL,METAL)
		box(mast+Vector3(.241,.702,0),Vector3(.172,.101,.232),SAFETY,PAINT)
		tube(mast+Vector3(.245,.702,-.136),mast+Vector3(.245,.702,.136),.034,STEEL)
	for y in [.183,.668,1.156]:
		box(Vector3(.866,y,0),Vector3(.093,.061,.947),CHARCOAL,METAL)
	return bake()

func bundle() -> ArrayMesh:
	lod_error = .061
	# Bind all four rolls to the pallet. Both runners clear the tine slots.
	for x in [1.289,1.956]:
		for side in [-1.,1.]:
			box(Vector3(x,.476,side*.972),Vector3(.044,.53,.018),BLUE,METAL)
		box(Vector3(x,.724,0),Vector3(.044,.019,1.962),BLUE,METAL)
	for j in 6:
		box(Vector3(1.63,.172,.427*(j-2.5)),Vector3(1.31,.131,.383),Color("997658"),OXIDE)
	for j in 3:
		box(Vector3(1.63,.033,(j-1)*.872),Vector3(1.31,.182,.18),Color("724b34"),OXIDE)
	for j in 4:
		var z := .486*(j-1.5)
		tube(Vector3(1.11,.477,z),Vector3(2.19,.477,z),.238,RED,10)
		tube(Vector3(1.1,.477,z),Vector3(2.2,.477,z),.188,CHARCOAL,10)
	return bake()
