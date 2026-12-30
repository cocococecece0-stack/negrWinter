extends RefCounted
## One retail elevation in the existing opaque lobby surface. The projecting
## room's back starts at z=.35 and the glass is at 1.451. Fit a stone plinth
## below it and mitred brass rails on the outside edges, not across the door.
const K = preload("res://native/architecture_mesh.gd")
const INK := Color("273843")
const BRONZE := Color("aa7944")
const GREEN := Color("42655e")

static func surround(m: K, x: float, pitch: float, area: int):
	var half := pitch-.124
	var lip := Vector3(x,.283,1.58)
	var trim := GREEN if area==2 else BRONZE if area<2 else Color("7794a2")
	m.box(Vector3(x,.145,.764),Vector3(half*2.,.29,1.55),INK,K.STONE)
	m.box(Vector3(x,.29,.879),Vector3(half*2.+.095,.052,1.48),trim,K.METAL)
	for s in [-1.,1.]:
		var foot := lip+Vector3(s*half,0,-.178)
		var cheek := foot+Vector3(-s*.137,0,.171)
		var up := Vector3.UP*3.062
		if s<0: m.face(foot,cheek,cheek+up,foot+up,trim,K.METAL)
		else: m.face(cheek,foot,foot+up,cheek+up,trim,K.METAL)
		m.jamb(foot+Vector3(s*.048,1.531,-.491),Vector3(.114,3.062,1.019),INK,K.METAL)
		m.jamb(cheek+up*.5,Vector3(.061,3.072,.073),trim,K.METAL)
	m.box(Vector3(x,3.392,.811),Vector3(half*2.+.24,.143,1.594),INK,K.METAL)
	m.fine_detail = true
	m.jamb(lip+Vector3(0,3.079,.032),Vector3(half*2.+.22,.068,.07),trim,K.METAL)
	for step in 3:
		m.jamb(lip+Vector3(0,-.177+step*.059,-.038),Vector3(half*1.91,.023,.035),trim,K.METAL)
	m.fine_detail = false

# Narrow transoms receive a matched left and right cheek, a tapered sill
# and a central radial fan on masonry lots. The existing wide room is exempt.
static func reveal(m: K, x: float, spacing: float, area: int, style: int, k: int):
	var a := Vector3(x-spacing*.5+.143,.35,.18)
	var b := a+Vector3.RIGHT*(spacing-.286)
	var up := Vector3.UP*2.253
	var out := Vector3.BACK*.229
	var r := Vector3.RIGHT*.059
	var mat := GREEN if area==2 else INK
	m.face(a,a+out+r,a+out+r+up,a+up,mat,K.METAL)
	m.face(b+out-r,b,b+up,b+out-r+up,mat,K.METAL)
	m.face(a,b,b+out-r,a+out+r,mat,K.STONE)
	m.face(a+out+r+up,b+out-r+up,b+up,a+up,mat,K.METAL)
	if area>1 or (style+k)%2: return
	m.fine_detail = true
	var p := Vector3(x,2.71,.31)
	for i in [-2,-1,0,1,2]:
		var end := Vector3(i*spacing*.171,.972-.081*absi(i),0)
		m.beam(p,p+end,.035,.046,BRONZE)
	m.jamb(p+Vector3.UP*.08,Vector3(.34,.152,.112),BRONZE,K.METAL)
	m.fine_detail = false
