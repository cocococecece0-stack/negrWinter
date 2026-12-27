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

func forklift() -> ArrayMesh:
	lod_error = .057
	# Tines point along X. A short pallet occupies the remainder of the bay.
	box(Vector3(-.8,.399,0),Vector3(2.62,.59,1.39),SAFETY,OXIDE)
	box(Vector3(-.8,.075,0),Vector3(2.69,.183,1.22),CHARCOAL,METAL)
	box(Vector3(-1.71,.799,0),Vector3(.932,.67,1.41),SAFETY,OXIDE)
	box(Vector3(-2.155,.787,0),Vector3(.193,.628,1.12),SAFETY,METAL)
	for j in 6:
		box(Vector3(-2.261,.661+.065*j,0),Vector3(.03,.032,.794),CHARCOAL,METAL)
	for side: float in [-1.,1.]:
		for x: float in [-1.68,.11]:
			var p := Vector3(x,.291,.687*side)
			wheel(p,Vector3.BACK,.372,.317,CHARCOAL)
			wheel(p+Vector3.BACK*.153*side,Vector3.BACK,.217,.066,STEEL)
			wheel(p+Vector3.BACK*.19*side,Vector3.BACK,.103,.069,RED)
			box(p+Vector3.UP*.423,Vector3(.984,.101,.367),SAFETY,METAL)
		beam(Vector3(-1.35,.84,.579*side),Vector3(-1.17,2.11,.58*side),.088,.098,BLUE)
		beam(Vector3(.22,.66,.58*side),Vector3(.093,2.11,.58*side),.088,.098,BLUE)
		var mast := Vector3(.616,-.032,side*.447)
		box(mast+Vector3.UP*1.28,Vector3(.169,2.56,.161),BLUE,OXIDE)
		tube(mast+Vector3(.12,.08,0),mast+Vector3(.12,2.541,0),.047,STEEL)
		box(mast+Vector3(.248,.647,0),Vector3(.131,1.31,.14),CHARCOAL,METAL)
		box(mast+Vector3(.95,.068,0),Vector3(1.47,.076,.144),STEEL,METAL)
		box(Vector3(.14,2.01,.47*side),Vector3(.18,.154,.23),WHITE,GLASS)
		box(Vector3(-2.168,.95,.61*side),Vector3(.082,.106,.16),RED,GLASS)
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
	for j in 6:
		box(Vector3(1.63,.172,.427*(j-2.5)),Vector3(1.31,.131,.383),Color("997658"),OXIDE)
	for j in 3:
		box(Vector3(1.63,.033,(j-1)*.872),Vector3(1.31,.182,.18),Color("724b34"),OXIDE)
	for j in 4:
		var z := .486*(j-1.5)
		tube(Vector3(1.11,.477,z),Vector3(2.19,.477,z),.238,RED,10)
		tube(Vector3(1.1,.477,z),Vector3(2.2,.477,z),.188,CHARCOAL,10)
	return bake()
