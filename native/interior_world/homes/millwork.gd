extends "res://native/architecture_mesh.gd"
## Profiled furniture, turned ceramics and door panels batched with the building kit.
const DARK=Color("463731")
const GOLD=Color("bc9456")
const CREAM=Color("e6dac0")
const IRON=Color("39414a")
const JADE=Color("436765")
const RUSSET=Color("9b553d")

func threshold(at:Vector3,yaw:float,dye:Color):
	var old:=pose
	pose=old*Transform3D(Basis(Vector3.UP,yaw),at)
	box(Vector3(0,1.13,0),Vector3(.94,2.26,.048),dye,ASH)
	for side in [-1.,1.]:
		jamb(Vector3(side*.497,1.15,.029),Vector3(.082,2.30,.086),DARK,ASH)
		box(Vector3(side*.428,1.14,.037),Vector3(.028,2.22,.034),GOLD,METAL)
	for y in [.13,.89,1.88,2.17]:
		box(Vector3(0,y,.035),Vector3(.849,.063,.026),DARK,ASH)
	for x in [-.36,-.18,0.,.18,.36]:
		jamb(Vector3(x,1.382,.028),Vector3(.044,.92,.023),dye.lightened(.12),ASH)
	box(Vector3(0,2.296,.036),Vector3(1.12,.106,.11),DARK,ASH)
	box(Vector3(0,2.19,.056),Vector3(.78,.045,.016),CREAM,LIGHT)
	box(Vector3(0,1.61,.064),Vector3(.85,.24,.038),IRON,METAL)
	box(Vector3(.339,1.109,.074),Vector3(.075,.298,.059),GOLD,METAL)
	beam(Vector3(.339,1.18,.08),Vector3(.339,1.18,.17),.036,.036,GOLD)
	beam(Vector3(.339,1.18,.17),Vector3(.18,1.18,.17),.033,.04,GOLD)
	pose=old

static func sign_at(parent,at:Vector3,yaw:float,text:String,width:=.80):
	var label:=Label3D.new()
	label.name="EnamelAddress"
	label.font_size=36
	label.pixel_size=minf(.0023,width/(float(text.length())*22.))
	label.text=text
	label.modulate=CREAM
	label.outline_size=2
	label.position=at
	label.rotation.y=yaw
	label.double_sided=false
	label.visibility_range_end=10.
	parent.add_child(label)

# Closed annular profiles with rolled lips. All coordinates are in metres.
func turn(at:Vector3,rings:Array,dye:Color,kind:int,n:=20):
	for j in rings.size()-1:
		var a:Vector2=rings[j]
		var b:Vector2=rings[j+1]
		for i in n:
			var u:=Vector3(cos(TAU*i/n),0,sin(TAU*i/n))
			var v:=Vector3(cos(TAU*(i+1)/n),0,sin(TAU*(i+1)/n))
			face(at+u*a.x+Vector3.UP*a.y,at+u*b.x+Vector3.UP*b.y,at+v*b.x+Vector3.UP*b.y,at+v*a.x+Vector3.UP*a.y,dye,kind)

# Superelliptic upholstery. Avoid UV poles with tiny end rings.
func cushion(at:Vector3,size:Vector3,dye:Color,tilt:=0.):
	var old:=pose
	pose=pose*Transform3D(Basis(Vector3.RIGHT,tilt),at)
	for j in 8:
		for i in 20:
			face(_quilt(i,j,size),_quilt(i,j+1,size),_quilt(i+1,j+1,size),_quilt(i+1,j,size),dye,CLOTH)
	pose=old

static func _quilt(i:int,j:int,size:Vector3)->Vector3:
	var a:=PI*(float(j)/8.-.5)*.999999
	var t:=TAU*float(i%20)/20.
	var v:=Vector3(cos(t)*cos(a),sin(a),sin(t)*cos(a))
	return v.sign()*Vector3(pow(absf(v.x),.36),pow(absf(v.y),.36),pow(absf(v.z),.36))*size*.5

func linen(from:Vector3,width:float,section:Array,dye:Color):
	for i in 26:
		for j in section.size()-1:
			var p:PackedVector3Array=[]
			for v in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var t:float=v.x/26.
				var b:Vector2=section[v.y]
				var fold:float=sin(26.*t+.5*v.y)*.014+.01*sin(53.*t)
				p.append(from+Vector3(width*t,b.x+fold,b.y+fold))
			var hue:=CREAM if i in [1,3,22,24] else dye
			face(p[3],p[2],p[1],p[0],hue,CLOTH)
			face(p[0],p[1],p[2],p[3],hue,CLOTH)

func couch(at:Vector3,dye:Color):
	var old:=pose
	pose=pose.translated_local(at)
	box(Vector3(0,.205,0),Vector3(2.14,.196,.795),DARK,ASH)
	for x in [-1.,1.]:
		for z in [-.32,.32]: taper(Vector3(x*.91,0,z),.167,.034,.049,GOLD,METAL)
		cushion(Vector3(x*1.006,.437,0),Vector3(.198,.519,.86),dye)
		cushion(Vector3(x*.45,.393,-.074),Vector3(.926,.205,.698),dye.lightened(.065))
		cushion(Vector3(x*.46,.69,.31),Vector3(.944,.67,.24),dye,.123)
	linen(Vector3(-.81,0,0),.63,[Vector2(.69,.467),Vector2(1.034,.424),Vector2(1.049,.246),Vector2(.566,.137),Vector2(.509,-.018),Vector2(.503,-.454),Vector2(.174,-.488)],RUSSET)
	pose=old

func bed(at:Vector3,dye:Color):
	box(at+Vector3(0,.236,0),Vector3(1.71,.34,2.10),DARK,ASH)
	jamb(at+Vector3(0,.62,1.012),Vector3(1.82,1.18,.087),dye,ASH)
	cushion(at+Vector3(0,.465,0),Vector3(1.735,.26,2.02),CREAM)
	for x in [-.408,.408]: cushion(at+Vector3(x,.683,.645),Vector3(.73,.213,.471),CREAM,.08)
	cushion(at+Vector3(0,.597,-.30),Vector3(1.781,.153,1.47),dye)
	linen(at+Vector3(-.87,0,0),1.74,[Vector2(.7,-.36),Vector2(.72,-.47),Vector2(.684,-1.),Vector2(.6,-1.09),Vector2(.22,-1.11)],GOLD)
