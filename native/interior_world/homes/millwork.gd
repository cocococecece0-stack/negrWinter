extends "res://native/architecture_mesh.gd"
## Profiled furniture, turned ceramics and door panels batched with the building kit.
const DARK=Color("463731")
const GOLD=Color("bc9456")
const CREAM=Color("e6dac0")
const IRON=Color("39414a")
const JADE=Color("436765")
const RUSSET=Color("9b553d")
const WELT_ORDER=[0,1,21,20]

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
# Reuse one unit rim per resolution. The closing spoke is bit-identical
# to the first. Round pottery keeps a sharp lip and smooth radial sides.
static var rims:={}
func turn(at:Vector3,rings:Array,dye:Color,kind:int,n:=20):
	if not rims.has(n):
		var circle:=PackedVector3Array()
		for i in n:circle.append(Vector3(cos(TAU*i/n),0,sin(TAU*i/n)))
		circle.append(circle[0])
		rims[n]=circle
	var spokes:PackedVector3Array=rims[n]
	var ceramic:=kind==13 or kind==PAINT
	for j in rings.size()-1:
		var a:Vector2=rings[j]
		var b:Vector2=rings[j+1]
		var slope:=(b-a).normalized()
		var rounded:=ceramic and absf(slope.y)>.14 and n>=12
		var y0:=at+Vector3.UP*a.y
		var y1:=at+Vector3.UP*b.y
		for i in n:
			var u:=spokes[i]
			var v:=spokes[i+1]
			face(y0+u*a.x,y1+u*b.x,y1+v*b.x,y0+v*a.x,dye,kind)
			if rounded:
				var left:=pose.basis*(u*slope.y-Vector3.UP*slope.x)
				var right:=pose.basis*(v*slope.y-Vector3.UP*slope.x)
				normals[-4]=left
				normals[-3]=left
				normals[-2]=right
				normals[-1]=right

# Superelliptic upholstery. Avoid UV poles with tiny end rings.
func cushion(at:Vector3,size:Vector3,dye:Color,tilt:=0.):
	var old:=pose
	pose=pose*Transform3D(Basis(Vector3.RIGHT,tilt),at)
	for j in 8:
		for i in 20:
			var start:=vertices.size()
			face(_quilt(i,j,size),_quilt(i,j+1,size),_quilt(i+1,j+1,size),_quilt(i+1,j,size),dye,CLOTH)
			# Gradient of the same superellipsoid. Keep positional seams closed
			# and the soft silhouette independent of the flat joinery normals.
			for k in range(start,start+4):
				var n:Vector3=(pose.affine_inverse()*vertices[k])*2./size
				var power:=Vector3(pow(absf(n.x),4.55556),pow(absf(n.y),4.55556),pow(absf(n.z),4.55556))
				normals[k]=pose.basis*(n.sign()*power/size).normalized()
	pose=old

static func _quilt(i:int,j:int,size:Vector3)->Vector3:
	var a:=PI*(float(j)/8.-.5)*.999999
	var t:=TAU*float(i%20)/20.
	var v:=Vector3(cos(t)*cos(a),sin(a),sin(t)*cos(a))
	return v.sign()*Vector3(pow(absf(v.x),.36),pow(absf(v.y),.36),pow(absf(v.z),.36))*size*.5

func linen(from:Vector3,width:float,section:Array,dye:Color,back_from:=0):
	for i in 26:
		for j in section.size()-1:
			var p:PackedVector3Array=[]
			for v in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var t:float=v.x/26.
				var b:Vector2=section[v.y]
				var fold:float=sin(26.*t+.5*v.y)*.014+.01*sin(53.*t)
				p.append(from+Vector3(width*t,b.x+fold,b.y+fold))
			var hue:=CREAM if i in [1,3,22,24] else dye
			# Only the free hem needs a reverse face on a backed throw.
			if j>=back_from: face(p[3],p[2],p[1],p[0],hue,CLOTH)
			face(p[0],p[1],p[2],p[3],hue,CLOTH)

# The headboard faces the feet (-Z). Pillows have a compressed centre and a
# double-welt edge. The quilt drops over each side separately from the throw.
func bed(at:Vector3,dye:Color,area:int):
	var old:=pose
	pose=pose.translated_local(at)
	for x in [-.717,.717]:
		for z in [-.898,.898]: taper(Vector3(x,0,z),.223,.04,.047,DARK,ASH)
	box(Vector3(0,.259,0),Vector3(1.71,.187,2.10),DARK,ASH)
	box(Vector3(0,.64,1.035),Vector3(1.82,1.15,.078),dye.darkened(.21),ASH)
	if area==1:
		for j in 6: cushion(Vector3((j-2.5)*.294,.854,.979),Vector3(.29,.741,.118),dye)
	else:
		# Front and sides of the battens. Run the ends into the two rails.
		pose=pose.rotated_local(Vector3.UP,PI)
		for j in 12: jamb(Vector3((j-5.5)*.139,.883,-.985),Vector3(.123,.63,.032),dye,ASH)
		pose=old.translated_local(at)
		box(Vector3(0,1.23,1.032),Vector3(1.855,.067,.145),DARK,ASH)
	cushion(Vector3(0,.454,0),Vector3(1.735,.268,2.02),CREAM)
	for side in [-1.,1.]:
		var basis:=pose
		pose=pose*Transform3D(Basis(Vector3.UP,.063*side),Vector3(.409*side,.676,.653+.041*side))
		cushion(Vector3.ZERO,Vector3(.736,.221,.496),CREAM,-.14)
		# A continuous welt, without 11 pairs of internal end caps.
		beam(Vector3(-.33,.032,-.242),Vector3(.33,.032,-.242),.006,.007,dye,CLOTH)
		pose=basis
	var rows:=PackedVector3Array()
	for i in 35:
		for j in 20:
			var u:float=(i-17)/17.
			var v:float=j/19.
			var drop:=smoothstep(.89,1.,absf(u))
			var roll:=.052*exp(-pow((v-.931)*24.,2.))
			var seam:=.021*pow(absf(cos(u*PI*4.)),12.)+.012*pow(absf(cos(v*PI*6.)),14.)
			var fold:=.014*sin(19.*u+4.*v)+.008*cos(46.*u-6.*v)
			rows.append(Vector3(u*.961-drop*signf(u)*.049,.677+roll+fold-seam-drop*.34,-1.041+v*1.485+v*.032*sin(u*7.)))
	for i in 34:
		for j in 19:
			var start:=i*20+j
			var tone:=CREAM if j==17 or i in [2,31] else dye
			# Keep the full quilt grid. Work soft contact into the four shared
			# colour samples under the pillow edge and the turned-down runner.
			var first:=colors.size()
			face(rows[start],rows[start+1],rows[start+21],rows[start+20],tone,CLOTH)
			for k in 4:
				var p:=rows[start+WELT_ORDER[k]]
				var cushion_edge:=smoothstep(.259,.462,p.z)*(.92-smoothstep(.62,.88,absf(p.x)))
				var hem:=1.-smoothstep(.0,.106,absf(p.z+.53))
				var shade:=.25*cushion_edge+.17*hem+.18*(1.-smoothstep(.34,.665,p.y))
				colors[first+k]=tone.darkened(shade)
	linen(Vector3(-.862,0,0),1.724,[Vector2(.711,-.53),Vector2(.712,-.68),Vector2(.719,-1.02),Vector2(.604,-1.087),Vector2(.262,-1.111)],GOLD if area!=1 else JADE,3)
	pose=old
