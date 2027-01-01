extends RefCounted
## End elevations are perpendicular to the existing street orders. Everything
## starts above a clear ground storey. Do not add a false door on a return.
const P=preload("res://native/horizon/parcel.gd")
const K=preload("res://native/architecture_mesh.gd")
const LEAD=Color("38454b")
const PANE=Color("557282")
const CHALK=Color("c3bfae")
const RUST=Color("895744")
const FIR=Color("4b706d")
const SNOW=Color("c9d6dc")

static func fit(r:P.Lot,order:Array)->Array:
	var cell:=Vector2i(r.id.x,r.id.y)
	if r.entrance or cell==P.CENTERS[r.district] or (r.district==0 and cell.x==0 and cell.y in [0,1]): return []
	var industry:=r.district in [2,3,6,7]
	var serial:=posmod(cell.x*3+cell.y*7+5*r.id.z+r.district,11)
	if serial==10 or (industry and serial>6): return []
	var cross_street:=r.id.z%2==1
	if order: cross_street=absf(order[1].basis.z.x)>.5
	var normal:=Vector3(0,0,-signf(r.base.z)) if cross_street else Vector3(-signf(r.base.x),0,0)
	var basis:=Basis(Vector3.UP,atan2(normal.x,normal.z))
	var span:=absf(basis.x.dot(r.extent))
	var edge:=absf(normal.dot(r.extent))*.5
	var type:=20 if industry else (17 if r.district==1 else (17+(serial+r.district)%3))
	var tall:=type==19
	var rows:=6 if tall else 4
	if not industry and r.floors<=rows: type=17 if r.district==1 else 18
	rows=6 if type==19 else 4
	var h:=minf(rows*P.PITCH,r.extent.y-P.PITCH)
	var side:=1. if serial%2==0 else -1.
	var origin:=r.position()+normal*(edge-.035)+basis.x*(span*.18*side)+Vector3.UP*(r.extent.y-h-.09)
	return [type,Transform3D(basis.scaled_local(Vector3(span/20.,h/(rows*P.PITCH),1.)),origin)]

static func mesh(m:K,style:int,lod:int):
	var mill:=style==20
	var rows:=6 if style==19 else 4
	var height:=P.PITCH*rows
	var width:=8.9 if mill else (4.1 if style==17 else 6.36)
	var depth:=1.25 if mill else (1.12 if style==17 else 1.64)
	var facing:Color=[RUST,CHALK,FIR,LEAD][style-17]
	var h:=height*.5
	var w:=width*.5
	# A projecting stair lantern, an open gallery, a two-storey screen or
	# a raised sawtooth clerestory. Caps stay above the actual wall top.
	var rise:=1.8 if style==17 else (1.21 if mill else .16)
	var crown:=Vector3(0,height+rise*.5,depth-.96)
	m.box(crown,Vector3(width+.32,rise,2.07),facing,K.OXIDE if mill else K.PAINT)
	m.box(crown+Vector3.UP*(rise*.5+.088),Vector3(width+.56,.176,2.26),SNOW,K.SNOW)
	if lod==2:
		m.jamb(Vector3(0,h,.46*depth),Vector3(width,height,.99*depth),facing)
		m.jamb(Vector3(-.12*w,h,.97*depth),Vector3(width*.53,height-.48,.11),PANE,K.GLASS)
		return
	m.box(Vector3(0,.054,depth*.5),Vector3(width+.2,.19,depth+.12),LEAD)
	for hand:float in [-1.,1.]:
		m.jamb(Vector3((w-.1)*hand,h,depth*.5),Vector3(.21,height,depth),facing,12 if style==17 else K.STONE)
	if mill:
		for bay in 3:
			var p:=Vector3(-w+width*bay/3.,height+rise+.18,depth)
			var tip:=p+Vector3(width*.24,1.52,0)
			var end:=tip+Vector3(width*.09333,-1.52,0)
			var back:=Vector3.FORWARD*1.87
			m.face(p,tip,tip+back,p+back,SNOW,K.SNOW)
			m.face(tip,end,end+back,tip+back,PANE,K.GLASS)
			m.jamb(p+Vector3(width/6.,.21,-.03),Vector3(width/3.,.48,.08),LEAD,K.OXIDE)
	for j in rows:
		var p:=Vector3.UP*(j*P.PITCH)
		var balcony:=style==18 or (style==19 and j%2==1)
		var glass:=.29 if balcony else depth-.23
		m.jamb(p+Vector3(0,1.62,glass),Vector3(width-.33,2.98,.12),PANE,K.GLASS)
		m.jamb(p+Vector3(0,.53,depth-.078),Vector3(width,.92,.17),facing,K.OXIDE if mill else K.PAINT)
		m.box(p+Vector3(0,1.018,depth-.025),Vector3(width+.14,.075,.26),CHALK if mill else SNOW,K.SNOW)
		if lod==0:
			var lights:=5 if mill else (2 if style==17 else 3)
			for i in lights-1:
				var x:=width*((i+1.)/lights-.5)
				m.jamb(p+Vector3(x,2.043,glass+.109),Vector3(.084,2.13,.14),LEAD,K.METAL)
			m.jamb(p+Vector3(0,2.66,glass+.117),Vector3(width-.39,.095,.123),CHALK,K.PAINT)
			if balcony:
				m.box(p+Vector3(0,1.24,depth),Vector3(width,.053,.091),LEAD,K.METAL)
				m.box(p+Vector3(0,3.065,depth*.5),Vector3(width+.12,.17,depth+.16),CHALK)
				var hand:float=-1. if j%2==0 else 1.
				m.box(p+Vector3(hand*(w-.52),1.85,depth-.066),Vector3(.83,1.77,.125),RUST if style==18 else FIR,K.PAINT)
			else:
				m.jamb(p+Vector3(0,3.02,depth-.061),Vector3(width-.39,.26,.134),LEAD,K.METAL)
	if style==17 or mill:
		var pipe:=Vector3(w+.31,0,.29)
		m.taper(pipe,height+2.49,.162,.162,LEAD,K.OXIDE,6)
		m.taper(pipe+Vector3.UP*(height+2.5),.175,.24,.26,CHALK,K.METAL,6)
		for i in rows: m.box(pipe+Vector3(-.17,i*3.15+.38,0),Vector3(.43,.12,.22),RUST,K.METAL)
