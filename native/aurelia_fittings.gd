extends RefCounted
## Close-range assemblies, shared for the life of one Aurelia visit.
const Kit = preload("res://native/architecture_mesh.gd")
const Kerb = preload("res://native/aurelia_art/kerb_kit.gd")
const Detail = preload("res://native/aurelia_art/detail.gd")
const INK := Color("182934")
const STEEL := Color("536773")
const COPPER := Color("be7845")
const MILK := Color("ece1c8")
const AMBER := Color("ffd596")
const JADE := Color("187867")
const STOP := Vector3(12.7,0,-27.8)
var cache := {}
var lamp_mesh: Mesh
var bulb := StandardMaterial3D.new()

func _lamp():
	# Retain the original scan and all LODs. Never change a campaign material.
	var src: Node = load("res://assets/streetscape/street_lamp_01/street_lamp_01.gltf").instantiate()
	var model: MeshInstance3D = src if src is MeshInstance3D else src.find_children("*","MeshInstance3D",true,false)[0]
	lamp_mesh = model.mesh.duplicate()
	src.free()
	bulb.albedo_color = MILK
	bulb.emission_enabled = true
	bulb.emission = AMBER
	for i in lamp_mesh.get_surface_count():
		var mat := lamp_mesh.surface_get_material(i)
		if mat is StandardMaterial3D and (mat.resource_name.contains("bulb") or mat.emission_enabled):
			lamp_mesh.surface_set_material(i,bulb)
		elif mat and mat.resource_name.contains("glass"):
			var glass := StandardMaterial3D.new()
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color = Color(.59,.71,.77,.21)
			glass.roughness = .16
			lamp_mesh.surface_set_material(i,glass)

func street(body, manager, district: int, plaza: bool):
	var signals: bool = not manager.chapter.flow.closed(body.position.x-8000.,body.position.z)
	var key := district+(8 if signals else 0)
	if not cache.has(key): cache[key] = _curbs(district,manager.chapter.art.podium.fixtures,signals)
	if district==2:
		# Match each scanned box with the existing shrub batch.
		for side in [-1.,1.]:
			for x in [-.21,.21]:
				var base := Basis(Vector3.UP,side*1.18).scaled_local(Vector3(.49,.66,.316))
				manager.chapter.street.gardens.placements.append(Transform3D(base,Vector3(side*11.+x,.278,34.34*side)))
	Kit.place(body,cache[key],"Boulevard",106.).material_override = manager.chapter.art.curbs
	if not plaza: return
	var slot := 4+district
	if not cache.has(slot): cache[slot] = _shelter(district)
	var shelter := Kit.place(body,cache[slot],"TransitShelter",93.)
	shelter.position = STOP
	shelter.material_override = manager.chapter.art.lobby
	_station(shelter,manager.chapter.street.hardware.metal,district)
	manager._solid(body,STOP+Vector3(.81,1.41,0),Vector3(.16,3.,5.8))
	manager._solid(body,STOP+Vector3(.22,.29,0),Vector3(.89,.75,3.4))
	if not lamp_mesh: _lamp()
	for x in [-1.,1.]:
		var pole := Kit.place(body,lamp_mesh,"PromenadeLamp",53.)
		pole.position = Vector3(x*14.,-.09,13.8)
		pole.rotation.y = PI if x>0. else 0.
		manager._solid(body,pole.position+Vector3.UP*1.5,Vector3(.32,3,.32))

func _curbs(id: int, fixtures, signals: bool) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .09
	if id==2:
		for side in [-1.,1.]:
			var p := Vector3(side*11.,-.091,side*34.34)
			fixtures.append(m,"Planter",p)
			m.box(p+Vector3.UP*.362,Vector3(.83,.036,.32),Color("4a3429"),Kit.PAINT)
	for i in 4:
		var frame := Basis(Vector3.UP,i*PI*.5)
		m.pose = Transform3D(frame,Vector3.ZERO)
		# Keep the zebra and dropped ends of the crossing unobstructed.
		for x in [-1.,1.]:
			m.box(Vector3(x*7.05,-.022,30.8),Vector3(.21,.13,38.4),MILK)
			m.box(Vector3(x*8.04,-.062,11.07),Vector3(1.76,.047,.54),COPPER,Kit.PAINT)
			m.box(Vector3(x*3.5,-.075,30.),Vector3(.097,.009,36.),MILK,Kit.PAINT)
			m.box(Vector3(x*.117,-.074,30.),Vector3(.085,.01,36.),Color("d79b32"),Kit.PAINT)
		if not signals: m.box(Vector3(7.52,1.85,11.52),Vector3(.091,3.86,.091),STEEL,Kit.METAL)
		m.box(Vector3(7.52,3.05,11.52),Vector3(2.63,.49,.105),JADE,Kit.PAINT)
		m.box(Vector3(7.52,3.63,11.53),Vector3(2.41,.43,.105),INK,Kit.PAINT)
		m.fine_detail = true
		Kerb.verge(m,i,id)
		fixtures.append(m,"Cover",Vector3(2.64,-.114,22.57+4.73*((i+id)%4)))
		Detail.ironwork(m,i,id)
		m.lettering(["WALL ST","COPPER ST","GARDEN AV","CAPE AV"][id],Vector3(7.52,3.05,11.59),2.36,.28,MILK,Kit.PAINT)
		m.lettering("ONE WAY",Vector3(7.26,3.63,11.60),1.54,.23,MILK,Kit.PAINT)
		for s in [-1.,1.]:
			m.beam(Vector3(8.18,3.63+s*.12,11.6),Vector3(8.52,3.63,11.6),.055,.04,MILK,Kit.PAINT)
		for j in 2: Kerb.inlet(m,15.3+j*29.)
		for j in 4:
			var at := Vector3(5.65,-.069,16.+j*8.)
			m.box(at,Vector3(2.,.012,.074),MILK,Kit.PAINT)
		m.fine_detail = false
	return m.bake()

func _station(stop: Node3D, metal: Material, district: int):
	var profiles := ["mobile","mobile_far"] if preload("res://native/morozov_visual_profile.gd").mobile() else ["pc","mobile","mobile_far"]
	var start := 0.
	for profile in profiles:
		if not cache.has(profile):
			var scene: Node = load("res://assets/living/stop_"+profile+".glb").instantiate()
			var item := scene as MeshInstance3D
			if not item: item = scene.find_children("*","MeshInstance3D",true,false)[0]
			cache[profile] = item.mesh
			scene.free()
		var end: float = {"pc":13.,"mobile":32.,"mobile_far":93.}[profile]
		var roof := Kit.place(stop,cache[profile],"Canopy",end)
		roof.rotation.y = -PI*.5
		roof.material_override = metal
		roof.visibility_range_end_margin = 0.
		roof.visibility_range_begin = start
		start = end
	if not cache.has("back"):
		var m := Kit.new()
		for x in [-1.4,1.4]:
			var at := Vector3(x,.25,-.834)
			var dx := Vector3.RIGHT*1.354
			var up := Vector3.UP*2.545
			m.face(at-dx,at+dx,at+dx+up,at-dx+up,MILK,Kit.GLASS)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.26,.58,.65,.193)
		glass.roughness = .138
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mesh := m.bake()
		mesh.surface_set_material(0,glass)
		cache["back"] = mesh
	Kit.place(stop,cache["back"],"SafetyGlass",44.).rotation.y = -PI*.5
	var passenger := preload("res://native/aurelia_walker.gd").new()
	passenger.seated = true
	passenger.setup([JADE,COPPER,INK,STEEL][district],district+6,"Office")
	passenger.position = Vector3(.224,.625-.454*passenger.scale.y,-.69)
	passenger.rotation.y = PI*.5
	stop.add_child(passenger)

func _shelter(id: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .13
	m.pose = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3.ZERO)
	for k in 2:
		m.beam(Vector3(-1.5,.165,-.017+.081*k),Vector3(1.5,.165,-.017+.081*k),.046,.053,STEEL)
	for x in [-1.49,1.49]:
		m.beam(Vector3(x,.167,.042),Vector3(x,.281,-.28),.048,.052,STEEL)
	for x in [-1.4,1.4]:
		for k in 11:
			m.jamb(Vector3(x+.21*(k-5),1.102,-.821),Vector3(.107,.044,.011),MILK,Kit.PAINT)
	for i in 4: m.box(Vector3(0,.57,-.53+i*.18),Vector3(3.44,.11,.154),COPPER,Kit.ASH)
	m.box(Vector3(0,2.84,1.1),Vector3(6.,.54,.12),JADE,Kit.PAINT)
	m.box(Vector3(0,2.92,.3),Vector3(4.65,.06,.21),AMBER,Kit.LIGHT)
	m.fine_detail = true
	m.lettering(["A1   EXCHANGE","C2   COPPER","G3   VIADUCT","P4   GLASS POINT"][id],Vector3(0,2.84,1.17),5.43,.36,MILK)
	m.box(Vector3(1.48,1.79,-.77),Vector3(1.85,1.36,.05),MILK,Kit.PAINT)
	m.lettering(["EXCHANGE","COPPER","VIADUCT","GLASS POINT"][id],Vector3(1.461,2.302,-.713),1.53,.16,INK,Kit.PAINT)
	for k in 4:
		var y := 1.295+.236*k
		m.box(Vector3(1.4,y,-.73),Vector3(1.51,.052,.025),JADE if k%2 else COPPER,Kit.PAINT)
		for j in 5:
			var point := Vector3(.86+j*.29,y,-.7)
			m.taper(point,.059,.047,.047,INK,Kit.METAL,8)
			m.box(point+Vector3(0,.068,.018),Vector3(.041,.025,.016),AMBER if k==id else MILK,Kit.PAINT)
	return m.bake()

func interior(room, area: int, back: float, width: float):
	var m := Kit.new()
	m.lod_error = .07
	Detail.soffit(m,width,back,area)
	for side in [-1.,1.]:
		# Indirect ceiling coffers and inlaid wall courses above the counters.
		m.box(Vector3(side*2.1,4.44,1.),Vector3(.115,.15,back*1.48),COPPER,Kit.METAL)
		if side>0.:
			for h in [1.25,4.04]:
				m.box(Vector3(0,h,back-.25),Vector3(9.25,.075,.14),COPPER,Kit.METAL)
		if area==1:
			var x: float = side*(width-1.34)
			m.box(Vector3(x,1.69,2.55),Vector3(1.25,1.04,1.68),STEEL,Kit.METAL)
			m.box(Vector3(x-side*.64,1.69,2.55),Vector3(.1,.73,1.46),INK,Kit.GLASS)
			for j in 3:
				var at := Vector3(x-side*.73,1.3,2.1+j*.45)
				m.box(at+Vector3.UP*.53,Vector3(.23,.13,.19),COPPER,Kit.METAL)
				m.taper(at,.19,.087,.112,MILK,Kit.PAINT,10)
			for j in 3:
				var pos := Vector3(side*4.45,3.5,-2.8+3.25*j)
				m.box(pos+Vector3.UP*.57,Vector3(.026,1.25,.026),INK,Kit.METAL)
				m.taper(pos-Vector3.UP*.32,.35,.39,.12,COPPER,Kit.METAL,12)
				m.box(pos-Vector3.UP*.32,Vector3(.57,.04,.57),MILK,Kit.PAINT)
		if area==0:
			for j in 4:
				var pos := Vector3(side*4.42,.816,-1.66+j*.84)
				m.box(pos,Vector3(.65,.055,.46),MILK,Kit.PAINT,Basis(Vector3.UP,j*.12))
				m.box(pos+Vector3.UP*.032,Vector3(.66,.016,.47),JADE,Kit.CLOTH,Basis(Vector3.UP,j*.12))
		if area==2:
			for j in 9:
				var x: float = side*(2.9+.62*j)
				m.box(Vector3(x,4.42,1),Vector3(.09,.13,back*1.6),JADE,Kit.METAL)
		if area==3:
			for k in 7:
				var z := k*1.08-2.7
				m.box(Vector3(side*5.43,1.07,z),Vector3(1.25,.09,.76),INK,Kit.METAL)
				for j in 4: m.box(Vector3(side*5.4,1.14,z-.25+j*.16),Vector3(.65,.06,.09),STEEL,Kit.PAINT)
	Kit.place(room,m.bake(),"RoomJoinery",36.).material_override = room.city.chapter.art.indoor

func gallery(room, width: float, material: ShaderMaterial):
	if not cache.has(12):
		var m := Kit.new()
		m.lod_error = .1
		for j in 3:
			var center := Vector3((j-1)*4.,2.51,0.)
			m.box(center,Vector3(2.82,2.04,.08),COPPER,Kit.METAL)
			m.box(center+Vector3.BACK*.06,Vector3(2.63,1.87,.07),INK,Kit.PAINT)
			for k in 9:
				var h := .21+.18*posmod(k*7+j*5,8)
				m.box(center+Vector3(k*.25-1.,h*.5-.81,.16),Vector3(.218,h,.15),JADE if k%2 else MILK,Kit.METAL)
		for y in [1.31,3.69]:
			m.jamb(Vector3(0,y,.104),Vector3(12.9,.068,.259),INK,Kit.METAL)
			for k in 21:
				m.jamb(Vector3(k*.621-6.21,y,.237),Vector3(.417,.058,.045),COPPER,Kit.METAL)
		for k in 45:
			m.jamb(Vector3(k*.28-6.16,4.12,-.064),Vector3(.132,.765,.154),COPPER,Kit.ASH)
		cache[12] = m.bake()
	for side in [-1.,1.]:
		var node := Kit.place(room,cache[12],"GalleryRelief",32.)
		node.material_override = material
		node.position.x = side*(width*.5-.45)
		node.rotation.y = -side*PI*.5
