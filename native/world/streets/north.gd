extends RefCounted
## Secondary structure on the existing bearings. +Z points out of the wall.
## All elements join the owner's single indexed surface.
const K=preload("res://native/architecture_mesh.gd")
const BLUE=Color("486974")
const STAIN=Color("704c3b")
const TIN=Color("879191")
const SEAL=Color("323635")
const FROST=Color("c2d3d6")
const LINEN=Color("b9aa8b")

static func sash(m:K,base:Vector3,w:float,d:float,closed:bool,style:int,level:int):
	# Pier, side return and a single casement left ajar on sheltered landings.
	var x:float=w*(.25 if w<5. else .1)
	var sign_x:float=-1. if (level+style)%2 else 1.
	var at:=base+Vector3(x*sign_x,1.86,d+.073 if not closed else d-.155)
	var span:=w/(5. if w>=5. else 3.)-.12
	if closed and (level+style)%3==1:
		var hinge:=at-Vector3.RIGHT*(span*.5)
		var old:=m.pose
		m.pose=old*Transform3D(Basis(Vector3.UP,-.28),hinge)
		m.jamb(Vector3(span*.5,0.,0.),Vector3(span,1.22,.048),BLUE,K.GLASS)
		for i:float in [-1.,1.]:
			m.box(Vector3(span*.5,.606*i,.019),Vector3(span,.048,.068),LINEN,K.PAINT)
		m.box(Vector3(span,0.,0.),Vector3(.051,1.28,.082),LINEN,K.PAINT)
		m.pose=old
	elif not closed:
		var colour:=STAIN if style in [0,1] else BLUE
		# A folded infill, with a lost corner and weathered fixing rail.
		for i in 3:
			var p:=base+Vector3(sign_x*(w*.5-.34-.61*i),.67,d+.018)
			m.jamb(p,Vector3(.586,.84,.064),colour.lightened(.042*i),K.OXIDE)
			m.jamb(p+Vector3(.232,.012,.052),Vector3(.026,.79,.054),TIN,K.METAL)
		m.box(base+Vector3(0,1.233,d-.02),Vector3(w-.21,.065,.194),FROST,K.SNOW)
		if level==1:
			for i in 6:
				var h:=.105+.061*((i*7+style)%5)
				m.taper(base+Vector3(-w*.26+i*.103,1.19-h,d+.062),h,.004,.027,FROST,K.GLASS,5)

static func entrance(m:K,width:float,style:int):
	# The public door itself stays clear. Recessed plant-room lights either
	# side of the stair connect the canopy back to the dark masonry plinth.
	var sense:float=-1. if style&1 else 1.
	var c:=Vector3(-sense*(width*.5+1.41),.545,.041)
	m.jamb(c,Vector3(1.87,.764,.14),SEAL,K.STONE)
	m.jamb(c+Vector3.BACK*.105,Vector3(1.59,.512,.09),BLUE,K.GLASS)
	for i in 6:
		m.jamb(c+Vector3((i-2.5)*.287,0,.182),Vector3(.043,.592,.058),STAIN,K.OXIDE)
	m.box(c+Vector3(0,.406,.119),Vector3(2.01,.117,.52),TIN,K.STONE)
	m.box(c+Vector3(.036,.486,.146),Vector3(1.9,.056,.479),FROST,K.SNOW,Basis(Vector3.BACK,-.012))
	for i in 2:
		var end:=Vector3(c.x,2.67+.121*i,.156)
		m.beam(end,Vector3(0,2.67+.121*i,.156),.047,.06,SEAL)
		m.beam(end,end+Vector3(0,-1.28,.0),.047,.048,SEAL)
	m.box(c+Vector3(0,.907,.114),Vector3(.328,.421,.224),BLUE,K.PAINT)
	m.jamb(c+Vector3(0,.89,.256),Vector3(.226,.164,.057),LINEN,K.PAINT)

static func rack(m:K,h:float,l:float,style:int,lod:int):
	# Industrial access bridges. Retain the weight of the outer rail at mid.
	var a:=Vector3(0,h-.44,2.107)
	m.box(a,Vector3(l+.24,.081,.084),STAIN,K.OXIDE)
	for i in 5:
		var p:=a+Vector3((i-2)*l*.25,-.92,0)
		m.box(p+Vector3.UP*.45,Vector3(.063,.99,.066),TIN,K.METAL)
		if lod==0:
			m.beam(p,p+Vector3(0,-.88,-2.14),.079,.078,TIN)
	if lod>0: return
	m.box(a-Vector3.UP*.51,Vector3(l+.24,.062,.056),TIN,K.OXIDE)
	var sign_x:=1. if style==3 or style==7 else -1.
	var top:=Vector3(sign_x*(l*.5-.56),h+1.87,.98)
	for i in 2:
		m.box(top+Vector3(0,.36*i,0),Vector3(1.43-.37*i,.37,1.17-.13*i),BLUE,K.PAINT)
		m.box(top+Vector3(0,.185+.36*i,0),Vector3(1.51-.37*i,.06,1.24-.13*i),FROST,K.SNOW)
	for j in 4:
		m.jamb(top+Vector3(0,j*.075-.111,.609),Vector3(1.19,.048,.108),SEAL,K.METAL)

static func shopfront(m:K,style:int,street:bool,paint:Color):
	# The joinery attaches flat to a free end pier. The main hinge, fascia
	# and pedestrian route of the original facade are not moved.
	var back:=m.pose
	var sign_x:=1. if style%2 else -1.
	m.pose=back*Transform3D(Basis.IDENTITY,Vector3(sign_x*8.322,0,0))
	var y:=2.71 if street else 2.584
	var c:=Vector3(0,y,.123)
	m.box(c,Vector3(2.84,.159,.347),SEAL,K.METAL)
	m.box(c+Vector3(0,.108,.023),Vector3(2.79,.063,.279),FROST,K.SNOW)
	if street:
		for j in 3:
			m.jamb(c+Vector3((j-1)*.84,-.12,.078),Vector3(.78,.078,.102),LINEN,K.LIGHT)
	else:
		var u:=sign_x*1.31
		m.box(Vector3(u,1.57,.176),Vector3(.097,1.96,.111),TIN,K.METAL)
		for j in 4:
			m.jamb(Vector3(u,.86+.43*j,.204),Vector3(.188,.062,.114),STAIN,K.OXIDE)
		m.box(Vector3(u,2.23,.245),Vector3(.297,.25,.194),paint,K.PAINT)
	m.pose=back

# Folded snow lip with a broken crest and a tucked lower edge. Two
# uninterrupted strips in the original canopy draw, no extra alpha.
static func drift(m:K,root:Vector3,length:float,thick:float,overhang:float,pattern:int):
	var side:=Vector3.RIGHT*length
	var up:=Vector3.UP*thick
	var prev:=PackedVector3Array()
	for j in 9:
		var t:=float(j)*.125
		var s:=.55+.35*sin(t*6.+pattern)+.10*cos(t*17.-pattern)
		var p:=root+side*t
		var tip:=p+Vector3.BACK*overhang*(.51+.49*s)
		var crest:=p.lerp(tip,.68)+up*(.34+.74*s)
		var edge:=tip+up*.18
		var row:=PackedVector3Array([p,crest,edge,tip-up*(.32+.4*s),p-up*.1])
		if j:
			for k in 4:
				m.face(prev[k],prev[k+1],row[k+1],row[k],FROST if k<2 else Color("96acb8"),K.SNOW)
		if j==0: m.face(row[3],row[2],row[1],row[0],FROST,K.SNOW)
		elif j==8: m.face(row[0],row[1],row[2],row[3],FROST,K.SNOW)
		prev=row

static func shelter(m:K,district:int,enamel:Color):
	# Meltwater gathers under the two seams of the rolled gutter.
	var hand:=1. if district in [1,3,5,6] else -1.
	drift(m,Vector3(-3.36,3.795,3.28),6.72,.197,.57,district)
	var heavy:=district in [2,3,6,7]
	for s:float in [-1.,1.]:
		var x:=s*(3.16 if heavy else 2.93)
		var p:=Vector3(x,3.23,3.25)
		m.beam(p+Vector3.BACK*.09,p-Vector3.BACK*1.63,.095,.104,TIN)
		# On the industrial lines the brackets are straight gussets.
		# At the residential stops, follow a quadrant of rolled strap.
		if heavy:
			m.beam(p,p+Vector3(0,-.54,-1.54),.088,.11,STAIN,K.OXIDE)
			m.beam(p+Vector3(0,-.54,-1.54),p+Vector3(0,.1,-1.54),.087,.089,TIN)
		else:
			var center:=p-Vector3(0,.58,.84)
			for j in 5:
				var a:=j*PI*.1
				var b:=(j+1)*PI*.1
				m.beam(center+Vector3(0,.58*sin(a),.84*cos(a)),center+Vector3(0,.58*sin(b),.84*cos(b)),.061,.077,enamel,K.PAINT)
			m.beam(center+Vector3.BACK*.84,p,.066,.075,TIN)
		var seam:=Vector3(s*1.69,3.264,3.91)
		for j in (5 if hand==s else 2):
			var h:=.09+.032*posmod(district+5*j,9)
			m.taper(seam+Vector3(.076*j,-h,0.),h+.034,.004,.032,FROST,K.SNOW,5)

static func vent(m:K,flue:Vector3,hand:float):
	# Weather hood, two stays and a service collar on the courtyard flue.
	var elbow:=flue+Vector3(.21*hand,.03,0)
	m.taper(elbow,.49,.131,.113,TIN,K.METAL,8)
	m.taper(elbow+Vector3.UP*.375,.061,.149,.149,STAIN,K.OXIDE,8)
	for s:float in [-1.,1.]:
		m.beam(elbow+Vector3(.102*s,.43,0),elbow+Vector3(.12*s,.605,0),.035,.039,SEAL)
	m.taper(elbow+Vector3.UP*.59,.093,.254,.036,TIN,K.METAL,8)
	m.taper(elbow+Vector3.UP*.627,.09,.214,.008,FROST,K.SNOW,8)
