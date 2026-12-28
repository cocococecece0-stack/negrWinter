extends "res://native/xinhai_shipyard_steel.gd"
## Rail-mounted portal between the two existing tower abutments. Origin
## (0,0,26) in the south cell. The lowest steel is above the express roof.
func build() -> ArrayMesh:
	lod_error = .119
	# Two plate girders, transverse diaphragms and maintenance walks.
	box(Vector3(0,14.4,0),Vector3(26,.31,5.67),BLUE,OXIDE)
	for i in 11:
		box(Vector3((i-5)*2.51,13.77,0),Vector3(.19,1.07,5.31),RED,METAL)
	for s: float in [-1.,1.]:
		var edge := Vector3(0,13.78,2.48*s)
		box(edge,Vector3(26,1.19,.21),RED,OXIDE)
		for y: float in [-.62,.59]:
			box(edge+Vector3.UP*y,Vector3(26,.14,.63),RED,METAL)
		for i in 17:
			var rib := edge+Vector3((i-8)*1.58,0,s*.22)
			box(rib,Vector3(.115,1.2,.234),RED,METAL)
			box(rib+Vector3.UP*1.32,Vector3(.073,1.17,.071),SAFETY,METAL)
			fine_detail = true
			for h: float in [-.405,.405]:
				var anchor := rib+Vector3(0,h,s*.11)
				tube(anchor,anchor+Vector3.BACK*s*.076,.066,STEEL,6)
			if i<16:
				var lead := rib+Vector3(0,-.21,-s*.417)
				var loop := lead+Vector3(.79,-.421,0)
				tube(lead,loop,.031,CHARCOAL,5)
				tube(loop,lead+Vector3.RIGHT*1.58,.031,CHARCOAL,5)
			fine_detail = false
		for h: float in [1.33,1.87]:
			box(edge+Vector3(0,h,s*.22),Vector3(26,.074,.081),SAFETY,METAL)
		for j in 4:
			var led := edge+Vector3((j-1.5)*6.,-.69,-s*.26)
			box(led,Vector3(1.93,.137,.346),CHARCOAL,METAL)
			box(led-Vector3.UP*.079,Vector3(1.79,.043,.23),WHITE,LIGHT)
		for a: float in [-1.,1.]:
			var foot := Vector3(a*7.,14.55,s*1.72)
			box(foot+Vector3.UP*.31,Vector3(2.38,.67,1.86),CHARCOAL,METAL)
			beam(foot,Vector3(a*1.68,20.1,s*1.57),.83,.92,RED,OXIDE)
			beam(foot,Vector3(a*5.68,19.32,s*1.57),.46,.48,RED)
			beam(Vector3(a*5.68,19.32,s*1.57),Vector3(a*1.68,20.1,s*1.57),.44,.48,WHITE)
	box(Vector3(0,19.99,0),Vector3(8.58,.68,4.92),RED,OXIDE)
	taper(Vector3(0,20.26,0),.97,2.51,2.07,CHARCOAL,METAL,16)
	taper(Vector3(0,20.72,0),.14,2.54,2.54,SAFETY,METAL,16)
	# Slew over the longitudinal gap. The suspended hook never crosses x=8.
	pose = Transform3D(Basis(Vector3.UP,PI*.5),Vector3.ZERO)
	box(Vector3(0,21.45,0),Vector3(9.8,.64,4.17),BLUE,OXIDE)
	for s: float in [-1.,1.]:
		var tip := Vector3(-1.43,33.,s*.84)
		for e: float in [-1.,1.]:
			beam(Vector3(3.66*e,21.52,s*1.73),tip,.53,.47,RED,OXIDE)
			beam(tip,Vector3(19.4*e,25.23,s*1.11),.114,.11,CHARCOAL)
		beam(tip,Vector3(11.3,25.23,s*1.11),.092,.091,CHARCOAL)
		for h: float in [23.,25.18]:
			box(Vector3(1.5,h,s*1.12),Vector3(43.,.28,.33),RED,OXIDE)
		for i in 22:
			var h := 23. if i%2==0 else 25.18
			var x := -20.+i*1.95
			beam(Vector3(x,h,s*1.12),Vector3(x+1.95,48.18-h,s*1.12),.171,.153,WHITE if i>=20 else RED)
			if s>0.: box(Vector3(x,23.,0),Vector3(.14,.19,2.29),RED,METAL)
		box(Vector3(1.5,22.77,s*1.12),Vector3(43.,.151,.113),STEEL,METAL)
		# Reeved load block and paired sheaves.
		for e: float in [-1.,1.]:
			tube(Vector3(18.+e*.77,22.4,s*.57),Vector3(18.+e*.31,16.11,s*.57),.045,CHARCOAL,6)
		wheel(Vector3(18.,16.14,s*.57),Vector3.BACK,.48,.19,SAFETY)
		box(Vector3(18.,22.42,s*.78),Vector3(2.84,.56,1.07),SAFETY,OXIDE)
	box(Vector3(18.,15.75,0),Vector3(1.23,.63,1.32),CHARCOAL,METAL)
	var tail := Vector3(18.,15.53,0)
	for i in 8:
		var t := i*.62
		var p := Vector3(18.+.48*sin(t),14.88+.56*cos(t),0)
		beam(tail,p,.204,.272,STEEL)
		tail = p
	box(Vector3(-1.43,33.,0),Vector3(1.72,.69,2.69),RED,METAL)
	taper(Vector3(-1.43,33.31,0),.48,.24,.19,Color("ff4221"),LIGHT)
	# Counterweight slabs, winch room, louvred ventilation.
	for j in 5:
		box(Vector3(-18.,21.74+j*.68,0),Vector3(4.-j*.09,.638,3.79),Color("a39987"))
	box(Vector3(-11.4,24.,0),Vector3(7.39,3.81,3.14),BLUE,OXIDE)
	for s: float in [-1.,1.]:
		for j in 8:
			box(Vector3(-13.94,23.22+.217*j,s*1.59),Vector3(1.77,.11,.15),STEEL,METAL)
		box(Vector3(-10.19,24.37,s*1.59),Vector3(4.62,.93,.09),WHITE,PAINT)
	_pose_cab()
	return bake()

func _pose_cab():
	pose.origin += pose.basis*Vector3(5.51,21.1,-1.21)
	box(Vector3.ZERO,Vector3(2.61,2.53,2.31),BLUE,GLASS)
	for s: float in [-1.,1.]:
		box(Vector3(0,s*1.26,0),Vector3(2.99,.23,2.69),WHITE,METAL)
		for x: float in [-1.3,0.,1.3]:
			box(Vector3(x,0,s*1.154),Vector3(.11,2.54,.126),WHITE,METAL)
		box(Vector3(0,-.89,s*1.17),Vector3(2.75,.45,.15),SAFETY,OXIDE)
		box(Vector3(1.36,.22,.48*s),Vector3(.091,1.93,.091),BLUE,METAL)
		box(Vector3(-1.41,1.1,.98*s),Vector3(.41,2.43,.36),RED,METAL)
