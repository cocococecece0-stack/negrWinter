extends RefCounted
## Detail profiles use the existing joinery stream. No new materials or
## physics bodies per shop, and no extra draw for the close index buffer.
const Kit = preload("res://native/xinhai_joinery.gd")
const IRON := Color("20333c")
const RED := Color("ab3924")
const AGED := Color("997041")
const GILT := Color("ddb069")
const BLUE := Color("3e7982")
const BONE := Color("e5dbc2")
const TEAL := Color("215159")
const AMBER := Color("ffb768")

# A turned section. The last segment returns to the centre for a closed cap.
static func lathe(m: Kit, p: Vector3, profile: Array, tint: Color, finish: int, sides := 8):
	for j in range(1,profile.size()):
		var a: Vector2 = profile[j-1]
		var b: Vector2 = profile[j]
		if a.x==b.x: continue
		m.taper(p+Vector3.UP*a.x,b.x-a.x,a.y,b.y,tint,finish,sides)

static func tea(m: Kit, p: Vector3, style: int):
	var glaze: Color = [BONE,BLUE,RED][posmod(style,3)]
	lathe(m,p,[Vector2(0,.10),Vector2(.13,.22),Vector2(.27,.195),Vector2(.32,.083),Vector2(.35,.117),Vector2(.37,.007)],glaze,Kit.PAINT)
	m.taper(p+Vector3.UP*.37,.043,.04,.032,AGED,Kit.ASH)
	m.beam(p+Vector3(.15,.16,0),p+Vector3(.32,.29,0),.091,.086,glaze,Kit.PAINT)
	for i in 4:
		var a := (i-2)*PI*.25
		m.beam(p+Vector3(-.165-.14*cos(a),.19+.129*sin(a),0),p+Vector3(-.165-.14*cos(a+PI*.25),.19+.129*sin(a+PI*.25),0),.035,.042,AGED)

static func shop(m: Kit, plan: int):
	# Deep bronze window reveals, folded fabric valances and timber screens.
	var fabric: Color = [RED,TEAL,IRON,BLUE,TEAL,RED][plan]
	for i in 6:
		var x := (i-2.5)*4.3
		for y in [.58,2.92,3.48]:
			m.jamb(Vector3(x,y,.34),Vector3(4.17,.082,.134),AGED,Kit.METAL)
		m.fine_detail = true
		for k in 5:
			var at := Vector3(x+(k-2)*.81,3.21,.37)
			m.jamb(at,Vector3(.047,.54,.11),GILT,Kit.METAL)
			m.beam(at+Vector3(-.39,-.24,0),at+Vector3(.39,.24,0),.038,.039,AGED)
		if (plan+i)%3==0:
			for j in 6:
				var pos := Vector3(x+(j-2.5)*.662,3.24,.94)
				var cloth := BONE if j%2==0 else fabric
				m.box(pos,Vector3(.66,.033,1.16),cloth,Kit.CLOTH,Basis(Vector3.RIGHT,.31))
				m.face(pos+Vector3(-.33,-.39,.55),pos+Vector3(.33,-.39,.55),pos+Vector3(.33,-.166,.55),pos+Vector3(-.33,-.166,.55),cloth,Kit.CLOTH)
		elif (plan+i)%3==1:
			m.box(Vector3(x,2.19,.45),Vector3(3.92,.071,.38),AGED,Kit.ASH)
			for j in 3:
				tea(m,Vector3(x+j-1.,2.23,.49),plan+j)
		else:
			for k in 6:
				var h := .27+.43*absf(sin(k*3.83+plan))
				var p := Vector3(x+1.61-k*.61,3.38,.91)
				m.taper(p-Vector3.UP*h,h,.013,.013,IRON,Kit.METAL,4)
				m.taper(p-Vector3.UP*(h+.146),.15,.103,.052,AMBER,Kit.LIGHT)
		m.fine_detail = false

static func plant(m: Kit, p: Vector3, scale: float):
	# Split-system condenser, grille, fan hub and folded condensate pipe.
	var prior := m.pose
	m.pose = prior*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),p)
	m.box(Vector3.ZERO,Vector3(1.18,.71,.47),BONE,Kit.METAL)
	m.fine_detail = true
	m.jamb(Vector3(-.145,0,.245),Vector3(.736,.63,.04),IRON,Kit.METAL)
	for i in 6:
		var a := i*TAU/6.
		m.box(Vector3(-.145+.144*cos(a),.144*sin(a),.277),Vector3(.24,.092,.019),BLUE,Kit.METAL,Basis(Vector3.BACK,a+.27))
	for i in 9:
		m.jamb(Vector3(-.145,(i-4)*.067,.305),Vector3(.73,.017,.02),BONE,Kit.METAL)
	for x in [-.43,.43]:
		m.box(Vector3(x,-.38,-.033),Vector3(.063,.054,.59),IRON,Kit.METAL)
	m.beam(Vector3(.56,.13,0),Vector3(.84,.13,0),.061,.064,AGED)
	m.taper(Vector3(.84,-.81,0),.97,.039,.039,BONE,Kit.PAINT,6)
	m.fine_detail = false
	m.pose = prior

static func balcony(m: Kit, plan: int):
	# Attachment plane at +10 m, lateral returns on both ends.
	for s: float in [-1.,1.]:
		var x := s*(9.-plan%3*2.)
		for i in 4:
			var p := Vector3(x-s*2.85,i*8.+(3. if plan%2 and s>0 else .2),10.72)
			for edge: float in [-1.,1.]:
				m.box(p+Vector3(edge*2.77,.75,0),Vector3(.076,1.14,1.32),TEAL,Kit.GLASS)
			m.fine_detail = true
			for col in 5:
				m.jamb(p+Vector3((col-2)*1.34,1.33,-.61),Vector3(.062,2.58,.12),BONE,Kit.METAL)
			m.jamb(p+Vector3(0,2.64,-.61),Vector3(5.52,.113,.18),IRON,Kit.METAL)
			m.fine_detail = false
			if i==(plan+int(s>0))%3: plant(m,p+Vector3(s*1.95,1.89,-.31),.92)

static func waterfront(m: Kit):
	# Mooring rings, bollards, tide marks and rope ladders mounted on the
	# water side of the existing barrier. Keep the ferry berth at x=26 clear.
	for bank: float in [-1.,1.]:
		for side: float in [-1.,1.]:
			for k in 3:
				var x := side*(7.+k*13.)
				var p := Vector3(x,.017,bank*9.64)
				m.box(p-Vector3.UP*.22,Vector3(.71,.43,.76),TEAL,Kit.STONE)
				lathe(m,p,[Vector2(0,.22),Vector2(.056,.23),Vector2(.082,.13),Vector2(.32,.119),Vector2(.38,.21),Vector2(.46,.2),Vector2(.47,.005)],IRON,Kit.METAL)
				m.fine_detail = true
				m.taper(p+Vector3.UP*.27,.061,.134,.134,GILT,Kit.METAL)
				for row in 4:
					m.box(p+Vector3(0,-.083-row*.14,-.396*bank),Vector3(.38 if row%2 else .17,.037,.028),BONE,Kit.PAINT)
				m.fine_detail = false
			var q := Vector3(side*15.,0,9.26*bank)
			for edge: float in [-1.,1.]:
				var r := q+Vector3(.35*edge,0,0)
				m.taper(r-Vector3.UP*.83,1.62,.045,.045,AGED,Kit.METAL)
				m.beam(r+Vector3.UP*.75,r+Vector3(0,.75,bank*.92),.088,.088,AGED)
			for i in 5:
				m.box(q+Vector3(0,.55-.31*i,0),Vector3(.73,.061,.063),GILT,Kit.METAL)
