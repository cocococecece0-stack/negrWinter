extends RefCounted
## Twin elevations in the skyline frame. The lobby owns the first 6.3 m.
const K = preload("res://native/architecture_mesh.gd")
const S = preload("res://native/urban_art/sections.gd")
const ALLOY = Color("9daeb6")
const BRONZE = Color("b18a53")
const BRICK = Color("884237")
const IRON = Color("24343a")
const BONE = Color("ccb88f")
const VERDE = Color("488478")
const BLUE = Color("396476")

static func elevation(zone: int, pair: bool) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .12
	for side in 2:
		m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		var offset := pair!=(side==1)
		match zone:
			0: # Bank piers step backwards towards a bronze crown.
				for i in range(-3,4):
					var y := 9.97-.26*absi(i) if pair else 9.1+.26*absi(i)
					var x := i*2.73
					var depth := .43+.22*(3-absi(i) if offset else absi(i))
					m.jamb(Vector3(x,y*.5,10.+depth*.49),Vector3(.63 if i%2 else .94,y,depth+.1),BONE if offset else IRON,S.ASHLAR if offset else K.METAL)
					m.jamb(Vector3(x,y-.13,10.+depth),Vector3(.84,.26,.26),BRONZE,K.METAL)
					m.fine_detail = true
					m.jamb(Vector3(x,y*.5,10.+depth),Vector3(.143,y,.17),BRONZE,K.METAL)
					m.fine_detail = false
				if offset: S.oriel(m,-4.1,1.04,1.36,5,BRONZE)
			1: # Deep masonry reveals and a returned cornice.
				for x in [-9.7,-5.,0.,5.,9.7]:
					m.jamb(Vector3(x,4.9,10.2),Vector3(.68,9.8,.56),BRICK,S.BRICKWORK)
				for h in [9.44,9.9]:
					m.jamb(Vector3(0,h,10.34),Vector3(20.13,.18,.83 if offset else 1.17),BONE)
				if offset:
					S.oriel(m,2.5,1.92,.87,4,VERDE)
				else:
					# Outer stringers and stacked safety landings.
					for j in 5:
						var hand := -1. if j%2 else 1.
						var h := j*1.87
						m.jamb(Vector3(-2.5,h+.07,10.66),Vector3(4.2,.14,1.42),IRON,K.METAL)
						m.beam(Vector3(-2.5-hand*1.66,h,11.26),Vector3(-2.5+hand*1.66,h+1.87,11.26),.136,.147,IRON)
						m.fine_detail = true
						m.jamb(Vector3(-2.5,h+.45,11.34),Vector3(4.17,.046,.06),IRON,K.METAL)
						for k in 5:
							m.jamb(Vector3(-4.54+1.02*k,h+.24,11.34),Vector3(.06,.48,.06),IRON,K.METAL)
						m.fine_detail = false
			2: # Hanging gardens, offset sleeves and deep sun hoods.
				for i in 5:
					var x := (1. if (i%2==0)==offset else -1.)*(2.6 if pair else 1.18)
					var y := i*1.96
					var w := 9.76-absf(x)
					S.folded(m,[Vector2(x-w,9.98), Vector2(x-w+1.21,11.36),Vector2(x+w-1.21,11.36),Vector2(x+w,9.98)],y,y+.31,VERDE if i%2 else S.STONE,K.PAINT)
					m.jamb(Vector3(x,y+.031,10.67),Vector3(2.*w-1.71,.095,1.48),BONE)
					m.jamb(Vector3(x-w+.37, y+.97,10.47),Vector3(.43,1.95,1.03),IRON,K.METAL)
				if pair: S.oriel(m,0.,1.9,1.49,5,ALLOY)
			3: # Saw-fold curtain wall, paired facets at the corner.
				for i in 4:
					var x := i*5.-9.97
					var high := x+(1.22 if offset else 3.78)
					var peak := 10.74+(i if pair else 3-i)*.24
					# Leave the window wall visible in the broad facet, including its room mapping.
					var blade := [Vector2(x,9.98),Vector2(high,peak)] if offset else [Vector2(high,peak),Vector2(x+4.94,9.98)]
					S.folded(m,blade,.04,9.93,BLUE if i%2 else S.WINDOW,K.GLASS)
					m.jamb(Vector3(high,5.,peak),Vector3(.161,10.,.193),ALLOY,K.METAL)
					for j in range(1,6):
						m.fine_detail = j%2==1
						S.folded(m,[Vector2(x,10.05),Vector2(high,peak+.08),Vector2(x+4.94,10.05)],j*1.65-.067,j*1.65,ALLOY,K.METAL)
					m.fine_detail = false
				if offset:
					for j in 3:
						var p := Vector3(8. if j%2 else -8.,j*3.3,11.52)
						m.beam(p,p+Vector3(-2.*p.x,3.3,0.),.18,.21,ALLOY)
	return preload("res://native/urban_art/returns.gd").finish(m,8+zone,2+int(pair))

# Perimeter of the actual last terrace. The centre remains clear for the
# existing rooftop plant. A low poly profile stays in the same HLOD batch.
static func crest(zone: int) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .23
	for face in 4:
		m.pose = Transform3D(Basis(Vector3.UP,face*PI*.5),Vector3.ZERO)
		match zone:
			0:
				for i in range(-2,3):
					var h := 5.24-1.62*absi(i)
					m.jamb(Vector3(i*3.52,h*.5,9.76),Vector3(3.57,h,.62),S.STONE)
					m.jamb(Vector3(i*3.52,h*.5,10.1),Vector3(.79,h+.16,.18),BRONZE,K.METAL)
					# Folded coping and a projecting copper fin. The same
					# crest runs in the near and distant terrace batches.
					var foot := Vector3(i*3.52,h,9.76)
					var a := foot+Vector3(-1.805,.08,.465)
					var b := a+Vector3.RIGHT*3.61
					m.face(a,b,b+Vector3.FORWARD*.93,a+Vector3.FORWARD*.93,VERDE,K.METAL)
					m.face(a+Vector3.DOWN*.16,b+Vector3.DOWN*.16,b,a,VERDE,K.METAL)
					if face%2==1 and abs(i)<2:
						m.taper(foot,.82+.26*(2-absi(i)),.37,.123,BRONZE,K.METAL,4)
			1:
				m.jamb(Vector3(0,.39,9.65),Vector3(20.,.91,.71),BRICK,S.BRICKWORK)
				m.jamb(Vector3(0,.94,9.65),Vector3(20.24,.22,1.14),BONE,S.ASHLAR)
				if face%2==0:
					for x in [-6.2,-3.5]:
						m.box(Vector3(x,1.82,8.94),Vector3(1.59,3.86,1.61),BRICK,S.BRICKWORK)
						m.box(Vector3(x,3.8,8.94),Vector3(1.91,.23,1.97),BONE)
			2:
				for i in 3:
					var bottom := Vector3(-9.75+6.5*i,0.,9.47)
					m.beam(bottom,bottom+Vector3(0,2.97,0),.32,.36,IRON)
					m.beam(bottom+Vector3(0,2.97,0),bottom+Vector3(6.5,2.97,0),.48,.51,VERDE)
					m.beam(bottom+Vector3(0,2.76,0),bottom+Vector3(3.25,4.8,-1.21),.31,.44,ALLOY)
					m.beam(bottom+Vector3(3.25,4.8,-1.21),bottom+Vector3(6.5,2.76,0),.31,.44,ALLOY)
			3:
				var a := Vector3(-9.93,0.,9.7)
				var b := Vector3(9.93,0.,9.7)
				var c := b+Vector3.UP*(5.58 if face%2==0 else .96)
				var d := a+Vector3.UP*(.96 if face%2==0 else 5.58)
				m.face(a,b,c,d,BLUE,K.GLASS)
				m.face(d,c,b,a,IRON,K.METAL)
				m.beam(d,c,.32,.47,ALLOY)
				m.beam(a,d,.29,.54,ALLOY)
	preload("res://native/urban_art/roofscape.gd").terrace(m,zone)
	return m.bake()

# Distinct bases to the street columns and falsework above open arcades.
static func portico(m: K, area: int, style: int, head: float, open: bool):
	if open:
		for x in [-7.5,-2.5,2.5,7.5]:
			var h := 1.32 if area==1 else .93
			for i in 8:
				var a := PI*float(i)/8.
				var b := PI*float(i+1)/8.
				var start := Vector3(x+2.49*cos(a),head-h+h*sin(a),.265)
				var end := Vector3(x+2.49*cos(b),head-h+h*sin(b),.265)
				m.beam(start,end,.24,.39,BONE if area==1 else ALLOY,K.STONE)
		return
	var w := 20./float([8,6,10,9][area])
	for i in range(0,roundi(20./w)+1,2 if style%2 else 3):
		var x := -10.+w*i
		if area==3:
			m.beam(Vector3(x,.06,.31),Vector3(x+(.71 if i%2 else -.71),3.88,.32),.21,.38,ALLOY)
			continue
		var c := [BONE,BRICK,VERDE][area] as Color
		m.jamb(Vector3(x,1.93,.256),Vector3(.46,3.86,.67),c,K.STONE)
		for row in [.21,3.61]:
			m.jamb(Vector3(x,row,.29),Vector3(.65,.41,.78),BONE)
			m.jamb(Vector3(x,row+.185,.32),Vector3(.68,.071,.81),BRONZE,K.METAL)
