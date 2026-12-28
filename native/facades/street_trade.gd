extends RefCounted
## All geometry is folded into each existing indexed frontage. Local +Z is out.
const Kit = preload("res://native/facades/builder.gd")
const ENAMEL := [Color("285858"),Color("713e32"),Color("354356"),Color("395c50"),Color("824731"),Color("464344")]
const PAGES := [Color("d0bc89"),Color("855139"),Color("497874"),Color("344653"),Color("946845")]
const EDGE := Color("a68857")
const IRON := Color("32413e")

static func display_case(m, x: float, shop: int, bay: int, foot: float):
	# The 1.02 m opening stays clear. Side cabinets sit on the existing plinth.
	var side := -1. if bay%2==0 else 1.
	var at := Vector3(x+1.29*side,foot,.335)
	m.fine_detail = true
	for row in 2:
		var base := at+Vector3.UP*(.064+.627*row)
		m.jamb(base,Vector3(1.34,.048,.186),EDGE,Kit.ASH)
		if shop in [1,2,5]:
			for j in 6:
				var h := .19+.038*posmod(j*7+bay+row*3,6)
				var p := base+Vector3(.178*j-.451,.024+h*.5,.052)
				m.jamb(p,Vector3(.157,h,.109),PAGES[(j+shop+row)%5],Kit.CLOTH)
				m.jamb(p+Vector3(0,.19*h,.057),Vector3(.098,.021,.012),EDGE,Kit.BRONZE)
		else:
			for j in 3:
				var r := .089+.012*((row+bay+j)%3)
				var p := base+Vector3(.41*(j-1),.025,.063)
				var tint: Color = PAGES[(shop+row+j)%5]
				m.taper(p,.187,r*.79,r,tint,Kit.PORCELAIN,6)
				m.taper(p+Vector3.UP*.187,.08,r,.054,tint,Kit.PORCELAIN,6)
				m.taper(p+Vector3.UP*.267,.024,.058,.053,EDGE,Kit.BRONZE,6)
	m.jamb(at+Vector3(0,1.35,.062),Vector3(1.28,.024,.036),Color("ffbb73"),Kit.LIGHT)
	m.fine_detail = false

static func canvas(m, x: float, shop: int, bay: int):
	var tint: Color = ENAMEL[shop]
	var reach := 1.57+.102*(bay%3)
	var drop := .42+.055*(shop%3)
	var start := Vector3(x-1.97,3.524,.464)
	for j in 10:
		var a := start+Vector3(.394*j,-.029*(j%2),0)
		var b := start+Vector3(.394*(j+1),-.029*((j+1)%2),0)
		var out := Vector3(0,-drop,reach)
		var color := Color("dac49f") if shop%2==1 and j%3==0 else tint
		m.face(a+out,b+out,b,a,color,Kit.CLOTH)
		m.face(b+out,a+out,a,b,color.darkened(.18),Kit.CLOTH)
		var flap := Vector3.DOWN*(.124+.026*(j%2))
		m.face(a+out+flap,b+out+flap,b+out,a+out,color,Kit.CLOTH)
	m.fine_detail = true
	for s: float in [-1.,1.]:
		var end := Vector3(x+1.824*s,3.46-drop,reach+.45)
		m.beam(end,Vector3(end.x,2.678,.349),.034,.037,IRON)
		m.beam(end,Vector3(end.x,3.46,.349),.041,.047,IRON)
	m.jamb(Vector3(x,3.39,.665),Vector3(3.49,.044,.058),Color("ffbb73"),Kit.LIGHT)
	m.fine_detail = false

static func cooling(m, plan: int, levels: int, bays: int, width: float):
	# A maintenance stack beside the rear service bay, not on the glazing.
	var edge := (float(1+plan%2)/bays-.5)*width
	var h := levels*3.15
	m.jamb(Vector3(edge,h*.5,.153),Vector3(.132,h,.149),IRON,Kit.METAL)
	m.fine_detail = true
	for level in range(plan%3,levels,4):
		var foot := Vector3(edge+.69,level*3.15+.295,.271)
		m.jamb(foot,Vector3(1.06,.49,.488),Color("a8aaa1"),Kit.METAL)
		m.jamb(foot+Vector3(-.079,.0,.247),Vector3(.796,.391,.026),IRON,Kit.METAL)
		for j in 5:
			m.jamb(foot+Vector3(-.08,.073*(j-2),.271),Vector3(.82,.024,.046),Color("89948d"),Kit.METAL)
		for s: float in [-1.,1.]:
			m.beam(foot+Vector3(.38*s,-.257,.274),foot+Vector3(.38*s,-.51,-.264),.042,.051,IRON)
		m.beam(foot+Vector3(-.51,.044,.118),foot+Vector3(-.7,.35,-.079),.043,.044,EDGE)
	m.fine_detail = false

static func roof_plant(m, plan: int):
	var side := 1. if plan%2 else -1.
	var base := Vector3(11.9*side,.01,-4.35+1.28*plan)
	for j in 2+plan%2:
		var at := base+Vector3.BACK*(2.03*j)
		m.box(at+Vector3.UP*.546,Vector3(1.22,1.08,1.72),Color("6b7775"),Kit.METAL)
		m.taper(at+Vector3.UP*1.085,.245,.534,.482,IRON,Kit.METAL,10)
		m.fine_detail = true
		for k in range(-3,4):
			var bar := at+Vector3(.116*k,1.34,0)
			var d := sqrt(.228-.013456*k*k)
			m.beam(bar+Vector3.FORWARD*d,bar+Vector3.BACK*d,.037,.034,EDGE)
		m.beam(at+Vector3(.65*side,.35,0),at+Vector3(.65*side,.35,-2.03),.11,.11,IRON)
		m.fine_detail = false
