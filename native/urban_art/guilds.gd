extends RefCounted
const M = preload("res://native/noctis_masonry.gd")

# The spire spring is .62 m above the pier. Heights include the finial
# and stay inside the original 8.8 m reserve. Six-sided lanterns, pinched
# belfries and split stone blades replace the repeated conical silhouette.
static func pier(m: M, shadow: M, p: Vector3, court: int, order: int):
	var h := 7.73-.56*order
	var v := Vector3.UP
	match court:
		0:
			# Slate skirt, drum and folded hood.
			m.taper(p,2.01,2.69,1.37,M.BASALT,M.ROOF)
			m.taper(p+v*2.01,1.78,1.37,1.26,M.SLATE)
			m.taper(p+v*3.79,.26,1.26,1.67,M.BRONZE,M.METAL)
			m.taper(p+v*4.05,h-4.55,1.67,.19,M.BASALT,M.ROOF)
			m.taper(p+v*(h-.5),.51,.19,.041,M.BRASS,M.METAL,5)
			shadow.taper(p,h,2.69,.16,M.BASALT,M.ROOF,5)
		1:
			m.taper(p,1.17,2.62,1.98,M.SLATE,M.STONE,6)
			# The bell hangs inside an open four-post timber frame.
			var y := h-2.86
			for i in 4:
				var axis := Vector3(cos(i*PI*.5),0,sin(i*PI*.5))
				m.taper(p+axis*1.52+v,y-.95,.34,.24,M.ASHLAR,M.STONE,4)
			m.taper(p+v*1.52,1.37,1.14,.52,M.BRONZE,M.METAL,6)
			m.taper(p+v*2.87,y-2.82,.46,.24,M.IRON,M.METAL,5)
			m.taper(p+v*y,.24,2.21,2.39,M.BRASS,M.METAL,6)
			m.taper(p+v*(y+.24),2.62,2.39,.14,M.BASALT,M.ROOF,6)
			shadow.taper(p,y,2.57,1.56,M.SLATE,M.STONE,5)
			shadow.taper(p+v*y,2.86,2.39,.14,M.BASALT,M.ROOF,5)
		2:
			m.taper(p,1.26,2.66,1.81,M.SLATE,M.STONE,6)
			for s in [-1.,1.]:
				var root := p+Vector3(.86*s,1.23,.41*s)
				var height := h-1.23-(2.49 if (s>0.)==(order%2==1) else 0.)
				m.taper(root,height*.65,1.18,.68,M.BASALT,M.ROOF,5)
				m.taper(root+v*height*.65,.22,.83,.87,M.BRASS,M.METAL,5)
				m.taper(root+v*(height*.65+.22),height*.35-.22,.87,.079,M.SLATE,M.ROOF,5)
				shadow.taper(root-v*1.26,height+1.26,1.39,.08,M.SLATE,M.ROOF,4)

# A six-sided streetside water spout in the joint below the two lamps.
# The upper stair is on the exterior side, behind this channel.
static func drain(m: M, district: int):
	var x := -1.15 if district%2==1 else 1.15
	var p := Vector3(x,4.82,1.73)
	m.beam(p,p+Vector3(0,-.23,.86),.22,.26,M.BASALT,M.STONE)
	m.beam(p+Vector3(0,-.84,0),p+Vector3(0,-.22,.58),.16,.22,M.BRONZE)
	var tip := p+Vector3(0,-.24,.84)
	m.taper(tip-Vector3.UP*.22,.28,.153,.111,M.BRONZE,M.METAL,6)
	for s in [-1.,1.]:
		m.taper(tip+Vector3(.103*s,.049,-.06),.223,.092,.014,M.ASHLAR,M.STONE,5)
	m.fine_detail = true
	for i in 3:
		var a := p+Vector3(0,-.055*i,.21*i)
		m.beam(a-Vector3.RIGHT*.163,a+Vector3.RIGHT*.163,.055,.31,M.BRONZE)
	m.fine_detail = false

static func portal(m: M, guild: int):
	# All the signs are suspended above the stone lintels. Nothing
	# intrudes into the existing 6 m passage or the glazed side bays.
	var base := Vector3(0,7.52,.94)
	if guild==0:
		for i in range(-2,3):
			var y := 1.54-.42*absi(i)
			var seat := base+Vector3(1.13*i,y,0)
			m.beam(seat-Vector3.BACK*.93,seat+Vector3.BACK*.34,.093,.124,M.BRONZE)
			m.taper(seat-Vector3.UP*.62,.64,.032,.031,M.IRON,M.METAL,5)
			m.taper(seat-Vector3.UP*.87,.28,.347,.09,M.BRONZE,M.METAL,6)
			m.taper(seat-Vector3.UP*1.48,.61,.233,.29,M.PANES[0],M.LIGHT,6)
			m.taper(seat-Vector3.UP*1.82,.36,.028,.31,M.BRONZE,M.METAL,6)
			m.fine_detail = true
			for j in 6:
				var u := Vector3(cos(j*TAU/6.),0,sin(j*TAU/6.))
				m.beam(seat-Vector3.UP*1.48+u*.24,seat-Vector3.UP*.87+u*.302,.04,.04,M.IRON)
			m.fine_detail = false
	elif guild==1:
		# Clockmakers' astrolabe with a stepped metal bezel.
		base += Vector3.UP*1.18
		m.box(base-Vector3.BACK*.49,Vector3(.29,2.44,1.12),M.BRONZE,M.METAL)
		m.wheel(base,1.47,.231,M.BRONZE,M.METAL,28)
		m.wheel(base,1.16,.077,M.BRASS,M.METAL,24)
		m.wheel(base,.33,.14,M.BRASS,M.METAL)
		for j in 12:
			var dir := m.radial(j*PI/6.)
			m.beam(base+dir*(.34 if j%3==0 else 1.11),base+dir*1.44,.087,.096,M.ASHLAR)
		for angle in [.91,2.98]:
			m.beam(base+Vector3.BACK*.16,base+Vector3.BACK*.16+m.radial(angle)*(1.14 if angle<1. else .86),.083,.12,M.BRASS)
	else:
		# Paired iron cheeks and a screw press, carved into the archivolt.
		for s in [-1.,1.]:
			var rail := base+Vector3(1.17*s,-.57,0.)
			m.beam(rail,rail+Vector3.UP*2.12,.226,.31,M.BRONZE)
			m.beam(rail+Vector3.UP*1.14,rail+Vector3.UP*1.14-Vector3.BACK*.94,.17,.18,M.IRON)
		for h in [-.39,.32,1.38]:
			m.box(base+Vector3.UP*h,Vector3(2.71,.21,.37),M.ASHLAR)
		m.taper(base+Vector3.UP*.4,1.72,.15,.15,M.IRON,M.METAL)
		m.beam(base+Vector3(-.79,1.89,0),base+Vector3(.79,1.89,0),.09,.09,M.BRASS)
		for k in 7:
			m.taper(base+Vector3.UP*(.48+k*.134),.082,.2,.13,M.BRASS,M.METAL)

# The workshop clock has a recessed slate dial, rolled brass bezel and
# hour studs. All depths come forward from the solid stone drum.
static func clock_face(m: M, p: Vector3, far: bool):
	var alloy := Color("806138")
	var rim := Color("997543")
	var patina := Color("3e5851")
	var z := Vector3.BACK
	var n := 24 if far else 48
	m.wheel(p,3.18,3.17,M.BASALT,M.STONE,n)
	m.wheel(p+z*.19,3.22,.27,alloy,M.METAL,n)
	m.wheel(p+z*.037,2.94,.175,patina,M.METAL,n)
	for j in n:
		var u := m.radial(j*TAU/n)
		var v := m.radial((j+1)*TAU/n)
		var a := p+u*2.95+z*.19
		var b := p+v*2.95+z*.19
		m.face(a,b,b-z*.192,a-z*.192,patina,M.METAL)
		a = p+u*3.22
		b = p+v*3.22
		m.face(b,a,a+z*.19,b+z*.19,alloy,M.METAL)
	m.wheel(p+z*.202,3.21,.047,rim,M.METAL,n)
	for j in 12:
		var r := m.radial(j*PI/6.)
		var at := p+z*.07
		m.strip(at+r*2.23,at+r*2.75,.14,z,rim,M.METAL)
		if j%3==0:
			m.strip(at+r*2.31+z*.02,at+r*2.68+z*.02,.057,z,M.AMBER,M.LIGHT)
		if not far:
			for t in range(1,5):
				var tick := m.radial((j*5+t)*TAU/60.)
				m.strip(at+tick*2.61,at+tick*2.75,.038,z,alloy,M.METAL)
	m.beam(p+z*.116,p+Vector3(-1.81,.86,.116),.17,.055,rim)
	m.beam(p+z*.168,p+Vector3(.84,1.45,.168),.217,.041,rim)
	m.wheel(p+z*.23,.218,.21,alloy,M.METAL,12)

# Arcades spring from the same 11 m bays. Stepped archivolts at the archive,
# split voussoirs on the fault and shallow, continuous bands in the cloister.
static func haunch(m: M, at: Vector3, court: int, j: int, rise: float):
	var saved := m.fine_detail
	m.fine_detail = true
	for side: float in [-1.,1.]:
		var pad := at+Vector3(4.23*side,-.36,0)
		m.taper(pad,.21,.69,.91,M.SLATE,M.STONE,8)
		m.taper(pad+Vector3.UP*.21,.15,.91,.89,M.ASHLAR,M.STONE,8)
		var skew := side*.51 if court==2 else 0.
		var spring := at+Vector3(side*3.27,rise*.73+skew,.13)
		var head := at+Vector3(side*4.92,rise+(.8 if court==1 else .21)+skew,.13)
		m.beam(spring,head,.46,.94,M.SLATE,M.STONE)
		m.beam(head,at+Vector3(side*4.91,-.13,.13),.48,.98,M.ASHLAR,M.STONE)
		if court==1 or (court==2 and (side>0.)==(j%2==1)):
			m.pinnacle(head,.85,2.95 if court==1 else 1.38)
		elif court==0:
			m.taper(head,.71,.48,.16,M.BRONZE,M.METAL,6)
	m.fine_detail = saved
