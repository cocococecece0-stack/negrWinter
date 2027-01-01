extends RefCounted
## Canal carpentry. Everything is local to a bearing already used by
## a facade, bridge or eave. The player lane and ferry fairway stay open.
const K=preload("res://native/architecture_mesh.gd")
const RED=Color("8c4134")
const ELM=Color("694633")
const WAX=Color("a67c49")
const GLAZE=Color("3c6865")
const ASH=Color("43352a")
const STONE=Color("ab9c83")

static func ridge(m:K,h:float,w:float,lod:int):
	# Crown follows the actual raised ends, with three interlocking caps.
	var n:=6 if lod else 12
	for i in n:
		var u:=2.*i/n-1.
		var v:=u+2./n
		var a:=Vector3(w*u,h+2.094+.162*pow(u,4.),.035)
		var b:=Vector3(w*v,h+2.094+.162*pow(v,4.),.035)
		m.beam(a,b,.15,.216,GLAZE,K.TILE)
		if i==0 or i==n-1:
			var p:=a if i==0 else b
			var side:float=-1. if i==0 else 1.
			var tip:=p+Vector3(.53*side,.36,0)
			m.beam(p,tip,.209,.226,GLAZE,K.TILE)
			m.beam(tip,tip+Vector3(-.105*side,.336,0),.145,.177,GLAZE,K.TILE)
			if not lod:
				m.beam(p+Vector3.UP*.141,tip+Vector3.UP*.102,.052,.24,WAX,K.METAL)

static func bracket(m:K,head:Vector3,style:int):
	# Timber capitals, diminishing cross-arms and projecting diagonal shoe.
	m.box(head,Vector3(.356,.18,.48),RED,K.ASH)
	m.box(head+Vector3(0,.151,.076),Vector3(.811,.14,.334),ELM,K.ASH)
	for hand:float in [-1.,1.]:
		m.jamb(head+Vector3(.298*hand,.278,.08),Vector3(.179,.132,.38),WAX,K.ASH)
		m.beam(head+Vector3(.091*hand,-.17,0),head+Vector3(.486*hand,.351,.132),.076,.102,RED if style%2 else ELM,K.ASH)
	m.box(head+Vector3(0,.35,.14),Vector3(1.14,.097,.41),GLAZE,K.ASH)

static func lattice(m:K,p:Vector3,r:float):
	# Mitered octagon pinned into the central transom.
	for j in 8:
		var a:=(j+.5)*TAU/8.
		var b:=a+TAU/8.
		var start:=Vector3(cos(a),sin(a),0)*r
		var end:=Vector3(cos(b),sin(b),0)*r
		m.jamb(p+(start+end)*.5,Vector3(.055,.056,.091),WAX,K.METAL)
		m.beam(p+start,p+end,.052,.064,ELM,K.ASH)
	for s:float in [-1.,1.]:
		m.beam(p+Vector3(s*.921*r,0,0),p+Vector3(s*.87,0,0),.062,.067,ELM,K.ASH)

static func dock(m:K,x:float,side:float):
	# Short stone spandrels above the bases outside the 8 m bridge deck.
	for end:float in [-1.,1.]:
		for j in 6:
			var a:=j*.255
			var b:=(j+1)*.255-.014
			var p:=Vector3(x+side*.294,-.76,(9.57-.255*j)*end)
			var c:=STONE.darkened(.039*((j*5)%4))
			m.box(p+Vector3(0,.159+.11*cos(a),0),Vector3(.138,.32+.22*cos(b),.244),c,K.STONE)
		m.box(Vector3(x+side*.296,-.143,8.95*end),Vector3(.247,.167,1.99),STONE,K.STONE)
		m.fine_detail=true
		var foot:=Vector3(x+side*.035,.055,8.935*end)
		m.taper(foot,.443,.145,.117,STONE,K.STONE,8)
		m.taper(foot+Vector3.UP*.433,.079,.149,.142,ASH,K.ASH,8)
		m.taper(foot+Vector3.UP*.509,.15,.128,.008,WAX,K.METAL,8)
		m.fine_detail=false

static func spandrel(m:K,x:float,side:float,stone:bool):
	# Only clad the outer face of the original edge beam. The 20 m span,
	# pier bearings, vessel headroom and walkway remain as authored.
	var outward:=Vector3.RIGHT*side
	var origin:=Vector3(x,-.218,-9.84)+outward*.271
	for j in (16 if stone else 8):
		var width:=1.23 if stone else 2.46
		var p:=origin+Vector3.BACK*width*(j+.5)
		var tint:=STONE.darkened(.024*((j*3)%5)) if stone else ELM.lightened(.031*(j%3))
		m.box(p,Vector3(.096,.353,width-.023),tint,K.STONE if stone else K.ASH)
		if j in [0,7,8,15] or stone: continue
		m.fine_detail=true
		var butt:=p+outward*.072
		m.box(butt,Vector3(.174,.229,.26),RED,K.ASH)
		m.box(butt+outward*.087,Vector3(.046,.16,.188),WAX,K.METAL)
		m.fine_detail=false

static func gallery(m:K,edge:float):
	# Small hexagonal keyholes in the balustrade. All rods remain inside
	# the existing 120 mm rail envelope.
	m.fine_detail=true
	for j in range(-9,10,2):
		var mid:=Vector3(float(j)+.5,4.126,edge*1.92)
		for k in 6:
			var a:=k*PI/3.
			var b:=(k+1)*PI/3.
			var p:=mid+Vector3(.249*cos(a),.291*sin(a),0)
			var q:=mid+Vector3(.249*cos(b),.291*sin(b),0)
			m.strip(p,q,.044,Vector3.BACK*edge,ELM,K.ASH)
			m.strip(q,p,.044,-Vector3.BACK*edge,ELM,K.ASH)
		for hand:float in [-1.,1.]:
			m.beam(mid+Vector3.RIGHT*.241*hand,mid+Vector3.RIGHT*.498*hand,.048,.061,RED,K.ASH)
	m.fine_detail=false
