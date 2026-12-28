extends RefCounted
const Kit = preload("res://native/xinhai_joinery.gd")
const Craft = preload("res://native/xinhai_craft.gd")
const INK := Color("20343e")
const COPPER := Color("bb8050")
const JADE := Color("25625e")
const CREAM := Color("ead6ad")
const GLASS := Color("537a90")
const METAL := Color("657982")

static func mount(library, port):
	if port.index!=1: return
	var room := port.get_node("Exhibit") as Node3D
	for side: float in [-1.,1.]:
		for kind in 2:
			var poses: Array[Transform3D] = []
			var tones: Array[Color] = []
			for row in 3:
				for n in 4:
					var seed := posmod(n+row+int(side>0.),4)
					if (seed%2)!=kind: continue
					var turn := Basis(Vector3.UP,(row-1)*.12+(seed-1)*.16)
					var h := (.712+seed*.076)/(.81 if kind==0 else .813)
					var at := Vector3(side*8.+n-1.5,.84,(row-1)*5.)
					poses.append(Transform3D(turn*Basis.from_scale(Vector3(1,h,1)),at))
					tones.append([Color(1.,.88,.71),Color(1.,.99,.87),Color(.97,.56,.51),Color(.79,.95,1.)][seed])
			var part := "PlumLamp" if kind==0 else "PorcelainLamp"
			library.place(room,"lanterns",part,part+str(int(side>0)),poses,tones,9.,34.)

# All four displays stand on the existing counter tops. Keep the centre
# machine, display, interaction ray and complete 4 m door opening clear.
static func exhibits(m: Kit, index: int):
	for side: float in [-1.,1.]:
		for row in 3:
			var bench := Vector3(side*8.,.846,5.*(row-1))
			if index==1:
				m.box(bench-Vector3.UP*.066,Vector3(4.1,.12,1.3),CREAM,Kit.ASH)
				continue
			else:
				m.box(bench-Vector3.UP*.45,Vector3(4.04,.067,1.26),COPPER,Kit.METAL)
			for n in 4:
				var p := bench+Vector3(n-1.5,0,0)
				var seed := posmod(n+row+int(side>0),4)
				var h := .53+seed*.076
				match index:
					0: # Small hand presses with a brass travel screw.
						m.box(p+Vector3.UP*.06,Vector3(.68,.12,.61),JADE,Kit.METAL)
						for x: float in [-.246,.246]:
							m.taper(p+Vector3(x,.112,0),h,.042,.042,METAL,Kit.METAL,6)
						m.box(p+Vector3.UP*h,Vector3(.68,.124,.21),JADE,Kit.METAL)
						m.taper(p+Vector3.UP*.27,h-.05,.061,.061,COPPER,Kit.METAL)
						m.box(p+Vector3.UP*.26,Vector3(.38,.08,.34),INK,Kit.METAL)
						m.box(p+Vector3.UP*(h+.196),Vector3(.42,.043,.045),CREAM,Kit.ASH)
					2: # Tabletop refractors, with tilted optical axes.
						for k in 3:
							var a := TAU*k/3.
							m.beam(p+Vector3(cos(a)*.29,0,sin(a)*.29),p+Vector3.UP*h,.041,.06,COPPER)
						m.pose = Transform3D(Basis(Vector3.RIGHT,.88+seed*.22),p+Vector3.UP*h)
						Craft.lathe(m,Vector3.DOWN*.37,[Vector2(0,.081),Vector2(.19,.084),Vector2(.22,.138),Vector2(.62,.138),Vector2(.78,.176)],CREAM,Kit.METAL)
						m.taper(Vector3.UP*.41,.044,.16,.006,GLASS,Kit.GLASS)
						m.pose = Transform3D.IDENTITY
					3: # Rotor assembly in a cutaway casing.
						m.taper(p,.127,.33,.32,JADE,Kit.METAL)
						m.taper(p,h,.083,.083,METAL,Kit.METAL)
						for k in 8:
							var rot := Basis(Vector3.UP,TAU*k/8.)
							m.box(p+rot*Vector3(.19,h*.64,0),Vector3(.31,.054,.113),COPPER,Kit.METAL,rot*Basis(Vector3.RIGHT,.59))
						m.taper(p+Vector3.UP*h,.11,.096,.01,CREAM,Kit.METAL)
			m.fine_detail = true
			for j in 3:
				var base := bench+Vector3(0,-.21,(j-1)*.27)
				m.box(base,Vector3(4.041,.033,1.295),INK,Kit.ASH)
			m.fine_detail = false

static func _lotus(m: Kit, p: Vector3, seed: int):
	# Folded leaf blades with a raised midrib. Double-sided at walking range.
	for j in 7:
		var a := seed*2.39996+j*TAU/7.
		var direction := Vector3(cos(a),0,sin(a))
		var high := .42+.36*absf(sin(a*3.49))
		var end := p+direction*.61+Vector3.UP*high
		var rib := p+direction*.32+Vector3.UP*(high*.82)
		var offset := Vector3(-direction.z,0,direction.x)*.168
		var tint := Color("659347") if (seed+j)%2 else Color("31755a")
		m.fine_detail = j%2==1
		m.face(p,rib+offset,end,rib-offset,tint,Kit.PAINT)
		m.face(p,rib-offset,end,rib+offset,tint.darkened(.18),Kit.PAINT)
	m.fine_detail = false
	if seed%3==1:
		m.taper(p,.91,.016,.014,JADE,Kit.PAINT,4)
		m.taper(p+Vector3.UP*.9,.17,.038,.153,Color("e7a8a0"),Kit.PAINT,6)

static func workshops(m: Kit, stop: int):
	for s: float in [-1.,1.]:
		for j in 6:
			var p := Vector3(27.+2.*j,1.01,s*6.)
			if stop==0:
				for k in 4: _lotus(m,p+Vector3(0,0,k*.82-1.23),k+4*j+int(s>0))
				m.box(p+Vector3(0,.025,-1.779*s),Vector3(1.87,.065,.094),JADE,Kit.METAL)
			else:
				# Corrugated container doors and twin locking bars inside
				# the original cargo footprint, on the worker-facing end.
				for e: float in [-1.,1.]:
					var face := p+Vector3(0,.55,1.76*e)
					for x: float in [-.84,.84]:
						m.box(face+Vector3(x,0,0),Vector3(.119,1.55,.083),INK,Kit.METAL)
					m.fine_detail = true
					for n in 7:
						m.box(face+Vector3((n-3)*.21,0,0),Vector3(.068,1.39,.058),METAL,Kit.METAL)
					for x: float in [-.34,.34]:
						m.taper(face+Vector3(x,-.76,.064*e),1.54,.036,.036,CREAM,Kit.METAL,6)
						m.box(face+Vector3(x,.046,.11*e),Vector3(.3,.047,.05),INK,Kit.METAL)
					m.fine_detail = false
		if stop==0:
			for k in 5:
				var p := Vector3(-32.+k*6.,4.75,s*7.)
				for edge: float in [-1.,1.]:
					m.beam(p+Vector3(0,-.41,edge*1.97),p+Vector3(0,.91,0),.16,.19,COPPER,Kit.ASH)
				m.box(p,Vector3(.16,.19,3.96),INK,Kit.ASH)
			m.box(Vector3(-20,5.66,s*7.),Vector3(25.,.15,.21),JADE,Kit.METAL)
		else:
			for i in 4:
				var p := Vector3(-30.+i*6.,1.05,6.9*s)
				m.pose = Transform3D(Basis(Vector3.RIGHT,PI*.5),p)
				for j in 7:
					var r := 1.03 if j==0 or j==6 else .69
					m.taper(Vector3.DOWN*.87+Vector3.UP*(j*.25),.235,r,r,COPPER if r>1. else INK,Kit.METAL,12)
				m.pose = Transform3D.IDENTITY
