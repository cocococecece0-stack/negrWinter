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
