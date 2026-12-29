extends RefCounted
## One real platform. The consist alternates a north and south turnback
## within the 23 spans. Absolute phase is reversible by the Archive clock.
const K = preload("res://native/architecture_mesh.gd")
const Passage = preload("res://native/transport/passage.gd")
const CYCLE := 30.
const DWELL := 6.
const ENTRY := Vector3(-13.25,.82,36.96)
const LANDING := Vector3(-13.25,9.35,36.96)
const GATE := Vector3(-13.25,9.35,26.)
const FLOOR := Vector3(-10.,9.61,26.)
const INK := Color("233643")
const GOLD := Color("db9945")
const PALE := Color("c8d0c6")
const LAMP := Color("d4f7ff")
const RIDING := 2
var doors: Array[MeshInstance3D] = []
var lift: MeshInstance3D
var interior: MeshInstance3D
var panel: Label3D
var audio := preload("res://native/transport/audio.gd").new()
var arrival := 0.
var began := 0.
var origin := Vector3.ZERO
var release := -1.
var returning := false
var last_segment := -9999

static func route(clock: float) -> float:
	var t := fposmod(clock,CYCLE)
	var destination := -215. if fposmod(clock,CYCLE*2.)<CYCLE else 177.
	var progress := clampf((t-DWELL)/(CYCLE-DWELL),0.,1.)
	# sin² is stationary at both the platform and the reversing point.
	return lerpf(14.,destination,.5-.5*cos(TAU*progress))

static func aperture(clock: float) -> float:
	var t := fposmod(clock,CYCLE)
	return smoothstep(.04,.59,minf(t,DWELL-t))

static func _saloon() -> Mesh:
	var m := K.new()
	m.lod_error = .046
	m.box(Vector3(0,-1.391,0),Vector3(3.32,.06,10.35),INK,K.PAINT)
	for s: float in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,PI if s<0. else 0.),Vector3.ZERO)
		m.box(Vector3(.84,1.428,0),Vector3(.18,.062,9.34),LAMP,K.LIGHT)
		m.beam(Vector3(.96,1.01,-4.62),Vector3(.96,1.01,4.62),.045,.045,GOLD)
		for end: float in [-1.,1.]:
			m.taper(Vector3(.96,-1.36,1.2*end),2.39,.032,.026,GOLD,K.METAL)
			m.box(Vector3(1.39,-1.153,end*2.94),Vector3(.51,.38,3.21),INK,K.METAL)
			for j in 5:
				var z: float = end*(1.62+.66*j)
				var tint := Color("42747b") if j!=4 else Color("bf613a")
				# Swept bucket seat, rolled knee return, tilted shoulder and cap.
				var path := [Vector2(1.026,-1.023),Vector2(1.017,-.945),Vector2(1.09,-.876),Vector2(1.48,-.904),Vector2(1.563,-.834),Vector2(1.655,-.29),Vector2(1.72,-.233),Vector2(1.79,-.26)]
				for k in range(1,path.size()):
					var a := Vector3(path[k-1].x,path[k-1].y,z)
					var b := Vector3(path[k].x,path[k].y,z)
					var span := Vector3.BACK*.311
					m.face(a-span,a+span,b+span,b-span,tint,K.PAINT)
				m.fine_detail = true
				m.box(Vector3(1.405,-.98,z),Vector3(.66,.129,.60),INK,K.METAL)
				m.box(Vector3(1.721,-.605,z),Vector3(.128,.633,.601),INK,K.PAINT,Basis(Vector3.BACK,-.157))
				for edge: float in [-1.,1.]:
					m.beam(Vector3(.96,1.,z),Vector3(.96,.74,z+.083*edge),.022,.02,INK)
				m.beam(Vector3(.96,.74,z-.09),Vector3(.96,.74,z+.09),.033,.035,GOLD)
				m.fine_detail = false
	return m.bake()

func install(chapter, coach: Node3D):
	interior = K.place(coach,_saloon(),"ExchangeSaloon",32.)
	interior.material_override = chapter.art.lobby
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color(.22,.39,.42,.27)
	glass.roughness = .089
	glass.metallic = .19
	var panes := K.new()
	for s: float in [-1.,1.]:
		var leaf := K.new()
		leaf.box(Vector3(0,-.873,0),Vector3(.047,1.011,.90),GOLD,K.PAINT)
		leaf.box(Vector3(0,.818,0),Vector3(.047,.241,.90),INK,K.PAINT)
		for edge: float in [-1.,1.]:
			leaf.box(Vector3(0,.158,edge*.415),Vector3(.049,1.16,.068),INK,K.METAL)
		leaf.box(Vector3(-.029,-.62,0),Vector3(.01,.05,.75),LAMP,K.LIGHT)
		var door := K.place(coach,leaf.bake(),"SlidingDoor",140.)
		door.material_override = chapter.art.lobby
		door.position = Vector3(-2.015,0,.45*s)
		doors.append(door)
		var window := K.new()
		window.box(Vector3(0,.17,0),Vector3(.013,1.1,.78),INK)
		K.place(door,window.bake(),"Pane",47.).material_override = glass
		for end: float in [-1.,1.]:
			var u := .9*end if s<0. else 0.
			var v := 4.85*end
			panes.face(Vector3(1.96*s,-.417,u),Vector3(1.96*s,-.417,v),Vector3(1.895*s,.949,v),Vector3(1.895*s,.949,u),INK,K.GLASS)
	K.place(coach,panes.bake(),"Glazing",140.).material_override = glass
	panel = Label3D.new()
	panel.font_size = 48
	panel.pixel_size = .005
	panel.double_sided = true
	panel.position = Vector3(0,.943,-4.65)
	panel.visibility_range_end = 21.
	coach.add_child(panel)
	var m := K.new()
	m.box(Vector3(0,-.09,0),Vector3(2.05,.18,2.43),GOLD,K.METAL)
	for s: float in [-1.,1.]:
		m.taper(Vector3(s*.956,0,.984),1.17,.049,.039,INK,K.METAL)
		m.taper(Vector3(s*.956,0,-.984),1.17,.049,.039,INK,K.METAL)
		m.beam(Vector3(s*.956,1.13,-1.),Vector3(s*.956,1.13,1.),.061,.071,PALE)
	lift = K.place(chapter,m.bake(),"ExchangeLift",55.)
	lift.material_override = chapter.art.lobby
	lift.position = ENTRY-Vector3.UP*.91
	# Keep the access clear of the existing canopy, including the south end cap.
	var guides := K.new()
	for s: float in [-1.,1.]:
		guides.taper(Vector3(s*1.12,0,0),9.91,.085,.085,INK,K.METAL)
		guides.box(Vector3(s*1.12,1.34,0),Vector3(.22,.27,.25),LAMP,K.LIGHT)
	guides.lettering("A   /   EXCHANGE",Vector3(0,2.7,1.28),2.,.19,LAMP)
	guides.box(Vector3(0,2.7,1.245),Vector3(2.28,.42,.06),INK,K.METAL)
	for s: float in [-1.,1.]:
		guides.beam(Vector3(s*1.12,2.7,0),Vector3(s*1.12,2.7,1.23),.044,.055,INK)
	var access := K.place(chapter,guides.bake(),"ExchangeAccess",66.)
	access.material_override = chapter.art.lobby
	access.position = Vector3(ENTRY.x,0,ENTRY.z)
	update(chapter,0.)

func near(chapter) -> bool:
	var at: Vector3 = chapter.city.scene.player.position-chapter.HUB-ENTRY
	return absf(at.x)<.74 and absf(at.z)<1.52 and absf(at.y)<.85

func use(chapter):
	if chapter.direction==RIDING:
		if chapter.clock<arrival and chapter.clock-began>1.8 and release<0.:
			release = chapter.clock
		return
	var player = chapter.city.scene.player
	began = chapter.clock
	arrival = began-fposmod(began,CYCLE)
	if began-arrival>.85: arrival += CYCLE
	origin = player.position-chapter.HUB
	release = -1.
	returning = false
	chapter.direction = RIDING
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)

func caption(clock: float) -> String:
	if release>=0. or returning: return "Биржа · Выход"
	if clock<arrival: return "Монорельс · Биржа через %d с · Действие для отмены"%ceili(arrival-clock)
	return "Монорельс · Обзорная поездка с возвратом на Биржу"

func update(chapter, dt: float):
	var time: float = chapter.clock
	var train: Node3D = chapter.train
	var old_z := train.position.z
	train.position = Vector3(-10,10.1,route(time))
	var opening := aperture(time)
	for door in doors:
		door.position.z = signf(door.position.z)*(.45+opening*.94)
	var segment := floori(time/CYCLE)
	if segment!=last_segment:
		last_segment = segment
		panel.text = "A    БИРЖА   /   "+("СЕВЕР" if segment%2==0 else "ЮГ")
	if dt>0.: audio.carriage(interior,(train.position.z-old_z)/dt,opening)
	if chapter.direction!=RIDING: return
	var player = chapter.city.scene.player
	var elapsed := time-began
	var t := time-arrival
	var back := t-CYCLE
	var floor_at := FLOOR+Vector3.BACK*(train.position.z-14.)
	var p := origin.lerp(ENTRY,smoothstep(0.,.36,elapsed))
	var up := smoothstep(.36,1.8,elapsed)
	if release>=0.:
		up = 1.-smoothstep(0.,1.52,time-release)
		p = ENTRY.lerp(LANDING,up)
	else:
		p = p.lerp(LANDING,up)
		if t>1.8 and elapsed>=1.8:
			p = LANDING.lerp(GATE,smoothstep(1.8+maxf(0.,began-arrival),4.21,t))
			p = p.lerp(floor_at,smoothstep(4.21,5.28,t))
		if back>=0.:
			returning = true
			p = floor_at.lerp(GATE,smoothstep(.64,1.67,back))
			p = p.lerp(LANDING,smoothstep(1.67,4.1,back))
			up = 1.-smoothstep(4.1,5.65,back)
			p = p.lerp(ENTRY,1.-up)
	lift.position.y = lerpf(ENTRY.y,LANDING.y,up)-.91
	player.position = chapter.HUB+p
	if returning and back>=5.65 or release>=0. and time-release>=1.52:
		chapter.direction = 0
		player.set_physics_process(true)
