extends RefCounted
## Crown and lower cornice are fitted to the same bearing. No models
## occupy reserved galleries, station landings, monorail or quay berths.
const K=preload("res://native/architecture_mesh.gd")
const P=preload("res://native/horizon/parcel.gd")
const SAND=Color("c3b293")
const PATINA=Color("44756c")
const FRAME=Color("36434b")
const BRONZE=Color("9f7753")
const NICKEL=Color("97a8ac")
const BLUE=Color("395866")

static func fit(r:P.Lot,key:Vector2i) -> Array:
	if key in P.Business.ANCHORS or r.kind not in [P.Use.SOLID,P.Use.ARCADE]: return []
	var zone:=P.zone(key)
	# Keep the reference promenade and the central podiums intact.
	if key.x==70 and key.y in [3,4]: return []
	var block:=hash(Vector2i(floori(key.x*.5),key.y))
	if ((r.id.z+block+key.y)&3)==3: return []
	var xside:=key.x<=72 or key.x>=88 or (block&2 and absi(key.y)<8)
	var side:=Vector3(signf(r.base.x),0,0) if xside else Vector3(0,0,signf(r.base.z))
	var basis:=Basis(Vector3.UP,atan2(side.x,side.z))
	var depth:=absf(side.dot(r.extent))
	var span:=absf(basis.x.dot(r.extent))
	var seat:=r.position()+side*(depth*.5-.125)
	# The lower band is entirely above the 5 m colonnade. A parapet
	# continues around the deck on both public and private elevations.
	seat.y=5.48
	var scale_y:=(r.extent.y-5.57)/30.
	return [9+zone,Transform3D(basis.scaled_local(Vector3(span/20.,scale_y,1.)),seat)]

# Close the glazed gables with single, outward-facing triangles.
static func gable(m:K,a:Vector3,b:Vector3,c:Vector3):
	var start:=m.vertices.size()
	var normal:=(m.pose.basis*(b-a).cross(c-a)).normalized()
	for pt:Vector3 in [a,b,c]:
		m.vertices.append(m.pose*pt)
		m.normals.append(normal)
		m.colors.append(BLUE)
		m.finishes.append(Vector2(K.GLASS,0.))
	var tri:=PackedInt32Array([start,start+2,start+1])
	m.indices.append_array(tri)
	if m.lod_error>0. and not m.fine_detail: m.distant.append_array(tri)

static func mesh(m:K,zone:int,lod:int):
	var trim:Color=[BRONZE,PATINA,SAND,NICKEL][zone]
	var mantle:Color=[Color("78828b"),Color("975946"),Color("728c81"),BLUE][zone]
	var bays:int=[3,5,3,2][zone]
	var width:=18./bays
	var reach:float=[1.05,.78,1.84,1.44][zone]
	# A second, offset mass behind the cornice. Keep it within the building
	# footprint, with the glazed upper floor set back from the street.
	var roof_hand:float=-1. if zone in [0,2] else 1.
	var width_m:float=[7.9,5.73,8.14,9.57][zone]
	var base_at:=Vector3(roof_hand*(9.-width_m*.5),30.,-4.36)
	var lift:float=[2.65,1.38,2.41,4.83][zone]
	m.box(base_at+Vector3.UP*lift*.5,Vector3(width_m,lift,3.31),BLUE if zone!=1 else mantle,K.GLASS if zone!=1 else 12)
	m.box(base_at+Vector3.UP*(lift+.098),Vector3(width_m+.6,.196,3.76),trim,K.METAL)
	if zone==0 or zone==3:
		var roof:=base_at+Vector3(-roof_hand*1.42,lift+.196,-.16)
		m.box(roof+Vector3.UP*.61,Vector3(width_m-.72,1.22,2.73),FRAME,K.METAL)
		m.box(roof+Vector3(-roof_hand*1.87,1.76,0.),Vector3(width_m*.46,1.09,2.12),mantle,K.METAL)
	elif zone==1:
		for j in 2:
			m.taper(base_at+Vector3(1.48-2.86*j,lift,-.27),1.74,.39,.35,BRONZE,K.OXIDE,6)
	if lod<2:
		for j in 5:
			var mullion_at:=base_at+Vector3((j*.25-.5)*width_m,lift*.5,1.73)
			m.jamb(mullion_at,Vector3(.121,lift,.27),trim,K.METAL)
		# Projecting transoms above the existing arcade, never across
		# the colonnade footprint. No lit patch over a usable doorway.
		var shelf:=Vector3(0,.41,reach+.19)
		m.box(shelf,Vector3(18.96,.19,1.03),FRAME,K.METAL)
		for i in bays:
			var mullion_at:=shelf+Vector3(-9.+width*(i+.5),.56,.35)
			m.jamb(mullion_at,Vector3(width-.17,.93,.17),BLUE if i%2==0 else mantle,K.GLASS)
			m.box(mullion_at+Vector3(0,.49,.093),Vector3(width-.12,.083,.37),trim,K.METAL)
			if lod==0:
				m.beam(mullion_at+Vector3(.32*width,-.356,-.23),mullion_at+Vector3(.32*width,.42,-.88),.105,.128,trim)
				m.jamb(mullion_at+Vector3(0,-.19,.104),Vector3(width*.72,.048,.065),SAND,K.LIGHT)
	# Inverted U stone arcade, ribbed stock exchange and paired sail
	# fins deliberately leave large areas of the original windows visible.
	for i in bays+1:
		var x:float=i*width-9.
		var height:float=30.
		if zone==0: height+=5.4 if i in [1,2] else 1.
		if zone==3: height+=[8.,4.5,.8][i]
		var thick:=.6 if zone==0 else .32
		if zone!=2 or i in [0,bays]:
			# Fins below the cornice have a solid wall on the fourth side.
			# Keep a cap on the projecting end, even at roof level.
			if zone in [1,2]:
				m.jamb(Vector3(x,height*.5,reach*.43),Vector3(thick,height,reach),mantle,12 if zone==1 else K.METAL)
			else:
				m.box(Vector3(x,height*.5,reach*.43),Vector3(thick,height,reach),mantle,K.METAL)
		if lod==2: continue
		if zone in [0,3]:
			var edge:=x+signf(x)*.42
			var a:=Vector3(x-.21,0,reach-.14)
			var b:=Vector3(edge+.21,0,reach+.58)
			var cap:=Vector3.UP*(height-.7)
			m.face(a,b,b+cap,a+cap,trim,K.METAL)
			m.face(b,b-Vector3.BACK*(reach+.62),b+cap-Vector3.BACK*(reach+.62),b+cap,FRAME,K.METAL)
			m.box(Vector3(x,height-.31,reach*.56),Vector3(.88,.63,reach*1.33),trim,K.METAL)
		if lod or i==bays: continue
		if zone==1:
			# Projecting keystone with radiating joints over each window.
			for j in 9:
				var a:float=j*PI/9.+.016
				var b:float=(j+1)*PI/9.-.016
				var left:=Vector3(cos(a),sin(a),0)
				var right:=Vector3(cos(b),sin(b),0)
				var p:=Vector3(x+width*.5,2.72,.36)
				var r:=1.36
				var R:=1.64 if j!=4 else 1.87
				m.face(p+left*r,p+left*R,p+right*R,p+right*r,SAND,13)
				m.face(p+left*r,p+right*r,p+right*r-Vector3.BACK*.52,p+left*r-Vector3.BACK*.52,FRAME,13)
		elif zone==2:
			m.beam(Vector3(x,.18,.17),Vector3(x+1.51,3.95,1.37),.2,.29,trim)
			m.beam(Vector3(x+width,.18,.17),Vector3(x+width-1.51,3.95,1.37),.2,.29,trim)
	# Raised ventilation monitors and a recessed crown, modelled on all
	# three cuts. No per-lot light, shadow draw, pole or roof trigger.
	if zone==1:
		for side:float in [-1.,1.]:
			var end:=Vector3(side*5.38,31.22,-.91)
			m.box(end,Vector3(3.91,2.61,1.87),mantle,12)
			m.box(end+Vector3.UP*1.35,Vector3(4.09,.21,2.07),SAND,13)
			if lod<2:
				m.jamb(end+Vector3.BACK*.94,Vector3(3.09,1.63,.21),FRAME,K.METAL)
				for i in (5 if not lod else 2):
					m.jamb(end+Vector3(0,.63-i*(.31 if not lod else 1.21),1.095),Vector3(3.15,.126,.32),PATINA,K.METAL)
	elif zone==2:
		# Roof conservatory behind the third garden terrace.
		var a:=Vector3(-5.7,30.,-2.03)
		var b:=a+Vector3(0,2.94,.08)
		var c:=a+Vector3(0,1.08,2.15)
		var run:=Vector3.RIGHT*11.4
		gable(m,a,c,b)
		gable(m,a+run,b+run,c+run)
		for q in [b,c]:
			var above:Vector3=q+Vector3.RIGHT*11.4
			if q==b: m.face(q,above,a+run,a,FRAME,K.METAL)
			else: m.face(a,a+Vector3.RIGHT*11.4,above,q,BLUE,K.GLASS)
		m.face(c,c+Vector3.RIGHT*11.4,b+Vector3.RIGHT*11.4,b,BLUE,K.GLASS)
		if lod<2:
			for i in 7:
				var shift:=Vector3.RIGHT*1.90*i
				m.beam(c+shift,b+shift,.124,.149,PATINA)
	elif zone==3:
		m.beam(Vector3(-8.98,37.8,1.),Vector3(8.96,30.62,1.),.54,.72,NICKEL)
		if lod<2:
			m.beam(Vector3(-9.,30.3,.6),Vector3(-.18,34.16,.6),.29,.32,FRAME)
	elif lod<2:
		for side:float in [-1.,1.]:
			var start:=Vector3(3.04*side,35.12,.7)
			m.beam(start,start+Vector3(5.91*side,-4.18,0),.39,.49,BRONZE)
	if zone in [0,3]:
		var base:=3.6 if zone==0 else 6.
		var x:float=0. if zone==0 else -5.4
		m.box(Vector3(x,30.+base*.48,-1.52),Vector3(8.4,base,3.67),FRAME)
		m.box(Vector3(x,30.+base*1.1,-1.62),Vector3(5.7,base*.31,3.3),mantle,K.METAL)
		if lod==0:
			for i in 5:
				m.jamb(Vector3(x,30.6+i*base*.16,.48),Vector3(7.8,.14,.48),trim,K.METAL)
	for h:float in ([0.,30.] if zone!=2 else [0.,9.,19.,30.]):
		var lip:=Vector3(20.52,.57,reach+1.)
		m.box(Vector3(0,h,reach*.53),lip,trim,K.METAL)
		if lod<2:
			m.box(Vector3(0,h-.36,reach*.34),lip*Vector3(.99,.36,.81),FRAME,K.METAL)
			if zone==2:
				m.jamb(Vector3(0,h+1.,reach+.36),Vector3(19.8,1.31,.14),BLUE,K.GLASS)
				m.box(Vector3(0,h+1.71,reach+.35),Vector3(20.,.13,.2),NICKEL,K.METAL)
				if lod==0:
					for i in 11:
						m.box(Vector3(i*1.96-9.8,h+1.,reach+.46),Vector3(.065,1.47,.12),FRAME,K.METAL)
