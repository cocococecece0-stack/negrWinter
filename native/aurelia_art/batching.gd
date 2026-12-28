extends RefCounted
## Retain one transform per visible service unit and span. Whole-city
## MultiMesh bounds alone would submit every roof and all 23 piers.
var groups: Array[MultiMesh] = []
var ring := [[],[]]
var previous := [[],[],[],[]]
var guideway: MultiMesh
var track_mask := -1
var origin: Vector3

func setup(chapter: Node3D, kit):
	origin = chapter.global_position
	for i in 4:
		var group := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var model := "Chiller_low" if i%2==0 else "Cistern_low"
		mm.mesh = kit.parts[model] if i<2 else kit.skyline(i==3)
		mm.instance_count = 100 if i<2 else 100+56*4
		mm.visible_instance_count = 0
		groups.append(mm)
		group.multimesh = mm
		group.name = "PlantLOD%d"%i
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chapter.add_child(group)

func rails(planes: Array[Plane], test: Callable):
	var bits := 0
	for i in 23:
		var p := origin+Vector3(-10,4.2,20*i-220)
		if not test.call(planes,p,Vector3(2.34,4.4,10.01)): bits |= 1<<i
	if bits==track_mask: return
	track_mask = bits
	var count := 0
	for i in 23:
		if bits & (1<<i):
			guideway.set_instance_transform(count,Transform3D(Basis.IDENTITY,Vector3(-10,0,i*20-220)))
			count += 1
	guideway.visible_instance_count = count

func update(planes: Array[Plane], eye: Vector3, plants: Dictionary, test: Callable, sealed: bool):
	if guideway: rails(planes,test)
	var lists := [[],[],[],[]]
	for plant in plants:
		if not plant.visible or sealed: continue
		var top: Vector3 = plant.global_position
		var center := top+Vector3.UP*float(plant.get_meta("height"))
		var d := center.distance_squared_to(eye)
		var close := d<54.*54.
		var unit: MeshInstance3D = plant.get_child(0)
		if unit.visible!=close: unit.visible = close
		if close or d>323.*323.: continue
		if test.call(planes,center,Vector3(3.58,5.1,3.58)): continue
		var group: int = plant.get_meta("type")
		if d>139.*139.: group+=2
		var placement: Transform3D = plant.global_transform
		placement.origin -= origin
		lists[group].append(placement)
	# Same two skyline meshes on either side of the streaming boundary.
	if not sealed:
		for i in 2: lists[i+2].append_array(ring[i])
	for i in 4:
		if lists[i]==previous[i]: continue
		previous[i] = lists[i]
		var mm := groups[i]
		for j in lists[i].size():
			mm.set_instance_transform(j,lists[i][j])
		mm.visible_instance_count = lists[i].size()
