extends RefCounted
## Each case has local +Z towards its observer. State comes from the live
## carrier or its absolute reversible phase. No independent animation clock.
const ROOT := "res://assets/transport/road/v3/voyage/"
const Passage = preload("passage.gd")
var housing: MeshInstance3D
var indicator: MeshInstance3D
var lettering: Label3D
var caption := ""
var last_phase := -1
var platform_display: Label3D

func release():
	if is_instance_valid(platform_display): platform_display.show()
	platform_display = null

func _replace(label: Label3D):
	if is_instance_valid(label) and label.visible:
		platform_display = label
		label.hide()

static func read(tier: String, label: String, moving := "") -> Array[Mesh]:
	var scene: Node = load(ROOT+tier+".glb").instantiate()
	var result: Array[Mesh] = []
	for key in [label,moving]:
		if key.is_empty(): continue
		var part := scene.find_child(key,false,false) as MeshInstance3D
		result.append(part.mesh)
	scene.free()
	return result

func mount(parent: MeshInstance3D, mobile: bool, ticket: Dictionary, subject, city):
	var route: String = ticket.route
	var dial := route in ["tower","ferry"]
	var pieces := read("mobile" if mobile else "pc","Case_"+route,"Index" if dial else "Runner")
	housing = MeshInstance3D.new()
	indicator = MeshInstance3D.new()
	parent.add_child(housing)
	housing.add_child(indicator)
	for part in [housing,indicator]:
		part.mesh = pieces[0 if part==housing else 1]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = parent.material_override
	match route:
		"tower":
			housing.position = Vector3(-.63,2.406,-1.475)
		"ferry":
			# Telegraph bracket on the forward starboard post, clear of the gangway.
			housing.position = Vector3(.86*ticket.b,1.116,-1.865*ticket.b)
			if ticket.b<0: housing.rotation.y = PI
		"relay_bus":
			housing.position = Vector3(0.,2.255,2.774)
			housing.rotation.y = PI
			caption = str(city.NAMES[ticket.b]).to_upper()
		"express":
			_replace(subject.display)
			var outbound: bool = ticket.b>ticket.a
			housing.position = Vector3(0.,2.414,3.55 if outbound else -3.55)
			if outbound: housing.rotation.y = PI
			caption = str(subject.TITLES[ticket.b]).to_upper()
		"exchange":
			_replace(subject.exchange.panel)
			housing.position = Vector3(0.,1.,-3.85)
			caption = "БИРЖА  /  СЕВЕР" if fposmod(subject.exchange.arrival,60.)<30. else "БИРЖА  /  ЮГ"
	if not dial:
		lettering = Label3D.new()
		lettering.font_size = 52
		lettering.pixel_size = minf(.00212,1.39/(52.*maxi(1,caption.length())))
		lettering.outline_size = 5
		lettering.modulate = Color("ffdc99")
		lettering.position = Vector3(0.,.022,.006)
		lettering.text = caption
		housing.add_child(lettering)

func update(ticket: Dictionary, subject, blocked: bool):
	var t: float = ticket.t
	var x := 0.
	var door := false
	match ticket.route:
		"tower":
			var height: float = subject.lift.position.y
			indicator.rotation.z = lerpf(2.16,-2.16,clampf(height/subject.UP,0.,1.))
			return
		"ferry":
			# Engine order dial idles while the gangplank is extended.
			var edge := minf(t,Passage.CROSSING-t)
			indicator.rotation.z = lerpf(1.91,-1.91,smoothstep(Passage.CAST_OFF,1.73,edge))
			return
		"relay_bus":
			x = t/subject.TOTAL
			door = subject.aperture>.45
		"express":
			x = lerpf(ticket.a*.5,ticket.b*.5,Passage.travel(t,Passage.EXPRESS,Passage.LOCK))
			door = Passage.gates(t)>.5
		"exchange":
			x = clampf((t-ticket.arrival)/subject.exchange.CYCLE,0.,1.)
			door = subject.exchange.aperture(t)>.45
	indicator.position = Vector3(lerpf(-.4,.4,x),-.031,.013)
	var phase := 2 if blocked else int(door)
	if phase!=last_phase:
		last_phase = phase
		lettering.text = "ВЫХОД ЗАНЯТ" if blocked else ("←   ВЫХОД" if door else caption)
