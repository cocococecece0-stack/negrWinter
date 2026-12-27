extends RefCounted
## The shelter has its own coordinate frame: Z faces the carriageway, X runs
## along the curb. The original ticket console and approach from +world Z stay free.
const Kit = preload("res://native/architecture_mesh.gd")
const SNOW = Color("e3ebf4")
const IRON = Color("374953")
const LAMP = Color("ffcd84")
const SLAT = Color("946148")
const TRIM = Color("bfc2b5")
const BLUE = Color("214c66")

static func station(body: Node3D, origin: Vector3, district: int, enamel: Color):
	var m := Kit.new()
	m.lod_error = .104
	var side := signf(origin.x)
	var back := -2.55*side
	m.box(Vector3(0,3.67,0),Vector3(6.82,.32,6.79),SNOW,Kit.SNOW)
	m.box(Vector3(0,3.39,3.35),Vector3(6.78,.43,.24),enamel,Kit.PAINT)
	m.box(Vector3(0,3.16,3.4),Vector3(6.6,.066,.15),IRON,Kit.METAL)
	m.box(Vector3(0,3.12,2.18),Vector3(4.82,.083,.19),LAMP,Kit.LIGHT)
	for sign_x in [-1.,1.]:
		var x: float = sign_x*3.05
		m.taper(Vector3(x,-.1,2.86),3.38,.101,.086,IRON,Kit.METAL)
		m.taper(Vector3(x,-.12,2.86),.39,.19,.148,enamel,Kit.PAINT)
		m.beam(Vector3(x,2.34,2.86),Vector3(x-sign_x*.94,3.26,2.86),.105,.14,IRON)
		m.box(Vector3(sign_x*2.81,1.51,-2.63),Vector3(.16,3.47,.18),IRON,Kit.METAL)
	# Timetable on the inside of the closed wing.
	var save := m.pose
	m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(back-side*.25,0,.59))
	m.box(Vector3(0,1.85,0),Vector3(1.77,1.86,.14),IRON,Kit.METAL)
	m.box(Vector3(0,1.83,.081),Vector3(1.64,1.71,.048),TRIM,Kit.PAINT)
	m.box(Vector3(0,2.46,.12),Vector3(1.64,.42,.07),BLUE,Kit.PAINT)
	m.lettering("М "+str(10+district),Vector3(0,2.46,.162),1.25,.31,SNOW)
	m.fine_detail = true
	for j in 5:
		var y := 1.17+j*.22
		m.box(Vector3(-.61,y,.112),Vector3(.16,.14,.02),SLAT if j%2 else BLUE)
		for k in 4:
			m.box(Vector3(-.31+k*.284,y,.112),Vector3(.23,.042,.02),IRON)
	m.fine_detail = false
	# Painted timber waiting seat, end plates and individual snow caps.
	m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(back-side*.23,0,-1.44))
	_seat(m,1.85)
	m.pose = save
	for j in 6:
		m.box(Vector3(-2.75+j*1.1,3.28,.17),Vector3(.071,.14,6.03),IRON,Kit.METAL)
	# Edge ribs, rolled canopy and snow tongue. Closed profile, no alpha.
	for j in 5:
		var a := j*.24
		var b := a+.24
		var p := Vector3(-3.41,3.83+.54*(cos(a)-1.),3.3+.66*sin(a))
		var q := Vector3(-3.41,3.83+.54*(cos(b)-1.),3.3+.66*sin(b))
		var span := Vector3.RIGHT*6.82
		m.face(p,q,q+span,p+span,SNOW,Kit.SNOW)
	m.box(Vector3(0,3.5,3.62),Vector3(6.82,.15,.56),IRON,Kit.METAL)
	var node := Kit.place(body,m.bake(),"WaitingRoom",78.)
	node.transform = Transform3D(Basis(Vector3.UP,-side*PI*.5),origin)

static func _seat(m: Kit, length_m: float):
	for s in [-1.,1.]:
		var x: float = s*length_m*.39
		m.box(Vector3(x,.19,.47),Vector3(.082,.59,.48),IRON,Kit.METAL)
		m.beam(Vector3(x,.29,.24),Vector3(x,1.02,.132),.067,.065,IRON)
		m.beam(Vector3(x,.44,.63),Vector3(x,.69,.57),.061,.058,IRON)
		m.box(Vector3(x,.69,.39),Vector3(.08,.055,.47),IRON,Kit.METAL)
	for i in 4:
		m.box(Vector3(0,.46,.26+i*.13),Vector3(length_m,.075,.115),SLAT,Kit.PAINT)
		if i<3: m.box(Vector3(0,.64+i*.14,.233-i*.019),Vector3(length_m,.118,.065),SLAT,Kit.PAINT)
	m.box(Vector3(0,1.,.167),Vector3(length_m,.08,.15),SNOW,Kit.SNOW)
	m.box(Vector3(-length_m*.21,.525,.325),Vector3(length_m*.49,.067,.28),SNOW,Kit.SNOW)

static func yard(parent: Node3D):
	# Short garden runs along the snowbank. Breaks align with the side
	# entrances, tram approach and the centre of the playable courtyard.
	var m := Kit.new()
	m.lod_error = .12
	for side in [-1.,1.]:
		var turn := Basis(Vector3.UP,-side*PI*.5)
		for bay in [-1.,1.]:
			m.pose = Transform3D(turn,Vector3(9.34*side,0,13.2*bay))
			_seat(m,2.16)
			for s in [-1.,1.]:
				for j in 3:
					var x: float = s*(1.34+j*1.31)
					m.box(Vector3(x,.46,0),Vector3(.092,1.08,.098),IRON,Kit.OXIDE)
					m.taper(Vector3(x,1.,0),.136,.107,.03,SNOW,Kit.SNOW,6)
					if j==2: continue
					var cx: float = x+s*.655
					for y in [.29,.9]:
						m.box(Vector3(cx,y,0),Vector3(1.3,.071,.067),IRON,Kit.METAL)
					m.box(Vector3(cx,.96,0),Vector3(1.32,.054,.091),SNOW,Kit.SNOW)
					m.fine_detail = true
					for sign_x in [-1.,1.]:
						m.beam(Vector3(cx,.31,0),Vector3(cx+.54*sign_x,.9,0),.044,.053,IRON)
					m.fine_detail = false
	Kit.place(parent,m.bake(),"SnowGardens",56.)

static func window(m: Kit, repair: bool):
	# Recessed stock behind a raised transom. No sheet of transparent glass.
	for s in [-1.,1.]:
		var x: float = 2.12*s
		for side in [-1.,1.]:
			m.jamb(Vector3(x+side*.93,1.56,.25),Vector3(.085,1.57,.37),IRON,Kit.METAL)
		m.box(Vector3(x,.81,.29),Vector3(2.1,.15,.52),IRON,Kit.METAL)
		m.box(Vector3(x,.92,.44),Vector3(2.12,.09,.26),SNOW,Kit.SNOW)
		m.box(Vector3(x,2.41,.42),Vector3(2.23,.09,.84),SLAT,Kit.PAINT,Basis(Vector3.RIGHT,.19))
		m.box(Vector3(x,2.47,.42),Vector3(2.28,.11,.86),SNOW,Kit.SNOW,Basis(Vector3.RIGHT,.19))
		m.box(Vector3(x,2.29,.78),Vector3(2.23,.17,.071),SLAT,Kit.PAINT)
		m.fine_detail = true
		for j in 4:
			var p: float = x-.64+j*.41
			if repair:
				m.box(Vector3(p,1.95,.22),Vector3(.081,.37,.09),SLAT,Kit.PAINT)
				m.box(Vector3(p,2.13,.22),Vector3(.25,.093,.12),IRON,Kit.METAL)
			else:
				m.taper(Vector3(p,1.73,.24),.27,.089,.082,BLUE if j%2 else SLAT,Kit.PAINT)
				m.taper(Vector3(p,2.,.24),.084,.083,.036,TRIM)
				m.box(Vector3(p,2.112,.24),Vector3(.083,.066,.085),LAMP)
			m.box(Vector3(p,1.52,.357),Vector3(.19,.085,.022),TRIM)
		m.fine_detail = false

# One CC0 scan per relay, released with the station tile. Normalise the
# imported origin from bounds instead of assuming the author pivot is at grade.
static func roadside(body: StaticBody3D, origin: Vector3, district: int, manager):
	var id := "metal_trash_can" if district in [0,1,4,5] else "fire_hydrant"
	var source: Node = load("res://assets/scans/%s.glb" % id).instantiate()
	var part: MeshInstance3D = source.find_children("*","MeshInstance3D",true,false)[0]
	var mesh := part.mesh
	source.free()
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = load("res://assets/%s_diff_1k.jpg" % id)
	finish.normal_enabled = true
	finish.normal_texture = load("res://assets/%s_nor_gl_1k.jpg" % id)
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.roughness = .66
	finish.metallic = .23
	var model := Kit.place(body,mesh,"StationStreetScan",46.)
	model.material_override = finish
	var bounds := mesh.get_aabb()
	var scale_factor := (.89 if id=="metal_trash_can" else .76)/bounds.size.y
	var base := Vector3(signf(origin.x)*9.24,-.09,origin.z-4.19)
	var frame := Basis(Vector3.UP,signf(origin.x)*PI*.5).scaled(Vector3.ONE*scale_factor)
	var foot := bounds.get_center()-Vector3.UP*bounds.size.y*.5
	model.transform = Transform3D(frame,base-frame*foot)
	var size := bounds.size*scale_factor
	manager._solid(body,base+Vector3.UP*size.y*.5,Vector3(size.z,size.y,size.x))
