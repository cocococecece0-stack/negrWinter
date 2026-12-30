extends RefCounted
## Eaves and lanterns are built in a 20 m frame. The cell owns the instances,
## not the meshes. Keep RNG independent from lot dimensions and traffic.
const Retrofit = preload("res://native/morozov_facades/retrofit.gd")
const Parts = preload("res://native/morozov_facades/parts.gd")
const Kit = preload("res://native/architecture_mesh.gd")
const SNOW = Color("e1e9ee")
const ZINC = Color("425865")
const COPPER = Color("97523b")
const STONE = Color("bcb39e")
const GLASS = Color("426675")
const BULB = Color("ffbe79")
var library := preload("res://native/morozov_facades/library.gd").new()
var models := {}
var returns := {}
var proxies := {}
var courtyards := {}
var mobile := OS.has_feature("mobile") or OS.has_feature("ios") or OS.get_cmdline_user_args().has("--touch")

func release():
	library.release()
	models.clear()
	returns.clear()
	proxies.clear()
	courtyards.clear()

func build(body: Node3D, blocks: Array, district: int):
	library.bind(body.get_parent())
	if body.has_meta("parcels"):
		var orders = preload("res://native/architecture_identity/batches.gd").attach(body,"morozov")
		preload("res://native/urban_art/curb.gd").winter(orders,body)
	var poses: Array[Transform3D] = []
	var cell := Vector2i(roundi(body.position.x*.01),roundi(body.position.z*.01))
	for block in blocks:
		var pos: Vector3 = block[0]
		var size: Vector3 = block[1]
		var omit := preload("res://native/north/street.gd").side(body,pos) if district==0 else -1
		var orientation := (0 if pos.x<0. else 3) if pos.z<0. else (1 if pos.x<0. else 2)
		var seed := hash(Vector3i(cell.x,cell.y,orientation))
		block[2] = library.finish(cell,pos,district,block[2],omit,seed%2)
		if pos.y-size.y*.5>1.: continue
		var floors := roundi(size.y/3.15)
		var turn := Basis(Vector3.UP,orientation*PI*.5)
		var outline := Basis.from_scale(Vector3(size.x*.05,1.,size.z*.05))*turn
		var base := Vector3(pos.x,-.09,pos.z)
		preload("res://native/architecture_identity/winter.gd").dress(body,district,Transform3D(outline,base),floors,seed,omit)
		var layout := seed%2
		var key := Vector3i(district,floors,layout+2*(omit+1))
		if not returns.has(key):
			returns[key] = _elevations(district,floors,layout,false,omit)
		var walls := Kit.place(body,returns[key],"ServiceElevation",73. if mobile else 115.)
		walls.transform = Transform3D(outline,base)
		if district==5:
			if not courtyards.has(key):
				courtyards[key] = _elevations(district,floors,layout,true)
			var back := Kit.place(walls,courtyards[key],"CourtSide",walls.visibility_range_end)
			back.set_meta("roof_height",size.y)
			back.add_to_group("morozov_tower_courts")
		# The historic station already has pitched roofs on three of four lots.
		if district==1: continue
		var roof := base+Vector3.UP*(size.y+.25)
		var scale_y := .87+.046*((seed>>2)%7)
		var shape := outline.scaled(Vector3(1.,scale_y,1.))
		if district==5:
			roof.y += 7.84
			shape = shape.scaled(Vector3(.67,1.,.72))
		if seed&4: shape = shape*Basis(Vector3.UP,PI)
		poses.append(Transform3D(shape,roof))
	if poses.is_empty(): return
	if not models.has(district):
		models[district] = _roof(district)
		if mobile: proxies[district] = _occluding_roof(district)
	# One draw per 100 m cell for all crowns, also in the shadow pass.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = models[district]
	mm.instance_count = poses.size()
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	var cluster := Node3D.new()
	cluster.name = "Rooflines"
	body.add_child(cluster)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = mm
	batch.visibility_range_end = 201. if mobile else 268.
	batch.visibility_range_end_margin = 9.
	cluster.add_child(batch)
	if mobile:
		# Avoid resubmitting every railing, lamp and roof rib per cascade.
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := MultiMeshInstance3D.new()
		shade.name = "RoofShadow"
		shade.multimesh = MultiMesh.new()
		shade.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		shade.multimesh.instance_count = poses.size()
		for i in poses.size(): shade.multimesh.set_instance_transform(i,poses[i])
		shade.multimesh.mesh = proxies[district]
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_end = 144.
		cluster.add_child(shade)

func _occluding_roof(district: int) -> ArrayMesh:
	var m := Kit.new()
	match district:
		2:
			for i in 3:
				var x := -10.35+6.9*i
				_span(m,x,x+6.53,.06,3.85,10.42,SNOW,Kit.SNOW)
				_span(m,x+6.53,x+6.9,3.85,.06,10.42,GLASS,Kit.GLASS)
		3,7:
			var h := 5.2 if district==7 else 3.65
			for i in 4:
				var a := PI*(i*.25-.5)
				var b := a+PI*.25
				_span(m,10.35*sin(a),10.35*sin(b),.045+h*cos(a),.045+h*cos(b),10.36,SNOW,Kit.SNOW)
		4:
			_span(m,-8.,-3.,.12,3.58,6.,SNOW,Kit.SNOW)
			_span(m,-3.,5.,3.58,2.44,6.,GLASS,Kit.GLASS)
			_span(m,5.,5.3,2.44,.12,6.,ZINC,Kit.METAL)
		5: m.box(Vector3(0,1.35,0),Vector3(9.7,2.7,9.7),ZINC)
		6:
			for x in [-5.,5.]:
				var h := 8.56 if x<0 else 5.84
				m.box(Vector3(x,h*.5,3.),Vector3(2.43,h,2.43),ZINC)
		_: m.box(Vector3(-1.6,1.44,0),Vector3(9.7,2.98,5.3),STONE)
	return m.bake(true)

func _roof(district: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .18
	match district:
		2: # North-light mill, three unequal sawteeth and vertical glazing.
			for i in 3:
				var x := -10.35+6.9*i
				_span(m,x,x+6.53,.06,3.85,10.42,SNOW,Kit.SNOW)
				_span(m,x+6.53,x+6.9,3.85,.06,10.42,GLASS,Kit.GLASS)
				m.box(Vector3(x+6.59,3.87,0),Vector3(.48,.14,20.98),SNOW,Kit.SNOW)
				m.fine_detail = true
				for j in 8:
					m.beam(Vector3(x+6.92,.04,j*2.9-10.15),Vector3(x+6.56,3.88,j*2.9-10.15),.11,.15,ZINC)
				m.fine_detail = false
		3,7: # Ribbed barrel-vaulted port stores and aircraft sheds.
			var h := 5.2 if district==7 else 3.65
			for i in 10:
				var a := PI*(i*.1- .5)
				var b := a+PI*.1
				var x := 10.35*sin(a)
				var nx := 10.35*sin(b)
				var y := .045+h*cos(a)
				var ny := .045+h*cos(b)
				_span(m,x,nx,y,ny,10.36,SNOW,Kit.SNOW)
				m.fine_detail = true
				for z in [-10.42,-5.18,0.,5.18,10.42]:
					m.beam(Vector3(x,y+.06,z),Vector3(nx,ny+.06,z),.13,.16,ZINC)
				m.fine_detail = false
			for z in [-10.42,10.42]:
				m.box(Vector3(0,1.32,z),Vector3(12.,1.45,.14),GLASS,Kit.GLASS)
				for i in 7: m.box(Vector3(2*i-6,1.32,z),Vector3(.13,1.52,.24),STONE)
		4: # Clerestory laboratory with a raised strip of north-facing lights.
			_span(m,-8.,-3.,.12,3.58,6.,SNOW,Kit.SNOW)
			_span(m,-3.,5.,3.58,2.44,6.,GLASS,Kit.GLASS)
			_span(m,5.,5.3,2.44,.12,6.,ZINC,Kit.METAL)
			for i in 9:
				m.beam(Vector3(-3.,3.66,i*1.5-6),Vector3(5.,2.52,i*1.5-6),.14,.14,STONE)
			m.box(Vector3(6.74,.74,3.),Vector3(2.35,1.8,4.8),ZINC,Kit.METAL)
			m.box(Vector3(6.74,1.71,3.),Vector3(2.5,.16,5.1),SNOW,Kit.SNOW)
		5: # Recessed broadcast equipment, trussed antenna and red obstruction light.
			m.box(Vector3(0,0,0),Vector3(20.7,.26,20.7),SNOW,Kit.SNOW)
			m.taper(Vector3.ZERO,2.6,6.3,4.1,ZINC,Kit.METAL,12)
			m.box(Vector3(0,2.66,0),Vector3(8.4,.23,8.4),SNOW,Kit.SNOW)
			# Masts, ducts and radomes are now shared across the near/far handoff.
		6:
			for x in [-5.,5.]:
				for j in 4:
					var height := 2.14 if x<0 else 1.46
					m.taper(Vector3(x,height*j,3.),height,1.7-.23*j,1.47-.23*j,COPPER if j%2==0 else STONE,Kit.PAINT,12)
				m.taper(Vector3(x,0,-4.),2.64,2.1,1.3,ZINC,Kit.METAL)
				m.box(Vector3(x,2.64,-4.),Vector3(2.91,.23,2.91),SNOW,Kit.SNOW)
		_:
			# Asymmetric lift overruns, snow guards and paired chimney pots.
			m.box(Vector3(-1.6,1.37,0),Vector3(9.6,2.92,5.25),STONE)
			m.box(Vector3(-1.6,2.91,0),Vector3(10.,.29,5.66),SNOW,Kit.SNOW)
			m.box(Vector3(-1.6,1.8,2.66),Vector3(8.6,.85,.13),GLASS,Kit.GLASS)
			for i in 2:
				m.taper(Vector3(-4.+i*1.4,2.9,0),1.83,.41,.38,ZINC,Kit.METAL)
				m.box(Vector3(-4.+i*1.4,4.77,0),Vector3(1.,.14,1.),SNOW,Kit.SNOW)
			for s in [-1.,1.]:
				m.box(Vector3(s*9.8,.28,0),Vector3(.42,.73,20.1),STONE)
				m.box(Vector3(s*9.8,.69,0),Vector3(.51,.1,20.2),SNOW,Kit.SNOW)
	# Sheet ends, seams and upper guard wire share the existing roof draw.
	if district in [0,4,5,6]:
		for face in 4:
			var turn := Basis(Vector3.UP,face*PI*.5)
			m.pose = Transform3D(turn,turn.z*9.998)
			_edge(m,10.054,.08,.0,ZINC)
			if district==5 or district==4:
				for j in 8:
					var p := Vector3(j*2.8-9.8,.12,-.36)
					m.jamb(p+Vector3.UP*.51,Vector3(.069,1.02,.086),ZINC,Kit.METAL)
				_ledge(m,Vector3(0,1.15,-.36),Vector3(19.74,.071,.089),ZINC,Kit.METAL)
		m.pose = Transform3D.IDENTITY
	if district in [0,4,5,6]:
		Retrofit.vent(m,Vector3(5.7,0.,-5.63),district==6)
	elif district==2:
		Retrofit.vent(m,Vector3(-8.68,.72,-5.41),true)
	preload("res://native/urban_art/roofscape.gd").winter(m,district,true)
	Parts.tag(m,0,Parts.ROOF)
	return library.assembled(m)

# Extruded cross section, wound outwards including both closed end cheeks.
func _edge(m: Kit, half: float, y: float, z: float, trim: Color):
	var section := [Vector2(0.,-.291),Vector2(.186,-.271),Vector2(.226,-.171),Vector2(.39,-.143),Vector2(.409,-.082),Vector2(.379,.032),Vector2(-.35,.113)]
	for j in section.size()-1:
		var a := Vector3(-half,y+section[j].y,z+section[j].x)
		var b := Vector3(-half,y+section[j+1].y,z+section[j+1].x)
		var w := Vector3.RIGHT*half*2.
		m.face(a,a+w,b+w,b,SNOW if j==5 else trim,Kit.SNOW if j==5 else Kit.METAL)

func _span(m: Kit, x: float, nx: float, y: float, ny: float, depth: float, paint: Color, kind: int):
	var a := Vector3(x,y,depth)
	var b := Vector3(nx,ny,depth)
	var c := Vector3(nx,ny,-depth)
	var d := Vector3(x,y,-depth)
	m.face(a,b,c,d,paint,kind)
	m.face(Vector3(x,-.12,depth),Vector3(nx,-.12,depth),b,a,COPPER,Parts.ZINC)
	m.face(Vector3(nx,-.12,-depth),Vector3(x,-.12,-depth),d,c,COPPER,Parts.ZINC)

# Deep fittings are inset 2.8 m, outer sills .44 m (depth .29). Balconies
# protrude <=1.6 m. Intersect the eye ray with both back wall planes.
# Keep a guard band for camera movement, oblique views and rooftop travel.
static func court_hidden(eye: Vector3, roof_height: float) -> bool:
	if eye.y<.3 or eye.y>roof_height-1. or minf(eye.x,eye.z)<-7.: return false
	return eye.x<8.+1.4*(eye.z+9.) and eye.z<8.+1.4*(eye.x+9.)

func _elevations(district: int, floors: int, variant: int, back_only := false, omit := -1) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .070 if mobile else .135
	var factory := district in [2,3,6,7]
	var old := district==1
	var h := 3.15*floors
	var enamel: Color = [Color("425f67"),COPPER,Color("856246"),ZINC,Color("48685f"),Color("375575"),COPPER,ZINC][district]
	var edge := Color("cab08c") if old else Color("c1c6be")
	for face in 4:
		if face==omit: continue
		var basis := Basis(Vector3.UP,face*PI*.5)
		m.pose = Transform3D(basis,basis.z*10.)
		var first := m.finishes.size()
		var yard := face>=2
		var bottom := 0. if yard else 12.6
		if bottom<h and not back_only:
			m.box(Vector3(0,h-.09,.18),Vector3(20.42,.25,.52),enamel,Kit.PAINT)
			for side in [-1.,1.]:
				m.jamb(Vector3(side*9.58,(h+bottom)*.5,.18),Vector3(.18,h-bottom,.19),ZINC,Kit.METAL)
		if district==5 and not back_only:
			for sign_x in [-1.,1.]:
				var x: float = sign_x*3.33
				m.jamb(Vector3(x,h*.5,.25),Vector3(.41,h,.62),edge)
				m.jamb(Vector3(x,h*.5,.61),Vector3(.16,h,.18),ZINC,Kit.METAL)
			if yard:
				m.box(Vector3(0,.24,.06),Vector3(20.,.57,.19),ZINC)
				for row in range(1,floors):
					_ledge(m,Vector3(0,row*3.15,.095),Vector3(20.14,.185,.29),enamel)
		if not yard and not back_only and district in [4,5]:
			# Keep both street returns in their existing cached surface.
			# Leave entrances and the separate stairwell stack unobstructed.
			var bay_x := 5. if (variant+face)%2==0 else -5.
			var first_row := 1 if district==5 else 2
			for floor_id in range(first_row,floors):
				var glazed := (floor_id+face+variant)%5 in [1,3]
				_loggia(m,bay_x,floor_id*3.15,enamel,glazed,district==5)
			_ledge(m,Vector3(bay_x,h-.05,.77),Vector3(3.22,.19,1.67),SNOW,Kit.SNOW)
		if district==5 and yard!=back_only:
			Parts.tag(m,first,Parts.STREET if mobile else Parts.SERVICE_PC)
			continue
		if yard:
			if district!=5: m.box(Vector3(0,.24,.06),Vector3(20.,.57,.19),ZINC)
			# Snow canopies over the service doors and conduit risers.
			var x := 1.667 if variant==1 else -1.667
			m.box(Vector3(x,1.29,.06),Vector3(2.46,2.58,.23),enamel,Kit.PAINT)
			m.jamb(Vector3(x,1.31,.21),Vector3(.076,2.6,.09),STONE)
			m.box(Vector3(x,2.69,.64),Vector3(3.1,.16,1.54),ZINC,Kit.METAL)
			m.box(Vector3(x,2.83,.64),Vector3(3.17,.14,1.58),SNOW,Kit.SNOW)
			m.box(Vector3(x,2.58,.83),Vector3(.83,.052,.24),BULB,Kit.LIGHT)
			m.fine_detail = true
			Retrofit.service(m,-6.31 if variant==1 else 6.31,district,enamel)
			for step in 3:
				m.box(Vector3(x,.05+step*.092,.85-step*.29),Vector3(2.77,.125,.39),STONE)
			for side in [-1.,1.]:
				m.beam(Vector3(x+side*1.33,.89,1.03),Vector3(x+side*1.33,1.17,.14),.068,.068,ZINC)
				m.box(Vector3(x+side*1.33,.51,1.),Vector3(.072,.86,.072),ZINC,Kit.METAL)
				m.box(Vector3(x+side*.51,1.92,.192),Vector3(.82,.75,.051),GLASS,Kit.GLASS)
			m.fine_detail = false
		if face==3 and omit<0:
			preload("res://native/urban_art/winter.gd").court(m,district,floors,variant)
		if face==1 and factory:
			preload("res://native/urban_art/winter.gd").industrial(m,district,variant,h)
		if old and face==variant:
			_bay(m,floors,edge)
		if factory:
			for i in 7:
				var px := (i-3)*20./6.
				var lift := minf(h-.12,6.24) if not yard and i==3 else 0.
				# Keep the existing bench envelopes clear on the two street faces.
				if not yard and i in [1,5]:
					lift = 1.36
					m.jamb(Vector3(px,.68,.04),Vector3(.44,1.36,.18),enamel,Kit.PAINT)
				m.jamb(Vector3(px,(h+lift)*.5,.24),Vector3(.44,h-lift,.68),enamel,Kit.PAINT)
				m.box(Vector3(px,h-.22,.33),Vector3(.7,.52,.84),edge)
			if yard and face==2: _escape(m,h)
		if old:
			for i in 6:
				var x := (i-2.5)*20./6.
				var y := 2.68+3.15*(floors-1)
				for sign_x in [-1.,1.]:
					m.beam(Vector3(x+1.39*sign_x,y,.33),Vector3(x,y+.37,.33),.14,.48,edge,Kit.STONE)
				m.jamb(Vector3(x,y+.22,.42),Vector3(.24,.41,.38),STONE)
		for row in range(0 if yard else 4,floors):
			var y := row*3.15
			if row>0 and not back_only:
				_ledge(m,Vector3(0,y,.095),Vector3(20.14,.185,.29),edge if old else enamel)
			if district==0 and row>0:
				var x := -5. if (face+variant)%2 else 5.
				_ledge(m,Vector3(x,y+.2,.68),Vector3(3.17,.22,1.42),edge)
				m.jamb(Vector3(x,y+.71,1.33),Vector3(3.07,.89,.11),enamel,Kit.PAINT)
				_ledge(m,Vector3(x,y+1.19,1.33),Vector3(3.11,.1,.2),SNOW,Kit.SNOW)
				m.fine_detail = true
				for side in [-1.,1.]:
					m.box(Vector3(x+side*1.47,y+.76,.67),Vector3(.105,.87,1.32),enamel,Kit.PAINT)
				if (row+variant)%3==1:
					m.jamb(Vector3(x,y+1.94,1.26),Vector3(2.99,1.48,.09),GLASS,Kit.GLASS)
					for i in 4:
						m.jamb(Vector3(x-1.44+i*.96,y+1.94,1.32),Vector3(.066,1.5,.096),edge)
					m.box(Vector3(x,y+2.72,.69),Vector3(3.13,.14,1.54),SNOW,Kit.SNOW)
				m.fine_detail = false
			# Reveal at the base of each bay. Only horizontal faces visible
			# from the street are needed at this scale.
			m.fine_detail = true
			for bay in 6:
				if yard and row==0 and bay==2+variant: continue
				var x := (bay-2.5)*20./6.
				if row<4 or (not mobile and row<8) or (bay+variant)%3==0:
					Retrofit.lining(m,x,y,factory,old,edge)
				var a := Vector3(x-1.22,y+.72,.29)
				var b := a+Vector3.RIGHT*2.44
				m.face(a,b,b+Vector3.UP*.085,a+Vector3.UP*.085,edge,Kit.STONE)
				m.face(a+Vector3.UP*.085,b+Vector3.UP*.085,b+Vector3(0,.085,-.3),a+Vector3(0,.085,-.3),SNOW,Kit.SNOW)
			m.fine_detail = false
		Parts.tag(m,first,Parts.STREET if mobile else Parts.SERVICE_PC)
		# Outdoor compressor with stand-offs, fan grille and condensate line.
		if not factory or face==1:
			_condenser(m,6.66 if (variant+face)%2 else -6.66,4.33+3.15*((face+variant)%mini(3,floors-1)))
	return library.assembled(m)

# Pressed sheet apron with side returns, separate snow rails and the
# occasional enclosed winter garden. Narrow mullions drop from the far LOD.
func _loggia(m: Kit, x: float, y: float, paint: Color, glazed: bool, tower: bool):
	var depth := 1.41 if tower else 1.19
	var apron := paint.darkened(.11) if tower else paint
	if int(round(y/3.15))%3==1: apron = apron.lerp(ZINC,.31)
	# Folded, thermally broken return. The cavity under the projecting slab
	# stays darker than the snow loading its upper lip.
	var anchor := m.pose
	m.pose = anchor.translated_local(Vector3.RIGHT*x)
	_edge(m,1.48,y+1.214,depth-.302,apron)
	m.pose = anchor
	_ledge(m,Vector3(x,y+.12,depth*.5),Vector3(3.05,.21,depth+.18),STONE)
	m.jamb(Vector3(x,y+.70,depth),Vector3(2.94,1.,.10),apron,Kit.PAINT)
	for side in [-1.,1.]:
		var line := Vector3(x+side*1.46,y+.21,0.)
		var flank: Vector3 = Vector3.BACK*(depth+.04)*side
		var a: Vector3 = line+Vector3.BACK*(depth+.04)*(.5-.5*side)
		m.face(a,a+Vector3.UP,a+Vector3.UP+flank,a+flank,apron,Kit.PAINT)
	# Expansion joints split each solid balcony panel into three cassettes.
	# The visible fold faces and slab toe survive the first LOD switch.
	for j in [-.49,.49]:
		m.jamb(Vector3(x+j,y+.676,depth+.054),Vector3(.041,.908,.034),ZINC,Kit.METAL)
	_ledge(m,Vector3(x,y+.247,depth+.068),Vector3(3.02,.065,.088),ZINC,Kit.METAL)
	_ledge(m,Vector3(x,y+1.23,depth),Vector3(3.,.085,.17),SNOW,Kit.SNOW)
	if glazed:
		for j in [-1.42,-.476,.476,1.42]:
			m.jamb(Vector3(x+j,y+2.,depth+.01),Vector3(.085,1.55,.089),STONE,Kit.METAL)
		m.jamb(Vector3(x,y+2.404,depth+.019),Vector3(2.91,.061,.066),STONE,Kit.METAL)
		m.jamb(Vector3(x,y+1.99,depth-.075),Vector3(2.92,1.48,.12),GLASS,Kit.GLASS)
		_ledge(m,Vector3(x,y+2.8,depth*.5),Vector3(3.14,.15,depth+.24),STONE)
	m.fine_detail = true
	for side in [-1.,1.]:
		m.box(Vector3(x+side*1.46,y+1.24,depth*.5),Vector3(.11,.074,depth+.1),SNOW,Kit.SNOW)
		if glazed:
			m.box(Vector3(x+side*1.43,y+2.,depth*.5),Vector3(.075,1.54,depth),GLASS,Kit.GLASS)
	for j in [0,3]:
		var post: float = x+(j-1.5)*.953
		m.jamb(Vector3(post,y+(1.45 if glazed else .68),depth+.069),
			Vector3(.058,2.59 if glazed else 1.04,.063),STONE if glazed else ZINC,Kit.METAL)
	m.fine_detail = false

# Continuous courses have no exposed rear. Leave thin end caps off
# at secondary LOD, keep the profile above and below eye level.
func _ledge(m: Kit, p: Vector3, size: Vector3, paint: Color, kind := Kit.STONE):
	var x := Vector3.RIGHT*size.x*.5
	var y := Vector3.UP*size.y*.5
	var z := Vector3.BACK*size.z*.5
	m.face(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,paint,kind)
	m.face(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,paint,kind)
	m.face(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,paint,kind)
	m.fine_detail = true
	m.face(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,paint,kind)
	m.face(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,paint,kind)
	m.fine_detail = false

# Three-sided projecting bay with angled cheeks, fanlights and corbels.
func _bay(m: Kit, floors: int, edge: Color):
	var start := m.pose
	m.pose = start.translated_local(Vector3(5.,0.,0.))
	for side in [-1.,1.]:
		m.beam(Vector3(side*.83,2.55,.05),Vector3(side*.83,3.29,1.24),.24,.31,edge,Kit.STONE)
	var corners := [Vector3(-1.45,0,0),Vector3(-.99,0,1.36),Vector3(.99,0,1.36),Vector3(1.45,0,0)]
	for i in 3:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i+1]
		var f := 3.15*floors
		for row in range(1,floors):
			var y := row*3.15
			for part in [[0.,.75,edge,Kit.STONE],[.75,2.41,GLASS,Kit.GLASS],[2.41,3.15,COPPER,Kit.PAINT]]:
				var low: Vector3 = Vector3.UP*(y+part[0])
				var high: Vector3 = Vector3.UP*(y+part[1])
				m.face(a+low,b+low,b+high,a+high,part[2],part[3])
			m.beam(a+Vector3.UP*(y+1.89),b+Vector3.UP*(y+1.89),.082,.082,edge,Kit.STONE)
		m.beam(a+Vector3.UP*f,b+Vector3.UP*f,.21,.24,SNOW,Kit.SNOW)
		m.beam(a+Vector3.UP*3.15,b+Vector3.UP*3.15,.22,.19,ZINC)
		m.jamb(a+Vector3.UP*((f+3.15)*.5),Vector3(.16,f-3.15,.17),edge)
	var up := Vector3.UP*(3.15*floors)
	m.face(corners[0]+up,corners[1]+up,corners[2]+up,corners[3]+up,SNOW,Kit.SNOW)
	up = Vector3.UP*3.15
	m.face(corners[3]+up,corners[2]+up,corners[1]+up,corners[0]+up,ZINC,Kit.METAL)
	m.pose = start

func _escape(m: Kit, h: float):
	for side in [-1.,1.]:
		m.box(Vector3(6.66+side*.38,h*.5+.8,.52),Vector3(.071,h+.6,.074),COPPER,Kit.OXIDE)
	m.fine_detail = true
	for i in floori(h/.38):
		m.box(Vector3(6.66,1.+i*.38,.52),Vector3(.77,.055,.067),ZINC,Kit.METAL)
		if i%6==0:
			for side in [-1.,1.]:
				m.box(Vector3(6.66+side*.38,1.+i*.38,.26),Vector3(.066,.08,.54),ZINC,Kit.METAL)
	m.fine_detail = false

func _condenser(m: Kit, x: float, y: float):
	var old := m.pose
	m.pose = old.translated_local(Vector3(x,y,.26))
	m.box(Vector3.ZERO,Vector3(.91,.61,.43),STONE,Kit.PAINT)
	m.box(Vector3(0,.35,0),Vector3(.98,.09,.46),SNOW,Kit.SNOW)
	m.fine_detail = true
	for i in 12:
		var a := TAU*i/12.
		var b := TAU*(i+1)/12.
		var u := Vector3(cos(a),sin(a),0)
		var v := Vector3(cos(b),sin(b),0)
		var p := Vector3(-.12,0,.221)
		m.face(p+u*.059,p+u*.24,p+v*.24,p+v*.059,ZINC,Kit.METAL)
	for i in 5:
		m.box(Vector3(-.12,(i-2)*.078,.23),Vector3(.42,.017,.017),STONE,Kit.METAL)
	for side in [-1.,1.]:
		m.box(Vector3(side*.31,-.34,.01),Vector3(.076,.08,.49),COPPER,Kit.OXIDE)
		m.beam(Vector3(side*.31,-.62,-.26),Vector3(side*.31,-.36,.16),.044,.05,ZINC)
	m.beam(Vector3(.44,-.19,0),Vector3(.48,-.76,-.24),.04,.04,ZINC)
	m.fine_detail = false
	m.pose = old
