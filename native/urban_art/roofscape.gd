extends RefCounted
## Outer profiles are shared by the near crown and its long-distance batch.
## Attach to the surveyed roof datum, never to the camera or the street.
const M = preload("res://native/architecture_mesh.gd")
const TIN := Color("52616a")
const VERDIGRIS := Color("42655e")
const COPPER := Color("926440")
const ICE := Color("c4cfd7")
const GLASS := Color("375064")
const CARBON := Color("2e353d")
const SAND := Color("baa68b")

# Watertight pitched monitor. A dark end and upright glass face distinguish
# a roof light from a solid service enclosure even at the final sector LOD.
static func monitor(m: M, p: Vector3, w: float, d: float, h: float, rise: float, wall: Color, snow: bool):
	var a := p+Vector3(-w,0,d)
	var b := p+Vector3(w,0,d)
	var c := p+Vector3(w,0,-d)
	var e := p+Vector3(-w,0,-d)
	var u := Vector3.UP*h
	var v := Vector3.UP*(h+rise)
	m.face(a,b,b+u,a+u,GLASS,M.GLASS)
	m.face(b,c,c+v,b+u,wall,M.METAL)
	m.face(c,e,e+v,c+v,wall,M.METAL)
	m.face(e,a,a+u,e+v,wall,M.METAL)
	m.face(a+u,b+u,c+v,e+v,ICE if snow else TIN,M.SNOW if snow else M.METAL)

static func winter(m: M, area: int, near: bool, pitch := 3.84):
	m.pose = Transform3D.IDENTITY
	m.fine_detail = false
	match area:
		0:
			# Step-free stair overrun and the duct to the lift house.
			monitor(m,Vector3(4.83,-.11,2.88),1.52,2.21,2.47,.81,TIN,true)
			monitor(m,Vector3(2.41,-.11,4.04),1.31,.72,1.04,.27,CARBON,true)
			# Low hip of the stair enclosure runs over the steps. The same
			# rake remains on the outer-sector crown.
			monitor(m,Vector3(4.83,2.25,2.88),1.85,2.36,.37,1.57,CARBON,true)
		1:
			# Ventilating strip sits astride both pitches. The far version
			# inherits the exact scale applied to the 3.84 m sector ridge.
			monitor(m,Vector3(-.32,pitch*.64,-2.7),1.43,4.43,pitch*.44,pitch*.025,TIN,true)
		2:
			# Extraction chambers occupy the valleys between north lights.
			for x in [-3.47,3.42]:
				monitor(m,Vector3(x+.73,.03,-2.48),1.21,3.37,2.61,.41,COPPER,true)
			# Tapered collector straddles the sawtooth, not the ridge vent.
			m.taper(Vector3(6.94,-.035,4.33),4.605,1.68,.86,COPPER,M.OXIDE,6)
			m.taper(Vector3(6.94,4.57,4.33),2.57,.86,.71,TIN,M.METAL,6)
			m.taper(Vector3(6.94,7.14,4.33),.31,.88,.86,CARBON,M.METAL,6)
		3,7:
			# Paired end lanterns on a freight shed. A continuous spine on
			# a hangar terminates short of the transverse steel arch.
			var h := 5.2 if area==7 else 3.65
			if area==7:
				monitor(m,Vector3(0,h-.67,-.79),1.41,7.48,.85,.05,TIN,true)
			else:
				for z in [-4.62,4.62]:
					monitor(m,Vector3(.39,h-.66,z),2.12,2.06,.81,-.035,COPPER,true)
		4:
			for x in [-5.7,1.45]:
				monitor(m,Vector3(x,-.11,-7.18),2.16,1.28,1.68,1.36,VERDIGRIS,true)
		5:
			# Low bank of acoustic screens around the studio, below the mast.
			for side in [-1.,1.]:
				monitor(m,Vector3(-.76,-.18,side*7.02),5.18,1.05,2.18,-.74,CARBON,true)
		6:
			monitor(m,Vector3(.38,-.18,-2.),2.29,5.39,3.11,1.29,COPPER,true)
			m.beam(Vector3(-5.,4.53,3.),Vector3(5.,4.53,3.),.68,1.16,TIN)
	if not near: return
	m.fine_detail = true
	match area:
		0,4,5:
			var p: Vector3 = [Vector3(4.83,0,5.12),Vector3(-5.7,0,-5.88),Vector3(-.76,0,8.11)][[0,4,5].find(area)]
			var height := 1.55 if area==4 else 2.07
			for i in range(-2,3):
				m.beam(p+Vector3.RIGHT*i*.64,p+Vector3(i*.64,height,0),.081,.115,TIN)
			m.beam(p+Vector3(-1.53,height,0),p+Vector3(1.53,height,0),.105,.22,ICE,M.SNOW)
		1:
			# The original battens sat inside the monitor. Dress the visible
			# top sheet at its real pitch, without six hidden faces per rib.
			for j in 7:
				var z := j*1.34-6.57
				var y := pitch*(1.08+.025*(1.73-z)/8.86)+.012
				m.strip(Vector3(-1.75,y,z),Vector3(1.11,y,z),.098,Vector3.UP,TIN)
		2,3,6,7:
			for i in 4:
				var z := -4.73+i*.39
				var x := 0.
				var y := 0.
				var radius := 1.23
				match area:
					2:
						x = -2.74
						radius = 1.12
						y = 2.64+.41*(.89-z)/6.74
					3:
						x = .39
						y = 3.80-.035*(-2.56-z)/4.12
					6: y = 2.93+1.29*(3.39-z)/10.78
					7: y = 5.38+.05*(6.69-z)/14.96
				m.beam(Vector3(x-radius,y,z),Vector3(x+radius,y,z),.105,.14,TIN)
	m.fine_detail = false

# All stepped terraces in the distant and street views share one crest
# model per district. Keep lift and plant access in the centre free.
static func terrace(m: M, zone: int):
	m.pose = Transform3D.IDENTITY
	m.fine_detail = false
	match zone:
		0:
			for s in [-1.,1.]:
				for x in [-1.55,0.,1.55]:
					var p := Vector3(x,.0,s*8.67)
					m.taper(p,5.6-absf(x)*.82,.83,.41,SAND,M.STONE,4)
					m.taper(p+Vector3.UP*(5.6-absf(x)*.82),.27,.43,.27,COPPER,M.METAL,4)
		1:
			monitor(m,Vector3(6.23,-.12,5.19),2.01,2.86,3.81,1.21,VERDIGRIS,false)
			m.beam(Vector3(4.08,3.72,8.08),Vector3(8.35,3.72,8.08),.23,.49,COPPER)
		2:
			for s in [-1.,1.]:
				monitor(m,Vector3(7.78*s,-.14,-.71),1.28,5.88,1.19,1.72,VERDIGRIS,false)
		3:
			# Open wedge with paired swept top chords.
			for s in [-1.,1.]:
				var a := Vector3(9.56*s,5.61,-9.61*s)
				var b := Vector3(6.09*s,1.26,-1.17*s)
				m.beam(a,b,.35,.52,TIN)
				m.beam(b,b-Vector3.UP*1.32,.31,.47,VERDIGRIS)
				m.beam(a,Vector3(a.x,0,a.z),.29,.44,TIN)

static func canal(m: M, region: int, wide: bool):
	if region==2:
		# Capped and banded process vents against the metal north lights.
		for j in 2 if wide else 3:
			var at := Vector3(10.29-j*1.47,-.14,8.7)
			var h := 2.48-.45*(j%2)
			m.taper(at,h,.43,.39,TIN,M.OXIDE,8)
			m.taper(at+Vector3.UP*(h-.04),.21,.52,.54,COPPER,M.METAL,8)
			m.taper(at+Vector3.UP*(h+.17),.21,.54,.03,TIN,M.METAL,8)
		return
	var width := 9.66 if wide else 6.92
	# Return the swept ridge around both corners. The existing eave is
	# straight along depth and would otherwise read as an unsupported ribbon.
	for s in [-1.,1.]:
		var last := Vector3(s*width,2.41,11.24)
		for j in range(1,5):
			var t := j*.25
			var p := Vector3(s*(width+2.61*t),2.41-.73*sin(t*PI)+.38*t,11.24-3.61*t)
			var tail := Vector3(-s*1.21,.26,-.98)
			m.face(last,p,p+tail,last+tail,VERDIGRIS,M.TILE)
			m.face(p,last,last+tail,p+tail,CARBON,M.ASH)
			m.beam(last,p,.16,.19,COPPER if region==0 else TIN)
			if j==3:
				var foot := Vector3(p.x-s*.71,-.15,p.z-.41)
				m.beam(foot,p,.26,.31,VERDIGRIS if region else COPPER,M.ASH)
			last = p
		# Two-part ridge terminal above the last purlin, also on the skyline.
		var horn := last+Vector3(-s*.46,.08,-.39)
		var tip := horn+Vector3(s*.53,.64 if region==0 else 1.09,-.42)
		m.beam(horn,tip,.184,.266,TIN if region==0 else VERDIGRIS,M.TILE)
		m.taper(tip-Vector3.UP*.084,.237,.168,.06,COPPER,M.METAL,6)
