extends RefCounted
const Kit = preload("res://native/xinhai_joinery.gd")
const INK := Color("20343e")
const COPPER := Color("bb8050")
const JADE := Color("25625e")
const CREAM := Color("ead6ad")
const METAL := Color("657982")

# Enamel tints are linear per-instance data. Iron, optics and brass retain
# their own measured response. Floor switches never belong to these batches.
const EXHIBITS := ["ScrewPress","","Refractor","Impeller"]
const ENAMEL := [
	[Color(.046,.252,.195),Color(.048,.194,.202),Color(.31,.075,.047),Color(.085,.274,.247)],
	[Color(1.,.88,.71),Color(1.,.99,.87),Color(.97,.56,.51),Color(.79,.95,1.)],
	[Color(.7,.64,.45),Color(.058,.096,.157),Color(.086,.157,.23),Color(.52,.42,.25)],
	[Color(.016,.152,.16),Color(.042,.22,.23),Color(.34,.088,.06),Color(.051,.152,.186)]]

static func mount(library, port):
	var room := port.get_node("Exhibit") as Node3D
	var index: int = port.index
	_counters(library,port,room,index)
	for side: float in [-1.,1.]:
		for kind in (2 if index==1 else 1):
			var poses: Array[Transform3D] = []
			var tones: Array[Color] = []
			for row in 3:
				for n in 4:
					var seed := posmod(n+row+int(side>0.),4)
					if index==1 and (seed%2)!=kind: continue
					var turn := (row-1)*.12+(seed-1)*.16
					var h := .53+.076*seed
					match index:
						0:
							h = (h+.218)/.825
							turn *= .36
						1: h = (h+.182)/(.809 if kind==0 else .8195)
						2:
							h = (.89+.025*seed)/.956
							turn += PI if port.bank<0. else 0.
						3: h = (h+.11)/.68
					var at := Vector3(side*8.+n-1.5,.84,(row-1)*5.)
					var axis := Basis(Vector3.UP,turn)*Basis.from_scale(Vector3(1,h,1))
					poses.append(Transform3D(axis,at))
					tones.append(ENAMEL[index][seed])
			var part: String = EXHIBITS[index]
			if index==1: part = "PlumLamp" if kind==0 else "PorcelainLamp"
			var family := "lanterns" if index==1 else "instruments"
			library.place(room,family,part,part+str(int(side>0)),poses,tones,9.,34.)

static func _counters(library, port, room: Node3D, index: int):
	var poses: Array[Transform3D] = []
	var blocks: Array[Transform3D] = []
	for side: float in [-1.,1.]:
		for row in 3:
			var at := Vector3(side*8.,0,5.*(row-1))
			poses.append(Transform3D(Basis.IDENTITY,at))
			var p := at+Vector3(0,.32,port.bank*35.)
			blocks.append(Transform3D(Basis.from_scale(Vector3(4,.8,1.2)),p))
			blocks.append(Transform3D(Basis.from_scale(Vector3(4.1,.12,1.3)),p+Vector3.UP*.46))
	# Six existing sets of four carved commodes support the lamp hall lids.
	if index!=1 and not library.remove_boxes(port,blocks): return
	var dye: Color = [Color(.32,.54,.44),Color.WHITE,Color(.27,.46,.66),Color(.91,.38,.18)][index]
	dye.a = float(index)
	var part := "MarbleLid" if index==1 else "ExhibitionCase"
	var tones: Array[Color] = [dye]
	library.place(room,"counters",part,part,poses,tones,13.,43.)

# Kept for the shared marina mesh builder. Exhibits now mount as complete
# instances under Exhibit, outside its permanently cached architectural shell.
static func exhibits(_mesh: Kit, _index: int):
	pass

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
