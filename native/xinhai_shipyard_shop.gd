extends "res://native/xinhai_shipyard_steel.gd"
## Metres, positive Z towards the centre aisle. All roof loads meet the
## existing column centres. Do not put colliders on any art node.
const TEAL := Color("307774")
const GREY := Color("aaa99c")
const LAMP := Color("ffd18b")
const GLINT := Color("95cede")
const TRACK := 15
const RAIL_HEAD := 16
const FLANGEWAY := 17

# Recessed tramway rail. A dark resilient insert separates the steel
# from the pour. Keep a continuous running surface in the distant LOD.
func _rail(at: Vector3, length_m: float):
	var run := Vector3.RIGHT*length_m*.5
	strip(at-run,at+run,.169,Vector3.UP,CHARCOAL,FLANGEWAY)
	# Return the exposed steel ends into the insert at the platform crossing.
	for side: float in [-1.,1.]:
		var toe := at+side*(run-Vector3.RIGHT*.006)
		var w := Vector3.BACK*.024*side
		face(toe-w,toe-w+Vector3.UP*.015,toe+w+Vector3.UP*.015,toe+w,STEEL,METAL)
	var lengths := 6 if length_m>30. else 5
	var pitch := length_m/lengths
	var crown := at+Vector3.UP*.015
	for j in lengths:
		var a := crown-run+Vector3.RIGHT*(j*pitch+.006)
		var b := a+Vector3.RIGHT*(pitch-.012)
		strip(a,b,.048,Vector3.UP,STEEL,RAIL_HEAD)
		fine_detail = true
		for side: float in [-1.,1.]:
			var inner := Vector3.BACK*.024*side
			var outer := Vector3.BACK*.038*side-Vector3.UP*.014
			var start := a if side>0 else b
			var end := b if side>0 else a
			face(start+inner,start+outer,end+outer,end+inner,STEEL,METAL)
			var joint := a+Vector3.BACK*.058*side-Vector3.UP*.011
			strip(joint,joint+Vector3.RIGHT*.275,.036,Vector3.UP,RED,OXIDE)
		fine_detail = false

func apron() -> ArrayMesh:
	lod_error = .078
	# Poured deck and flush tracks stop at the guide rail crossing.
	for s: float in [-1.,1.]:
		var d := -19.8 if s<0 else 26.
		var w := 34. if s<0 else 27.
		var a := Vector3(d,-.074,0)
		box(a,Vector3(w,.019,20.8),GREY,TRACK)
		for edge: float in [-1.,1.]:
			for off: float in [2.13,2.9]:
				var line := a+Vector3(0,.014,edge*off)
				_rail(line,w)
			for i in 11:
				box(a+Vector3((i-5)*w/11.,.017,3.78*edge),Vector3(w/11.-.33,.014,.107),SAFETY,PAINT)
	for side: float in [-1.,1.]:
		for j in 12:
			box(Vector3(-3+j*.54,-.078,side*5.),Vector3(.26,.015,2.36),WHITE,PAINT)
	return bake()

func _crate(at: Vector3, width: float, height: float, depth: float, paint: Color, uid: int):
	# Individually recessed twin doors, rolled ribs and external cams.
	var x := width*.5
	var y := height*.5
	var z := depth*.5
	box(at,Vector3(width-.098,height-.12,depth-.102),paint,OXIDE)
	for side: float in [-1.,1.]:
		var rim := at+Vector3(0,0,z*side)
		for edge: float in [-1.,1.]:
			box(rim+Vector3((x-.06)*edge,0,0),Vector3(.116,height,.115),paint,METAL)
			box(rim+Vector3(0,(y-.063)*edge,0),Vector3(width,.126,.107),paint,METAL)
		# Refrigerated reefers and braced hazardous-goods racks share the
		# dry containers' shipping envelope, shoes and original hit boxes.
		var refrigerated := uid%3==1 and side<0.
		var braced := uid%3==0 and side<0.
		var count := 0 if refrigerated or braced else int(width/.31)
		if refrigerated:
			box(rim,Vector3(width-.31,height-.33,.083),CHARCOAL,METAL)
			for edge: float in [-1.,1.]:
				box(rim+Vector3(edge*(x-.24),0,-.048),Vector3(.158,height-.31,.079),STEEL,OXIDE)
			fine_detail = true
			for k in 9:
				var blade := rim+Vector3(0,(k-4)*(height-.52)/9.,-.053)
				box(blade,Vector3(width-.64,.092,.066),STEEL,METAL,Basis(Vector3.RIGHT,.59))
		if braced:
			for hand: float in [-1.,1.]:
				var foot := rim+Vector3(hand*(x-.118),-y+.104,-.024)
				beam(foot,rim+Vector3(0,y-.11,-.024),.114,.096,paint,OXIDE)
			fine_detail = true
			for k in 5:
				var line := rim+Vector3(0,(k-2)*height*.15,-.017)
				box(line,Vector3(width-.29,.048,.049),paint.darkened(.21),OXIDE)
		fine_detail = true
		for j in count:
			var rib := rim+Vector3((j+.5-count*.5)*(width-.24)/count,0,-side*.042)
			var half_span := Vector3.UP*(y-.128)
			var crown := rib+Vector3.BACK*side*.047
			var ledge := Vector3.RIGHT*.056*side
			var back := Vector3.BACK*side*.061
			# Folded trapezoids meet the side sheet. End faces stay below the coping.
			var profile := [crown-ledge*1.9-back,crown-ledge,crown+ledge,crown+ledge*1.9-back]
			for k in 3:
				var a: Vector3 = profile[k]
				var b: Vector3 = profile[k+1]
				face(a-half_span,b-half_span,b+half_span,a+half_span,paint,OXIDE)
		for end: float in [-1.,1.]:
			for top: float in [-1.,1.]:
				var shoe := rim+Vector3((x-.094)*end,(y-.078)*top,.069*side)
				jamb(shoe,Vector3(.189,.147,.071),paint.darkened(.18),OXIDE)
				box(shoe+Vector3.BACK*.037*side,Vector3(.094,.056,.006),CHARCOAL,METAL)
		fine_detail = false
	# Most visible end faces the aisle. Recesses and rubber weather strips
	# stay in the second index buffer. Tiny hasps and labels fall away.
	var face_at := at+Vector3.BACK*(z+.015)
	box(face_at,Vector3(.047,height-.2,.07),CHARCOAL,METAL)
	for s: float in [-1.,1.]:
		var post := face_at+Vector3(s*x*.39,0,.034)
		taper(post-Vector3.UP*(y-.037),height-.074,.029,.029,STEEL,METAL,6)
		fine_detail = true
		for k: float in [-1.,1.]:
			box(post+Vector3(0,k*(y-.22),0),Vector3(.106,.071,.083),WHITE,METAL)
			box(face_at+Vector3(s*(x-.11),k*y*.57,.033),Vector3(.168,.074,.071),STEEL,OXIDE)
		box(post+Vector3(.114*s,-.235,.054),Vector3(.28,.057,.049),CHARCOAL,METAL)
		fine_detail = false
	var plaque := face_at+Vector3(x*.68,y*.44,.058)
	box(plaque,Vector3(.371,.219,.026),WHITE,PAINT)
	fine_detail = true
	box(plaque+Vector3.BACK*.015,Vector3(.145,.145,.012),SAFETY,PAINT,Basis(Vector3.BACK,PI*.25))
	fine_detail = false
	if width<2.:
		# Raised shipping codes are part of the close index buffer only.
		lettering("XH %02d" % (uid+21),face_at+Vector3(-.47,.415,.076),.54,.097,WHITE,PAINT)
		for sign_x: float in [-1.,1.]:
			var pivot := face_at+Vector3(sign_x*.37,-.235,.077)
			tube(pivot,pivot+Vector3.BACK*.059,.048,CHARCOAL,8)
			tube(pivot+Vector3.BACK*.062,pivot+Vector3(sign_x*.238,-.039,.062),.023,STEEL,6)
	if width>4.:
		lettering("HX   0%d" % uid,face_at+Vector3(-x*.68,.33,.055),1.14,.239,WHITE,PAINT)

func rack_shadow() -> ArrayMesh:
	# Solid cargo and the crane runway, without the latches and corrugations.
	box(Vector3(0,1.1,0),Vector3(12.,2.32,3.48),GREY)
	box(Vector3(0,5.67,0),Vector3(14.,.45,.52),RED)
	for side: float in [-1.,1.]:
		box(Vector3(side*6.65,2.76,0),Vector3(.35,5.4,.52),RED)
	return bake(true)

func freight() -> ArrayMesh:
	lod_error = .069
	var paints := [Color("304959"),Color("466761"),Color("824532"),GREY,TEAL,Color("734134")]
	box(Vector3(0,.36,0),Vector3(14.,.9,4.),GREY)
	for j in 6:
		_crate(Vector3(j*2.-5.,1.576,0),1.91,1.54,3.49,paints[j],j)
	for s: float in [-1.,1.]:
		var foot := Vector3(6.65*s,.81,0)
		box(foot+Vector3.UP*.09,Vector3(.66,.18,.64),STEEL,METAL)
		box(foot+Vector3.UP*2.4,Vector3(.116,4.8,.527),RED,OXIDE)
		for lip: float in [-1.,1.]:
			box(foot+Vector3(0,2.4,.264*lip),Vector3(.43,4.8,.073),RED,METAL)
		beam(foot+Vector3.UP*3.5,foot+Vector3(-1.31*s,4.68,0),.21,.23,SAFETY)
		# Hold-down plate, anchor nuts and a cable riser along the web.
		fine_detail = true
		for dx: float in [-.243,.243]:
			for dz: float in [-.237,.237]:
				taper(foot+Vector3(dx,.18,dz),.068,.051,.051,CHARCOAL,METAL,6)
		tube(foot+Vector3(.126,.18,.134),foot+Vector3(.126,4.61,.134),.033,CHARCOAL)
		fine_detail = false
		for i in 4:
			box(foot+Vector3(0,.31+i*.228,.31),Vector3(.44,.186,.032),CHARCOAL if i%2 else SAFETY,PAINT)
	for y: float in [5.48,5.87]:
		box(Vector3(0,y,0),Vector3(14.,.092,.52),RED,METAL)
	box(Vector3(0,5.67,0),Vector3(14.,.36,.145),RED,OXIDE)
	box(Vector3(0,5.938,0),Vector3(14.,.048,.119),STEEL,METAL)
	for j in 10:
		box(Vector3((j-4.5)*1.37,5.67,0),Vector3(.058,.38,.45),SAFETY,METAL)
	return bake()

func reserve() -> ArrayMesh:
	lod_error = .068
	_crate(Vector3(0,1.,0),4.78,2.16,2.97,RED,2)
	return bake()

func shade() -> ArrayMesh:
	box(Vector3(0,6.76,0),Vector3(26.,.31,5.96),BLUE)
	for i in 4:
		box(Vector3(i*6.-9.,1.,0),Vector3(4.8,2.18,3.),TEAL)
	return bake(true)

func shed() -> ArrayMesh:
	lod_error = .082
	# Open-sided fabrication gallery over the existing reels and cargo.
	for j: int in [0,3]:
		_crate(Vector3(j*6.-9.,1.,0),4.78,2.16,2.97,[TEAL,RED,BLUE,TEAL][j],j+1)
	for i in 3:
		var x := (i-1)*12.
		box(Vector3(x,.625,0),Vector3(1.46,1.43,1.45),GREY)
		for e: float in [-1.,1.]:
			box(Vector3(x+.52*e,6.,0),Vector3(.13,12.,1.18),RED,OXIDE)
			beam(Vector3(x,4.33,0),Vector3(x,6.49,e*2.79),.228,.205,TEAL)
			beam(Vector3(x,8.3,0),Vector3(x-e*2.71,10.87,0),.27,.32,RED)
		box(Vector3(x,6.,0),Vector3(1.,12.,.144),RED,OXIDE)
		box(Vector3(x,11.97,0),Vector3(1.26,.74,15.88),SAFETY,OXIDE)
		for y: float in [1.47,3.18,6.1,10.88,11.65]:
			box(Vector3(x,y,0),Vector3(1.21,.093,1.22),STEEL,METAL)
		for e: float in [-1.,1.]:
			tube(Vector3(x+e*.29,.4,.61),Vector3(x+e*.29,6.73,.61),.044,WHITE,8)
		fine_detail = true
		for j in 15:
			box(Vector3(x,.61+.38*j,.64),Vector3(.67,.039,.068),STEEL,METAL)
		fine_detail = false
	for s: float in [-1.,1.]:
		var pitch := Basis(Vector3.RIGHT,.235*s)
		box(Vector3(0,7.12,s*1.62),Vector3(27.12,.158,3.39),TEAL,OXIDE,pitch)
		box(Vector3(0,6.62,s*3.22),Vector3(27.21,.335,.177),WHITE,METAL)
		box(Vector3(0,6.17,s*2.94),Vector3(26.94,.16,.172),RED,METAL)
		for j in 18:
			var dy := .258 if j%2 else -.258
			beam(Vector3(-13.32+j*1.48,6.39+dy,s*2.94),Vector3(-11.84+j*1.48,6.39-dy,s*2.94),.079,.08,RED)
		for j in 13:
			box(Vector3((j-6)*2.15,7.213,s*1.62),Vector3(.074,.107,3.44),STEEL,METAL,pitch)
	# Frosted clerestory above open bays, steel mullions and service lights.
	for i in 4:
		var x := (i-1.5)*6.
		box(Vector3(x,5.18,-2.06),Vector3(5.91,1.66,.16),BLUE,GLASS)
		for j in 5:
			box(Vector3(x+(j-2)*1.2,5.19,-1.91),Vector3(.088,1.68,.144),STEEL,METAL)
		for y: float in [4.39,5.21,5.97]:
			box(Vector3(x,y,-1.93),Vector3(6.,.08,.144),STEEL,METAL)
		box(Vector3(x,6.,1.74),Vector3(2.32,.15,.29),CHARCOAL,METAL)
		box(Vector3(x,5.92,1.74),Vector3(2.13,.046,.217),LAMP,LIGHT)
	for j in 3:
		var y := 3.24+.33*j
		tube(Vector3(-12.93,y,-1.97),Vector3(12.93,y,-1.97),.112,SAFETY if j==2 else STEEL)
		for x: float in [-12.,-6.,0.,6.,12.]:
			tube(Vector3(x-.06,y,-1.97),Vector3(x+.06,y,-1.97),.168,CHARCOAL)
	box(Vector3(0,11.,0),Vector3(32.,.67,1.37),RED,OXIDE)
	for s: float in [-1.,1.]:
		box(Vector3(0,11.4,s*.61),Vector3(32.,.16,.36),SAFETY,METAL)
	box(Vector3(0,6.49,3.45),Vector3(5.62,1.03,.14),BLUE,METAL)
	_works_mark(Vector3(-2.47,6.86,3.544))
	lettering("XINHAI   07",Vector3(.92,6.51,3.54),3.27,.47,WHITE,LIGHT)
	return bake()

# Original workshop mark 船厂 ("shipyard"). Cut the strokes into the
# existing draw surface so lettering is independent of device font coverage.
func _works_mark(origin: Vector3):
	for path in [
		[3,0,2,2], [1,2,1,7,0,10], [1,2,4,2,4,10,3,10],
		[0,5,5,5], [2,3,3,4], [2,6,3,7],
		[7,1,6,4,5,5], [8,1,9,4,10,5], [6,6,6,10,10,10,10,6,6,6],
		[13,1,22,1], [14,1,14,7,12,10]
	]:
		for k in range(2,path.size(),2):
			var a := Vector3(path[k-2],-path[k-1],0)
			var b := Vector3(path[k],-path[k+1],0)
			strip(origin+a*.071,origin+b*.071,.073,Vector3.BACK,WHITE,LIGHT)
