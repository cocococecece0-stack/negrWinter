extends RefCounted
## Wood cases sit inside the 510 mm shop recess. Keep the middle leaves
## free. The solid side and top returns survive the second index set.
const K = preload("res://native/xinhai_joinery.gd")
const TEAK := Color("583329")
const JADE := Color("436a61")
const RUSSET := Color("853724")
const HONEY := Color("b18243")
const PAPER := Color("dcc498")

static func casework(m: K, p: Vector3, shop: int, side: int):
	m.box(p+Vector3(0,.794,.159),Vector3(.851,1.75,.054),TEAK,K.ASH)
	for s in [-1.,1.]:
		m.jamb(p+Vector3(s*.396,.791,.291),Vector3(.061,1.76,.309),TEAK,K.ASH)
	for y in [-.051,.508,1.061,1.638]:
		m.box(p+Vector3(0,y,.294),Vector3(.811,.054,.312),HONEY,K.ASH)
	m.fine_detail = true
	for i in 3:
		var foot := p+Vector3(0,-.023+.557*i,.284)
		if shop==0 or shop==4: # clothbound folios
			for j in 5:
				var tint := [RUSSET,PAPER,JADE,TEAK][posmod(i+j+side,4)] as Color
				var h := .236+.051*posmod(j+i+side,4)
				var at := foot+Vector3((j-2)*.128,h*.5,.03)
				m.jamb(at,Vector3(.118,h,.204),tint,K.CLOTH)
				m.jamb(at+Vector3(0,-.049,.107),Vector3(.083,.021,.017),PAPER,K.PAINT)
		elif shop==3: # folded bolts
			for j in 4:
				var a := foot+Vector3(.04*(j%2),.045+.082*j,.027)
				m.jamb(a,Vector3(.574,.074,.204),JADE if j%2 else PAPER,K.CLOTH)
				m.jamb(a+Vector3(.082,0,.105),Vector3(.056,.075,.012),HONEY,K.CLOTH)
		else:
			var vase := foot+Vector3.BACK*.024
			var cap := .097 if shop==1 else .056
			var glaze := JADE if (i+shop)%2 else PAPER
			m.taper(vase,.255,.089,.129,glaze,K.STONE,10)
			m.taper(vase+Vector3.UP*.255,.081,.129,cap,glaze,K.STONE,10)
			m.taper(vase+Vector3.UP*.336,.059,cap,cap+.012,HONEY,K.METAL,10)
	m.fine_detail = false

# Drop to eight coarse facets of the shop's existing width. Rolled edges
# and fabric ties go away before the membrane or its main bearing.
static func awning(m: K, x: float, dye: Color, index: int):
	var reach := 1.97+.108*(index%3)
	var tilt := .115 if index%2 else .0
	for j in 8:
		var u := j*.125
		var v := u+.125
		var a := Vector3(x+(u-.5)*4.27,4.632+.078*cos(TAU*u),reach)
		var b := Vector3(x+(v-.5)*4.27,4.632+.078*cos(TAU*v),reach)
		var c := Vector3(b.x,5.21+tilt,.385)
		var d := Vector3(a.x,5.21+tilt,.385)
		var tint := dye if index%3!=1 or j%4!=0 else dye.lightened(.23)
		m.face(a,b,c,d,tint,K.CLOTH)
		m.face(b,a,d,c,tint.darkened(.27),K.CLOTH)
		var drop := .166+.076*float(j%2)
		m.face(a-Vector3.UP*drop,b-Vector3.UP*drop,b,a,tint,K.CLOTH)
		for k in [3,4]: m.finishes[m.finishes.size()-k].y = -.47
		if j in [0,7]:
			var foot := a if j==0 else b
			m.beam(foot,Vector3(foot.x,5.204+tilt,.388),.055,.074,HONEY)
