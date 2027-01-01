extends RefCounted
## Leased with one home. Scan references use the game's weak texture cache.
const Map=preload("res://native/morozov_surface_detail.gd")
const Catalog=preload("res://assets/pbr_library/catalog.gd")
const M=preload("millwork.gd")

static func bind(area:int,depot:=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("house.gdshader")
	Catalog.bind(mat,"timber","oak")
	Catalog.bind(mat,"stone","marble")
	var masonry:bool=area==3
	var atlas:=["detail/white_sandstone_bricks_diff_2k","detail/white_sandstone_bricks_nor_gl_2k","detail/white_sandstone_bricks_arm_2k"] if masonry else ["grey_plaster_diff_1k","grey_plaster_nor_gl_1k","architecture/grey_plaster_arm_1k"]
	for i in 3:
		var textile:String=["denim_fabric_diff_1k","denim_fabric_nor_gl_1k","living/denim_arm"][i]
		mat.set_shader_parameter(["fabric","thread","weave"][i],Map.vram_plate("res://assets/"+textile+".jpg",i==1,i==2))
		mat.set_shader_parameter(["wall","relief","grain"][i],Map.vram_plate("res://assets/"+atlas[i]+".jpg",i==1,i==2))
	mat.set_shader_parameter("region",area)
	mat.set_shader_parameter("workshop",depot)
	return mat

static func windows(r,m:M,center:float,width:float,dye:Color):
	var port:bool=r.area==2
	var modern:bool=r.area==1
	var top:=2.838
	var left:=center-width*.5
	var right:=center+width*.5
	var blind:=M.new()
	# Continuous roller behind the hanging drapes. A clear gap to the cat
	# on the sill, including the bottom weight at full extension.
	var length:=1.73
	if modern or port:
		var rows:=32 if modern else 26
		for j in rows:
			var h:=length/rows
			blind.box(Vector3(0,-h*(j+.5),0),Vector3(width-.056,.94*h,.028),M.CREAM if modern else M.RUSSET,M.ASH,Basis(Vector3.RIGHT,.21))
			for side in [-1.,1.]:
				blind.box(Vector3(side*width*.32,-h*(j+.5),.021),Vector3(.016,h,.021),M.DARK,M.CLOTH)
	else:
		blind.box(Vector3(0,-length*.5,0),Vector3(width-.056,length,.022),dye,M.CLOTH)
		for i in 7:
			blind.box(Vector3(0,-.178-.24*i,.022),Vector3(width-.062,.018,.032),M.GOLD if r.area==3 else M.CREAM,M.CLOTH)
	blind.box(Vector3(0,-length,0),Vector3(width-.025,.039,.058),M.DARK,M.ASH)
	r.blind=M.place(r,blind.bake(),"LinenShade",0.)
	r.blind.material_override=r.finish
	r.blind.position=Vector3(center,top,-.504)
	m.box(Vector3(center,top+.059,-.455),Vector3(width+.27,.12,.21),M.DARK,M.ASH)
	r.cord=Vector3(right-.232,1.568,-.291)
	m.beam(Vector3(r.cord.x,top,-.38),r.cord,.009,.009,M.CREAM,M.CLOTH)
	m.turn(r.cord-Vector3.UP*.092,[Vector2(.028,0),Vector2(.029,.028),Vector2(.016,.058),Vector2(.01,.105)],M.GOLD,M.METAL,12)
	if modern: return
	for side in [-1.,1.]:
		var edge:float=left if side<0 else right
		var curtain:Color=M.RUSSET if r.area==3 else dye
		for i in 24:
			for j in 6:
				var p:=PackedVector3Array()
				for delta in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(1,0)]:
					var u:float=(i+delta.x)/24.
					var v:float=(j+delta.y)/6.
					var pleat:=sin(30.*u+.52*v)
					var gather:=1.-.53*exp(-pow((v-.667)*6.,2.))
					var wide:=.21 if port else .39
					p.append(Vector3(edge+side*(.16-wide*u*gather),top-v*1.77+.016*pleat*v,-.28+.065*pleat*gather))
				var tint:=M.GOLD if i in [1,22] else curtain
				if side<0: m.face(p[0],p[1],p[2],p[3],tint,M.CLOTH)
				else: m.face(p[3],p[2],p[1],p[0],tint,M.CLOTH)
		m.box(Vector3(edge+.064*side,1.663,-.214),Vector3(.22,.039,.043),M.GOLD,M.METAL)
	if r.area==0:
		for i in 12:
			var x:float=1.16+.118*i
			m.box(Vector3(x,.48,-.482),Vector3(.078,.681,.138),Color("d7d0b7"),M.PAINT)
			m.box(Vector3(x,.79,-.409),Vector3(.055,.048,.015),M.CREAM,M.PAINT)
		for y in [.228,.747]: m.beam(Vector3(1.08,y,-.48),Vector3(2.61,y,-.48),.056,.055,M.CREAM,M.METAL)

static func sync(r,dt:float):
	var levels:=int(r.mains)+2*int(r.lounge.visible)+4*int(r.on(8) and r.mains)
	if levels!=r.circuit:
		r.circuit=levels
		r.finish.set_shader_parameter("power",float(r.mains))
		r.finish.set_shader_parameter("reading",float(r.lounge.visible))
		r.finish.set_shader_parameter("work",float(bool(levels&4)))
		if r.task_light: r.task_light.visible=bool(levels&4)
	# Sample the published scene lighting. Never advance the weather clock.
	var sun:DirectionalLight3D=r.air.scene.weather_sun
	var incident:=clampf(sun.light_energy*.55+.40,.41,1.21)
	var multiplier:=snappedf(incident*(1.-.16*clampf(r.air.state.cloud,0.,1.)),.02)
	if dt==0. or r.bounce!=r.sky_base*multiplier or r.extension!=float(r.on(9)):
		r.bounce=r.sky_base*multiplier
		r.extension=move_toward(r.extension,float(r.on(9)),dt/.86) if dt else float(r.on(9))
		var amount:=smoothstep(0.,1.,r.extension)
		r.blind.scale.y=.068+.932*amount
		r.sky_fill.light_energy=r.bounce*(1.-.84*amount)
		if r.mirror: r.mirror.set_shader_parameter("sky_fill",multiplier)
		r.finish.set_shader_parameter("daylight",multiplier*(1.-.83*amount))
