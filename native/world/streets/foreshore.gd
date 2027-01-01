extends RefCounted
## Survey-fitted working edge outside the existing west quay. All distances
## relative to WestLanding. The gap at local z=0 is reserved for the pier.
const G=preload("res://native/country/geo.gd")
const K=preload("res://native/architecture_mesh.gd")
const BRASS=Color("a98658")
const IRON=Color("344449")
const CEDAR=Color("936646")
const STONE=Color("aa9e87")
const SLIPS=[278.,317.,360.,390.]

static func bed(pier:Vector3,x:float,z:float)->float:
	return G.floor_at(G.xz(pier+G.SHIFT[1])+Vector2(x,z))-pier.y-G.SHIFT[1].y

static func cleat(m:K,at:Vector3):
	m.box(at+Vector3.UP*.04,Vector3(.44,.08,.31),IRON,K.METAL)
	for side:float in [-1.,1.]:
		var shoe:=at+Vector3(side*.117,.08,0.)
		m.taper(shoe,.205,.061,.052,BRASS,K.METAL,7)
		m.beam(shoe+Vector3.UP*.19,shoe+Vector3(side*.22,.25,0),.081,.083,IRON)
	m.box(at+Vector3.UP*.263,Vector3(.31,.073,.105),IRON,K.METAL)

static func ladder(m:K,at:Vector3,side:float):
	for x:float in [-.27,.27]:
		var p:=at+Vector3(x,.24,.31*side)
		m.taper(p-Vector3.UP*1.93,1.93,.032,.032,BRASS,K.METAL,7)
		for i in 5:
			var a:=PI*i/5.
			var b:=a+PI/5.
			var q:=p-Vector3.BACK*.16*side
			m.beam(q+Vector3(0,.16*sin(a),side*.16*cos(a)),q+Vector3(0,.16*sin(b),side*.16*cos(b)),.061,.06,BRASS)
		m.taper(p-Vector3(0,.32,.32*side),.32,.032,.032,BRASS,K.METAL,7)
	for i in 6:
		var p:=at+Vector3(0,.06-i*.303,.31*side)
		m.box(p,Vector3(.541,.05,.118),IRON,K.METAL)

const STRAND=11
const RIPRAP=12

# Each cell uses the exact b-c diagonal of Geo.floor_at. The first course is
# set 7 mm above grade so it passes under the landing, never above the deck.
static func grade(pier:Vector3,x:float,z:float)->Vector3:
	var lift:=lerpf(.007,.027,smoothstep(0.,6.,-x))
	return Vector3(x,bed(pier,x,z)+lift,z)

static func boulder(m:K,at:Vector3,r:float,seed:int):
	# Broken, tilted beds of granite with a bevel between two uneven rings.
	var foot:=PackedVector3Array()
	var bevel:=PackedVector3Array()
	var top:=PackedVector3Array()
	var hue:=Color("645d52").lerp(Color("909898"),float(seed%19)/19.)
	var rise:=.16+.129*r+.037*(seed%5)
	var centre:=at+Vector3(.068,rise,-.059)
	for j in 8:
		var a:=j*TAU/8.+seed*.29
		var ray:=Vector3(sin(a)*.79,0.,cos(a))*r*(.92+.12*sin(seed+3.7*j))
		foot.append(at+ray-Vector3.UP*.172)
		bevel.append(centre+ray*.86-Vector3.UP*(.111+ray.x*.041))
		top.append(centre+ray*.67-Vector3.UP*ray.x*.073)
	for j in 8:
		var k:=(j+1)%8
		m.face(foot[j],foot[k],bevel[k],bevel[j],hue.darkened(.13),RIPRAP)
		m.face(bevel[j],bevel[k],top[k],top[j],hue,RIPRAP)
	for j in [1,3,5]:
		m.face(top[0],top[j],top[j+1],top[j+2],hue,RIPRAP)

static func beach(m:K,pier:Vector3):
	for row in range(245,410,5):
		var z:=float(row)-pier.z
		for col in 5:
			var x:=-5.*col
			m.face(grade(pier,x-5.,z+5.),grade(pier,x,z+5.),
				grade(pier,x,z),grade(pier,x-5.,z),STONE,STRAND)
	# Short re-entrant breakwaters with minor stones at the foot. The
	# carriageways, all slipways, landing and bollard approaches stay clear.
	for i in 69:
		var z:=249.+2.28*i-pier.z
		if absf(z)<4.2 or absf(wrapf(z+pier.z,-50.,50.))<8.8: continue
		var reserve:=false
		for slip:float in SLIPS:
			if absf(slip-pier.z-z)<4.13: reserve=true
		if reserve: continue
		# The city end is dressed stone. Short tongues of broad, splintered
		# armour interrupt the slope, with tide-worn gravel between them.
		var pocket:=.5+.5*sin(z*.16+.72*cos(z*.29))
		if pocket>.29:
			for j in 4:
				var inner:=-6.41-2.05*j+sin(z*.41+j)*.56
				var across:=z+.49*sin(float(i)+j*1.28)
				var root:=bed(pier,inner,across)-.232+.16*pocket
				boulder(m,Vector3(inner,root,across),.48+.94*pocket+.119*j,i*9+j)
				if j%2==1:
					var chip:=Vector3(inner+.78,root+.025,across-.675)
					boulder(m,chip,.624,i*14+j)
		var key:=posmod(73*i,31)
		var x:=-17.12-1.67*sin(z*.194)-key*.077
		boulder(m,Vector3(x,bed(pier,x,z),z),1.19+.012*key,key)
		for j in (1+key%3):
			var off:=x+1.48+.69*j
			var dz:=z+.72*cos(j*2.3+i)
			boulder(m,Vector3(off,bed(pier,off,dz),dz),.49+.14*((j+i)%4),i+3*j)

static func terrace(m:K,owner:StaticBody3D,pier:Vector3,z:float,i:int):
	# Continuous survey-fitted stone slips. Vertical risers can arrest the
	# player on the return. Each slab and its collision share the same frame.
	var freeboard:=G.SEA-G.SHIFT[1].y-pier.y+.19
	var width:=3.28 if i%2 else 4.22
	for j in 10:
		var x:=-j*2.1
		var y:=maxf(freeboard,bed(pier,x,z)+.058)
		var next:=maxf(freeboard,bed(pier,x-2.1,z)+.058)
		var frame:=Basis(Vector3.BACK,atan2(y-next,2.1))
		var thickness:=maxf(.27,next-bed(pier,x-2.1,z)+.115)
		var p:=Vector3(x-1.05,(y+next)*.5,z)-frame.y*(thickness*.5)
		var extent:=Vector3(Vector2(2.1,y-next).length(),thickness,width)
		m.box(p,extent,STONE if j%2 else Color("899090"),K.TILE,frame)
		var shape:=BoxShape3D.new()
		shape.size=extent
		var handle:=owner.create_shape_owner(owner)
		owner.shape_owner_set_transform(handle,Transform3D(frame,p))
		owner.shape_owner_add_shape(handle,shape)
		m.box(p+frame*Vector3(-.973,thickness*.5+.002,0),Vector3(.11,.008,width-.025),BRASS,K.METAL,frame)
	# Two work floats, avoiding the four berths on z=266/296/341/377.
	if i==1 or i==2:
		var h:=maxf(freeboard,bed(pier,-21.,z)+.058)
		var center:=Vector3(-24.18,h-.124,z)
		var extent:=Vector3(6.36,.248,width)
		m.box(center,extent,CEDAR,K.PARQUET)
		var shape:=BoxShape3D.new()
		shape.size=extent
		var handle:=owner.create_shape_owner(owner)
		owner.shape_owner_set_transform(handle,Transform3D(Basis.IDENTITY,center))
		owner.shape_owner_add_shape(handle,shape)
		for side:float in [-1.,1.]:
			for dx:float in [-21.57,-26.87]:
				var at:=Vector3(dx,h,z+side*(width*.5+.069))
				var root:=bed(pier,at.x,at.z)-.23
				m.taper(Vector3(dx,root,at.z),h+.443-root,.155,.132,CEDAR,K.PARQUET,9)
				m.taper(at+Vector3.UP*.38,.084,.143,.139,IRON,K.METAL,9)
				m.box(at+Vector3.UP*.47,Vector3(.205,.033,.207),IRON,K.METAL)
			cleat(m,Vector3(-24.35,h,z+side*(width*.5-.178)))
		m.fine_detail=true
		for j in range(1,23):
			m.box(Vector3(-21.-j*.276,h+.003,z),Vector3(.012,.011,width),IRON,K.METAL)
		m.fine_detail=false

static func install(pier:StaticBody3D,m:K):
	# Keep all four original pier shapes. New tread owners are disjoint.
	var approaches:=StaticBody3D.new()
	approaches.name="SurveyTreads"
	pier.add_child(approaches)
	beach(m,pier.position)
	for i in SLIPS.size():
		terrace(m,approaches,pier.position,SLIPS[i]-pier.position.z,i)
	for side:float in [-1.,1.]:
		for x in [-23.2,-31.7,-39.3]:
			cleat(m,Vector3(x,0,1.32*side))
		m.fine_detail=true
		ladder(m,Vector3(-28.4 if side<0. else -37.16,0,1.61*side),side)
		m.fine_detail=false
