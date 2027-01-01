extends RefCounted
## Same seat controller as the window chair. A single solid is offset
## from the right hand cushion. Only this seat is ignored while settling.
const M=preload("millwork.gd")
const Seat=preload("../seat.gd")
const CENTER=Vector3(1.474,0,3.72)
# Both canal homes share a clear axis between stair and blind. Bind the
# visible rail, support hull, sitting position and carpet to the same datum.
const SETTLE=Vector3(.94,0,3.72)
const TEA=Vector3(.704,0,2.063)

static func furnish(r,m:M,dye:Color):
	var wide:bool=r.id=="panel"
	var city:bool=r.area==1
	var canal:bool=r.area==2
	var gothic:bool=r.area==3
	var old:=m.pose
	var center:=SETTLE if canal else CENTER
	m.pose=old.translated_local(center)
	r.finish.set_shader_parameter("settle",Vector2(center.x,center.z))
	if canal: r.finish.set_shader_parameter("tea",Vector2(TEA.x,TEA.z))
	var size:=Vector3(2.16,.875,.817)
	var cushion:=.48
	if city or wide:
		# The scanned couches are installed by Stockroom with the real
		# bearing height. Match their oriented bounds, not the old plinth.
		size=Vector3(1.92,.75,.87) if city else Vector3(2.1,1.10,.682)
		cushion=.437 if city else .421
	elif r.id=="depot":
		# Short worker's daybed on a tubular, wipe-clean frame.
		for x in [-.83,.83]:
			for z in [-.309,.309]:
				m.taper(Vector3(x,0,z),.342,.021,.025,M.IRON,M.METAL)
			m.beam(Vector3(x,.232,-.352),Vector3(x,.232,.352),.048,.047,M.IRON)
		m.box(Vector3(0,.277,0),Vector3(1.87,.12,.74),M.DARK,M.ASH)
		m.cushion(Vector3(0,.412,0),Vector3(1.925,.166,.74),dye)
		m.cushion(Vector3(-.715,.59,.078),Vector3(.322,.245,.568),M.RUSSET,.06)
		size=Vector3(1.91,.58,.724)
	else:
		# Open lattice canal settle and high carved choir bench.
		var high:=1.318 if gothic else .948
		var wood:=M.DARK if gothic else Color("95543a")
		for x in [-.977,.977]:
			for z in [-.31,.31]:
				m.turn(Vector3(x,0,z),[Vector2(.049,0),Vector2(.054,.07),Vector2(.035,.09),Vector2(.043,.328),Vector2(.055,.36)],wood,M.ASH,10)
			m.jamb(Vector3(x,high*.5,.343),Vector3(.076,high,.084),wood,M.ASH)
			m.box(Vector3(x,.677,-.001),Vector3(.112,.074,.747),wood,M.ASH)
			m.taper(Vector3(x,.298,-.31),.38,.041,.032,wood,M.ASH,12)
		m.box(Vector3(0,.316,0),Vector3(2.06,.117,.744),wood,M.ASH)
		m.box(Vector3(0,high-.054,.34),Vector3(2.05,.087,.091),wood,M.ASH)
		for j in 11:
			var x:float=(j-5)*.17
			var crest:=Vector3(x,high-.096,.342)
			if canal:
				m.beam(Vector3(x,.348,.343),crest,.031,.031,wood,M.ASH)
				m.box(crest-Vector3.UP*.148,Vector3(.105,.105,.043),M.GOLD,M.METAL,Basis(Vector3.BACK,.785))
			else:
				m.beam(Vector3(x,.34,.343),crest-Vector3.UP*.168,.048,.038,wood,M.ASH)
				for side in [-1.,1.]:
					m.beam(crest,crest+Vector3(.085*side,-.169,0),.029,.04,wood,M.ASH)
		m.cushion(Vector3(0,.424,-.04),Vector3(1.863,.13,.651),dye)
		m.cushion(Vector3(-.455,.645,.143),Vector3(.642,.462,.203),M.RUSSET if gothic else M.JADE,.19)
		size=Vector3(2.028,high,.751)
	m.pose=old
	r.sofa=Seat.new()
	r.add_child(r.sofa)
	r.sofa.install(r.area,0)
	r.sofa.name="RestingSeat"
	r.sofa.position=center+Vector3(.65 if canal else .474,0,-.099)
	r.sofa.drop=.825-cushion
	r.sofa.clearance=.808
	var body:=r.sofa.get_child(1) as CollisionShape3D
	var box:=BoxShape3D.new()
	box.size=size-Vector3(.016,.003,.018)
	body.shape=box
	body.position=center-r.sofa.position+Vector3.UP*size.y*.5
	rug(m,r.id,r.area,dye)

static func rug(m:M,id:String,area:int,dye:Color):
	var tone:=dye.darkened(.22) if area!=0 else Color("853f32")
	var center:=Vector3(1.391,.004,2.715)
	var half:=Vector3(1.41,0,1.19)
	if area==2: center.x=SETTLE.x-.083
	if id in ["bay","cell"]: half.x=1.218
	m.box(center,Vector3(half.x*2.,.007,half.z*2.),tone,M.CLOTH)
	for side in [-1.,1.]:
		for i in 2:
			var edge:=half-Vector3.ONE*(.077+.055*i)
			var color:=M.CREAM if i==0 else M.GOLD
			m.box(center+Vector3(edge.x*side,.005,0),Vector3(.019,.002,edge.z*2.),color,M.CLOTH)
			m.box(center+Vector3(0,.005,edge.z*side),Vector3(edge.x*2.,.002,.019),color,M.CLOTH)
		if area==1: continue
		for j in 11:
			var pos:=center+Vector3(.168*(j-5),.006,side*.951)
			m.box(pos,Vector3(.079,.002,.079),M.GOLD,M.CLOTH,Basis(Vector3.UP,.785))
			m.box(pos+Vector3.UP*.002,Vector3(.045,.002,.045),tone,M.CLOTH,Basis(Vector3.UP,.785))
		for j in 31:
			var x:=(-.5+j/30.)*1.96
			m.beam(center+Vector3(x,.001,side*1.177),center+Vector3(x+.015*sin(j),0,side*1.24),.012,.005,M.CREAM,M.CLOTH)
