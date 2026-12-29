extends RefCounted
## Additions to the existing ServiceElevation index buffers. Ground = -0.09.
## Keep the two entries, their steps, supply cabinet and fire ladder clear.
const K = preload("res://native/architecture_mesh.gd")
const CAP = Color("dbe1e4")
const DIRTY = Color("a6aaa7")
const METAL = Color("414c56")
const FLUE = Color("89503b")
const OCHRE = Color("bb843d")
const FRAME = Color("b1a78c")
const SHADOW = Color("253740")
const TEAL = Color("40636c")

static func court(m: K, area: int, floors: int, phase: int):
	var hand := 1. if phase else -1.
	var x := 5.18*hand
	var industry := area in [2,3,6,7]
	var enamel := FLUE if area in [1,2,6] else TEAL
	if industry or (area==0 and floors<7):
		# Attached garage or maintenance entrance. The shutter rolls under
		# a projecting drum, between a pair of oxide-stained guide channels.
		var w := 4.06 if industry else 3.1
		var h := 3.74 if industry else 2.38
		m.jamb(Vector3(x,h*.5,.34),Vector3(w+.49,h,.78),METAL,K.METAL)
		m.jamb(Vector3(x,h*.5,.74),Vector3(w,h,.063),enamel,K.PAINT)
		for side in [-1.,1.]:
			m.jamb(Vector3(x+side*(w*.5+.066),h*.5,.797),Vector3(.156,h,.37),FRAME,K.OXIDE)
		m.box(Vector3(x,h+.14,.83),Vector3(w+.81,.34,1.79),METAL,K.METAL,Basis(Vector3.RIGHT,.095))
		m.box(Vector3(x,h+.37,.82),Vector3(w+.84,.132,1.81),CAP,K.SNOW,Basis(Vector3.RIGHT,.095))
		m.fine_detail = true
		for rib in range(1,ceili(h/.267)):
			m.jamb(Vector3(x,rib*.267,.79),Vector3(w,.024,.052),METAL,K.METAL)
		for s in [-1.,1.]:
			var post := Vector3(x+(w*.5+.28)*s,0,1.46)
			m.taper(post,.81,.086,.079,OCHRE,K.PAINT,6)
			m.taper(post+Vector3.UP*.41,.173,.089,.086,METAL,K.METAL,6)
			m.taper(post+Vector3.UP*.804,.04,.081,.003,CAP,K.SNOW,6)
		m.fine_detail = false
	else:
		# Curved end to the projecting sheltered path. Open on all three
		# sides for the existing central stair. Glass is set back 190 mm.
		var length := 5.55 if area==1 else 4.45
		var glass := area in [4,5]
		var rise := .72 if area==1 else .34
		for i in 6:
			var a := PI*i/6.
			var b := a+PI/6.
			var p := Vector3(x-length*.5*cos(a),2.86+rise*sin(a),2.21)
			var q := Vector3(x-length*.5*cos(b),2.86+rise*sin(b),2.21)
			m.face(p,q,q-Vector3.BACK*2.21,p-Vector3.BACK*2.21,CAP,K.SNOW)
			m.beam(p,q,.124,.165,enamel)
		for s in [-1.,1.]:
			var at := Vector3(x+s*length*.482,.0,1.97)
			m.taper(at,.25,.154,.122,METAL,K.OXIDE)
			m.taper(at+Vector3.UP*.25,2.61,.084,.075,METAL,K.METAL)
			m.beam(at+Vector3.UP*2.18,at+Vector3(-s*.53,2.93,0),.068,.073,FRAME)
			m.beam(at+Vector3.UP*2.12,at+Vector3(0,2.87,-.93),.082,.072,FRAME)
		if glass:
			m.jamb(Vector3(x,1.51,.39),Vector3(3.91,2.13,.24),SHADOW,K.GLASS)
			for i in 6: m.jamb(Vector3(x+(i-2.5)*.79,1.51,.56),Vector3(.088,2.26,.28),FRAME,K.METAL)
	# Paving seams on a ploughed strip, offset parking stops and a windrow
	# at its outer edge. Ends sink below grade, no free-floating caps.
	m.fine_detail = true
	var width := 5.5 if industry else 5.
	for j in 4:
		m.box(Vector3(x,.003,1.01+j*1.74),Vector3(width,.03,1.718),Color("837d73") if j%3 else Color("737475"),K.STONE)
	if industry:
		for s in [-1.,1.]:
			m.strip(Vector3(x+2.38*s,.024,2.),Vector3(x+2.38*s,.024,6.87),.076,Vector3.UP,OCHRE,K.PAINT)
	else:
		for j in 4:
			var post := Vector3(x+2.44*hand,-.02,2.19+j*1.26)
			m.taper(post,.78,.039,.034,METAL,K.OXIDE,5)
		for y in [.29,.719]:
			m.beam(Vector3(x+2.44*hand,y,2.19),Vector3(x+2.44*hand,y,5.97),.047,.047,METAL)
	var last: Array[Vector3] = []
	for j in 9:
		var here := Vector3(x+hand*(width*.5+.48+.066*cos(j*4.)),0,1.+.813*j)
		var h := (.28+.098*sin(j*1.31+area)+.081*cos(j*3.6)) if j>0 and j<8 else -.035
		var cut: Array[Vector3] = [here+Vector3(-.52,-.041,0),here+Vector3(-.14,h,0),here+Vector3(.21,h*.84,0),here+Vector3(.61,-.044,0)]
		if j:
			for i in 3: m.face(last[i],cut[i],cut[i+1],last[i+1],CAP if i==1 else DIRTY,K.SNOW)
		last = cut
	m.fine_detail = false

static func industrial(m: K, area: int, variant: int, height: float):
	# The lattice runs along the door lintel, separate from the crane track.
	var y := minf(height-.12,5.99 if area==7 else 5.56)
	var span := 7.41 if area==7 else 4.36
	var v := OCHRE if area==3 else (FLUE if area==2 else METAL)
	m.box(Vector3(0,y,.82),Vector3(span*2.,.184,1.68),v,K.METAL)
	m.box(Vector3(0,y+.127,.91),Vector3(span*2.+.15,.108,1.73),CAP,K.SNOW)
	for side in [-1.,1.]:
		m.beam(Vector3(span*side,y-1.34,.35),Vector3(span*side,y-.07,1.43),.13,.14,v,K.OXIDE)
	if area==7 or (area==2 and variant==1):
		for i in 8:
			var x := (i-4.)*span*.25
			var p := Vector3(x,y-.16,1.41)
			var q := p+Vector3(span*.25,0,0)
			var t := (p+q)*.5-Vector3.UP*(.24 if area==7 else .52)
			m.beam(p,t,.075,.076,METAL)
			m.beam(t,q,.075,.076,METAL)
		m.beam(Vector3(-span,y-(.4 if area==7 else .68),1.41),Vector3(span,y-(.4 if area==7 else .68),1.41),.09,.12,v)
	elif area==6:
		for j in 2:
			var at := Vector3(6.12+.48*j,0.,.87)
			m.taper(at,height,.18,.18,FLUE if j else METAL,K.OXIDE)
			for i in range(1,ceili(height/3.15)):
				m.taper(at+Vector3.UP*i*3.15,.117,.23,.23,FRAME,K.METAL)
