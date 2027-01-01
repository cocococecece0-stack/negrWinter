extends RefCounted
## The three settlements along the north escarpment. Both sides of the
## chart handoff call the same builder in court space (metres).
const M=preload("res://native/noctis_masonry.gd")
const QUARRY=Color("46484f")
const PATINA=Color("75948c")
const SOOT=Color("252537")
# x, z, half width, half depth, eaves, rise, window bays.
# Leave a saddle on the west, a high choir behind the belfry and a
# split ridge on the east. East hall of II clears the archive at -57.5.
const HOUSES=[
	[[-28,-68,11,8,22,10,3],[2,-72,14,8,13,7,4],[26,-69,10,7,18,9,3]],
	[[-24,-68,13,8,16,8,4],[4,-78,11,11,32,13,3],[28,-72,10,8,21,8,3]],
	[[-27,-71,12,9,29,10,3],[0,-67,9,9,12,6,2],[25,-63,13,8,24,9,4]]]
# x, z, spring line, radius, rise to cap.
const KEEPS=[
	[[-33,-61,32,5,11],[11,-65,18,4,6],[34,-72,27,6,8]],
	[[-15,-62,25,5,8],[0,-68,42,6,14],[23,-65,28,4,10]],
	[[-33,-65,38,6,16],[-7,-73,20,4,7],[32,-57,34,6,11]]]

static func course(m:M,p:Vector3,x:float,z:float,h:float,batter:float,tint:Color):
	# The gable front is flat between clipped corners. Deep, battered
	# footings disappear into the actual bed even across the side cuts.
	var corners:=[Vector3(x-1.5,0,z),Vector3(-x+1.5,0,z),Vector3(-x,0,z-1.5),
		Vector3(-x,0,-z+1.5),Vector3(-x+1.5,0,-z),Vector3(x-1.5,0,-z),
		Vector3(x,0,-z+1.5),Vector3(x,0,z-1.5)]
	for j in 8:
		var a:Vector3=corners[(j+1)%8]
		var b:Vector3=corners[j]
		m.face(p+a+a.sign()*batter,p+b+b.sign()*batter,
			p+b+Vector3.UP*h,p+a+Vector3.UP*h,tint,M.STONE)

static func house(m:M,site:Array,ward:int):
	var p:=Vector3(site[0],0,site[1])
	var w:float=site[2]
	var d:float=site[3]
	var y:float=site[4]
	var h:float=site[5]
	course(m,p-Vector3.UP*57.,w,d,60.,2.7,QUARRY)
	course(m,p+Vector3.UP*3.,w,d,y-3.,0.,M.SLATE if ward==2 else M.ASHLAR)
	var e:=p+Vector3.UP*y
	course(m,e,w+.62,d+.62,.94,-.62,M.ASHLAR)
	e+=Vector3.UP*.91
	# Clipped hip with a long ridge. The crease follows the wall,
	# including on the back face seen on the return flight.
	var ridge:=Vector3.RIGHT*(w-d*.54)
	var top:=e+Vector3.UP*h
	for side:float in [-1.,1.]:
		var high:=top+ridge*side
		var r:=Vector3(0,0,.16*side)
		var a:=e+Vector3(w+.65,0,d+.65)*side
		var b:=e+Vector3(-w-.65,0,d+.65)*side
		m.face(b,a,high+r,top-ridge*side+r,M.BASALT,M.ROOF)
		m.face(a,e+Vector3(w+.65,0,-d-.65)*side,high-r,high+r,M.SLATE,M.ROOF)
	m.beam(top-ridge,top+ridge,.51,.53,M.BRONZE)
	var bays:int=site[6]
	var pitch:=(w-1.68)*2./bays
	for i in bays:
		var foot:=p+Vector3((i+.5-bays*.5)*pitch,y-8.1,d+.035)
		var a:=Vector3.RIGHT*pitch*.235
		var b:=Vector3.UP*4.85
		# A deep lancet with a return on each jamb, a sloping head
		# and offset weathering. Never place a glowing plane in the gap.
		var tip:=foot+Vector3.UP*6.48
		var tint:=Color("91583b") if (i+ward+bays)%3==0 else Color("41505c")
		m.face(foot-a,foot+a,foot+a+b,foot-a+b,tint,M.GLASS)
		m.face(foot-a+b,foot+a+b,tip+a*.035,tip-a*.035,tint,M.GLASS)
		for side:float in [-1.,1.]:
			var s:=foot+side*a
			var reveal:=Vector3.BACK*.29
			if side<0: m.face(s,s+b,s+b+reveal,s+reveal,SOOT,M.STONE)
			else: m.face(s+b,s,s+reveal,s+b+reveal,SOOT,M.STONE)
			m.strip(s+b+reveal,tip+reveal,.39,Vector3.BACK,M.ASHLAR,M.STONE)
		m.strip(foot+Vector3.BACK*.19,tip+Vector3.BACK*.19,.22,Vector3.BACK,M.IRON)
		if i>0:
			var post:=foot-Vector3.RIGHT*pitch*.5
			var base:=Vector3(post.x,-8.,post.z+1.1)
			m.jamb((base+post+Vector3.UP*6.8)*.5,Vector3(.97,y+6.7,1.49),QUARRY)

static func keep(m:M,site:Array,ward:int):
	var p:=Vector3(site[0],site[2],site[1])
	var r:float=site[3]
	var h:float=site[4]
	var sides:=8 if r>=5.8 else 6
	var foot:=Vector3(p.x,-57.,p.z)
	m.taper(foot,p.y+48.,r*1.42,r,QUARRY,M.STONE,sides)
	m.taper(p-Vector3.UP*9.,8.,r,r,M.SLATE,M.STONE,sides)
	m.taper(p-Vector3.UP,1.,r,r*1.19,M.ASHLAR,M.STONE,sides)
	m.taper(p,h*.36,r*1.19,r*.69,M.SLATE,M.ROOF,sides)
	m.taper(p+Vector3.UP*h*.36,h*.23,r*.69,r*.67,PATINA,M.METAL,sides)
	m.taper(p+Vector3.UP*h*.59,h*.41,r*.67,.05,M.BASALT,M.ROOF,sides)
	for k in sides:
		var axis:=Vector3(cos(k*TAU/sides),0,sin(k*TAU/sides))
		var a:=p+axis*(r*cos(PI/sides)+.04)-Vector3.UP*7.9
		m.strip(a,a+Vector3.UP*5.,1.24,axis,Color("4c4549") if k%3 else Color("a56842"),M.GLASS)
