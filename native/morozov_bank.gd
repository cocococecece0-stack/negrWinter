extends MultiMeshInstance3D
## The camera sees at most one unshadowed batch of 10 m plough cuts. Only
## refresh after walking 2 m or turning. No physics object or per-tile node.
const RADIUS := 35.0 # 26 m fade + 5 m half length + 2 m movement + margin
const LIMIT := 40
var last_eye := Vector3.INF
var last_look := Vector3.ZERO

func _init(paving: ShaderMaterial):
	name = "MorozovSnowBanks"
	var model: Node3D = load("res://assets/ground/plough.glb").instantiate()
	var surface: MeshInstance3D = model.get_child(0)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = surface.mesh
	model.free()
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/morozov_bank.gdshader")
	for key in ["ground_ch","ground_xyar","snow","snow_n"]:
		mat.set_shader_parameter(key,paving.get_shader_parameter(key))
	preload("res://assets/pbr_library/catalog.gd").bind(mat,"frozen","ice")
	material_override = mat

func _process(_delta: float):
	var camera := get_viewport().get_camera_3d()
	if camera==null: return
	var eye := camera.global_position
	var look := -camera.global_transform.basis.z
	if eye.distance_squared_to(last_eye)<4. and last_look.dot(look)>.985: return
	last_eye = eye
	last_look = look
	var cuts := placements(get_parent(),eye,look)
	assert(cuts.size()<=LIMIT)
	for i in cuts.size(): multimesh.set_instance_transform(i,cuts[i])
	multimesh.visible_instance_count = cuts.size()

static func placements(city, eye: Vector3, look: Vector3) -> Array[Transform3D]:
	var cuts: Array[Transform3D] = []
	var cell := Vector2i(roundi(eye.x/100.),roundi(eye.z/100.))
	for dx in range(-1,2):
		for dz in range(-1,2):
			var key := cell+Vector2i(dx,dz)
			var origin := Vector3(key.x*100.,0.,key.y*100.)
			if absf(eye.x-origin.x)>81. or absf(eye.z-origin.z)>81.: continue
			var id: int = city.region(origin)
			if id>=8: continue
			for side in [-1,1]:
				for lateral in [false,true]:
					for station in [-45,-35,-25,-15,15,25,35,45]:
						# Preserve the starting walk, sculpted M10, zebra and bus bays.
						if key==Vector2i.ZERO and absi(station)<21: continue
						if not lateral:
							var z := origin.z+float(station)
							if key.x==0 and z>20. and z<127.: continue
							if key==city.CENTERS[id] and (station==15 or
									(side*city.STOPS[id].x>0 and absf(station-city.STOPS[id].z)<7.)): continue
						var at := origin+(Vector3(station,-.091,7.09*side) if lateral else Vector3(7.09*side,-.091,station))
						if at.distance_squared_to(eye)>RADIUS*RADIUS or (at-eye).dot(look)<-14.: continue
						var forward := Vector3(0,0,side) if lateral else Vector3(side,0,0)
						var basis := Basis(forward,Vector3.UP,forward.cross(Vector3.UP))
						var index := posmod(key.x*13+key.y*23+station*side+id*7,17)
						var exposure := posmod(hash(Vector3i(key.x,station+side*7,key.y+int(lateral))),23)
						var h := (.56+.033*exposure)*(.59 if id==7 else 1.13 if id in [0,4] else .94)
						basis = basis.scaled_local(Vector3(.83+.016*index,h,.91+.005*index))
						cuts.append(Transform3D(basis,at))
	return cuts
