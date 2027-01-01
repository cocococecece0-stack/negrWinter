extends RefCounted
## All measurements are metres, +Z faces the street. These orders are part
## of the existing sector, with one transform stream for three mesh cuts.
const K=preload("res://native/architecture_mesh.gd")
const Plan=preload("res://native/horizon/parcel.gd")
const START=192
const Waterfront=preload("waterfront.gd")
const North=preload("north.gd")
const SLATE=Color("404b53")
const REVEAL=Color("353e43")
const GLASS=Color("476576")
const SNOW=Color("ced8d8")
const MARL=Color("aaa394")
const COPPER=Color("956447")
const BRICK=12
const ASHLAR=13

static func target(r:Plan.Lot) -> Array:
	var key:=Vector2i(r.id.x,r.id.y)
	var region:=r.district
	if not r.built() or r.entrance or key==Plan.CENTERS[region]: return []
	if region==8: return Waterfront.fit(r,key)
	if region==9: return preload("canal.gd").fit(r,key)
	if region>9: return []
	if region==0 and key.x==0 and key.y in [0,1]: return []
	# Deliberate ensembles on a pair of blocks, never the same four
	# corners. Do not advance the lot RNG or move an existing doorway.
	var line:=hash(Vector3i(floori(key.x/3.),floori(key.y/2.),region))
	if ((r.id.z+key.x+line)&3)>=2: return []
	var side:=Vector3(-signf(r.base.x),0,0) if line&8 else Vector3(0,0,-signf(r.base.z))
	var rot:=Basis(Vector3.UP,atan2(side.x,side.z))
	var width:=absf(rot.x.dot(r.extent))
	var depth:=absf(side.dot(r.extent))
	var at:=r.position()+side*(depth*.5-.04)+rot.x*width*(.16 if r.seed&32 else -.16)
	var industrial:=region in [2,3,6,7]
	var variant:=region
	var lift:=1.
	if industrial:
		lift=clampf((r.extent.y-.1)/9.45,.63,1.4)
	elif region==1:
		lift=minf(1.,r.floors/4.)
	else:
		if region==0 and line&1: variant=8
		at.y+=3.15*maxi(0,r.floors-5) if region==5 else 0.
	at.y-=.09
	return [variant,Transform3D(rot.scaled_local(Vector3(clampf(width/21.,.82,1.12),lift,1.)),at)]

# Compact extruded profile with clipped arrises. Each edge has its own
# face normal. The back of a reveal is set in by the depth of the returns.
static func slab(m:K,at:Vector3,w:float,d:float,h:float,paint:Color,finish:int,cut:=.09):
	var half:=w*.5
	var edge:=[Vector3(-half,0,0),Vector3(-half,0,d-cut),Vector3(cut-half,0,d),Vector3(half-cut,0,d),Vector3(half,0,d-cut),Vector3(half,0,0)]
	var up:=Vector3.UP*h
	for i in 5:
		var a:Vector3=at+edge[i]
		var b:Vector3=at+edge[i+1]
		m.face(a,b,b+up,a+up,paint,finish)
	m.face(at+up+edge[0],at+up+edge[1],at+up+edge[4],at+up+edge[5],paint,finish)
	m.face(at+up+edge[1],at+up+edge[2],at+up+edge[3],at+up+edge[4],paint,finish)
	m.face(at+edge[5],at+edge[4],at+edge[1],at+edge[0],paint.darkened(.18),finish)
	m.face(at+edge[4],at+edge[3],at+edge[2],at+edge[1],paint.darkened(.18),finish)

static func winter(m:K,style:int,lod:int):
	var deep:=style in [4,8]
	var count:=3 if style==1 else 4
	var w:=6.2 if deep else (3.8 if style!=1 else 4.46)
	var d:=1.57 if deep else (1.21 if style!=5 else 1.04)
	var tint:Color={0:Color("afafa1"),1:Color("975f50"),4:Color("938365"),5:Color("617986"),8:Color("76908e")}[style]
	var roof:=3.15*(count+1)-.16
	if lod==2:
		# The roof closes the top, the shell the back. One visible soffit.
		m.jamb(Vector3(0,(3.15+roof)*.5,d*.45),Vector3(w,roof-3.15,d*.94),tint)
		var side:=Vector3.RIGHT*w*.5
		var foot:=Vector3.UP*3.15
		var lip:=foot+Vector3.BACK*(d*.92)
		m.face(foot-side,foot+side,lip+side,lip-side,tint,K.STONE)
		# Keep the deep cut and the snow apron as full 3D forms at distance.
		var light:=Vector3(0,roof-1.61,d*.92+.012)
		var reveal:=side*.84
		var edge:=Vector3.UP*.74
		m.face(light-reveal-edge,light+reveal-edge,light+reveal+edge,light-reveal+edge,GLASS,K.GLASS)
		m.box(Vector3(0,roof,d*.52),Vector3(w+.39,.32,d*1.13),SNOW,K.SNOW)
		return
	for floor_no in count:
		var y:=3.15*(floor_no+1)
		# Cold boxed-in stair, alternating screened/open loggias and
		# the paired reading-room lights of the institute.
		var enclosed:=style in [4,5] or (floor_no+style)%3==0
		var depth:=d if enclosed or not deep else 1.21
		var p:=Vector3(0,y,0)
		slab(m,p,w+.24,depth+.13,.16,MARL,K.STONE)
		m.jamb(p+Vector3(0,.63,depth-.07),Vector3(w,.98,.12),tint,BRICK if style==1 else K.PAINT)
		for hand:float in [-1.,1.]:
			m.jamb(p+Vector3(hand*(w*.5-.08),1.55,depth*.5),Vector3(.16,3.06,depth),tint,K.STONE)
		var pane:=depth-.24 if enclosed else .18
		m.jamb(p+Vector3(0,1.62,pane),Vector3(w-.26,2.79,.11),GLASS,K.GLASS)
		if lod==0:
			North.sash(m,p,w,depth,enclosed,style,floor_no)
			for i in (6 if deep else 4):
				var x:=w*(float(i)/(5. if deep else 3.)-.5)
				m.jamb(p+Vector3(x,2.09,pane+.086),Vector3(.068,1.93,.088),SLATE,K.PAINT)
			m.box(p+Vector3(0,1.16,depth-.039),Vector3(w+.12,.074,.21),SLATE,K.METAL)
			m.jamb(p+Vector3(0,2.58,pane+.083),Vector3(w,.064,.082),MARL,K.PAINT)
			if not enclosed:
				for s in [-1.,1.]:
					m.beam(p+Vector3(s*(w*.5-.22),-.58,0),p+Vector3(s*(w*.5-.22),0,depth*.83),.076,.105,SLATE)
			if deep:
				m.jamb(p+Vector3(0,1.51,depth*.5),Vector3(.15,3.,depth+.18),MARL)
	slab(m,Vector3(0,roof,0),w+.45,d+.25,.19,SLATE,K.METAL)
	slab(m,Vector3(.027,roof+.185,.025),w+.33,d+.15,.094,SNOW,K.SNOW)
	if lod==0:
		North.entrance(m,w,style)
		var x:=w*.5+.16
		var pipe:=Vector3(x,0,.23)
		m.taper(pipe+Vector3.UP*.32,roof-.33,.065,.065,SLATE,K.METAL,7)
		m.beam(pipe+Vector3.UP*.34,pipe+Vector3(0,.13,.32),.13,.14,SLATE)
		for i in count+1: m.box(pipe+Vector3(0,.63+3.15*i,-.11),Vector3(.18,.076,.33),COPPER,K.OXIDE)
		slab(m,Vector3(-.14,2.73,0),3.03,1.8,.14,SLATE,K.PAINT)
		slab(m,Vector3(-.17,2.87,0),2.94,1.72,.09,SNOW,K.SNOW)
		for side:float in [-1.,1.]:
			m.beam(Vector3(side*1.14,3.63,0),Vector3(side*1.14,2.82,1.65),.046,.06,SLATE)

static func mill(m:K,style:int,lod:int):
	var c:Color={2:Color("894a39"),3:Color("3b626a"),6:Color("777968"),7:Color("998258")}[style]
	var count:=5 if style==7 else 3
	var length:=2.18*count
	var height:=6.34 if style!=6 else 7.15
	if lod==2:
		m.box(Vector3(0,height,.77),Vector3(length,2.4,1.6),c,K.METAL)
		m.box(Vector3(0,height+1.34,.95),Vector3(length+.46,.19,1.98),SNOW,K.SNOW)
		m.jamb(Vector3(0,height,1.63),Vector3(length-.24,1.38,.13),GLASS,K.GLASS)
		return
	m.jamb(Vector3(0,height,.79),Vector3(length,2.53,1.62),c,K.PAINT)
	for i in count:
		var x:=(i-(count-1)*.5)*2.18
		m.jamb(Vector3(x,height,1.65),Vector3(2.,1.54,.15),GLASS,K.GLASS)
		if lod==0:
			for j in [-1.,1.]:
				m.jamb(Vector3(x+j*.38,height,1.76),Vector3(.048,1.6,.1),SLATE,K.METAL)
			m.beam(Vector3(x-.99,height-.78,1.85),Vector3(x+.99,height+.78,1.85),.095,.16,c)
			m.beam(Vector3(x,height-2.2,0),Vector3(x,height-1.3,1.54),.15,.18,SLATE)
	slab(m,Vector3(0,height+1.24,0),length+.46,1.97,.19,SNOW,K.SNOW)
	slab(m,Vector3(0,height-1.41,0),length+.34,2.16,.16,SLATE,K.OXIDE)
	North.rack(m,height,length,style,lod)
	if style in [2,6]:
		for i in (3 if style==6 else 1):
			var p:=Vector3(-4.82+i*.44,0,.38)
			m.taper(p,8.28,.175,.175,c,K.OXIDE,7)
			if lod==0:
				for j in 4:
					m.taper(p+Vector3.UP*(.6+j*2.),.12,.211,.211,SLATE,K.METAL,7)
					m.box(p+Vector3(0,.63+j*2.,-.21),Vector3(.29,.13,.41),SLATE,K.METAL)
			m.beam(p+Vector3.UP*8.24,p+Vector3(.52,8.58,-.52),.32,.33,c,K.OXIDE)

static func mesh(slot:int) -> ArrayMesh:
	var m:=K.new()
	var kind:=slot/3
	var lod:=slot%3
	if kind>=21: preload("canal.gd").sky_court(m,kind,lod)
	elif kind>=17: preload("returns.gd").mesh(m,kind,lod)
	elif kind>=13: preload("canal.gd").mesh(m,kind,lod)
	elif kind>=9: Waterfront.mesh(m,kind-9,lod)
	elif kind in [2,3,6,7]: mill(m,kind,lod)
	else: winter(m,kind,lod)
	return m.bake()
