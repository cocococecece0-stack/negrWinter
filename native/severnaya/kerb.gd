extends RefCounted
## One two-metre stone in the existing 40-instance batch. The transform
## supplies dimensions, including the 170 mm rise and 50 mm end joint.
static func profile() -> ArrayMesh:
	var kit := preload("res://native/architecture_mesh.gd").new()
	var ring := [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.357),
		Vector2(.462,.442),Vector2(.39,.5),Vector2(-.39,.5),
		Vector2(-.462,.442),Vector2(-.5,.357)]
	for i in ring.size():
		var a: Vector2 = ring[i-1]
		var b: Vector2 = ring[i]
		var p := Vector3(a.x,a.y,-.5)
		var q := Vector3(b.x,b.y,-.5)
		kit.face(p,q,q+Vector3.BACK,p+Vector3.BACK,Color.WHITE,0)
	# Chamfer the top edges without pinching the long faces into a point.
	for i in [0,1,2]:
		var a := Vector2(.5,-.5) if i==0 else ring[i+1] as Vector2
		var b: Vector2 = ring[i+2]
		for side in [-.5,.5]:
			kit.face(Vector3(-a.x*side*2.,a.y,side),Vector3(a.x*side*2.,a.y,side),
				Vector3(b.x*side*2.,b.y,side),Vector3(-b.x*side*2.,b.y,side),Color.WHITE,0)
	return kit.bake()

static func surface() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/severnaya/kerb.gdshader")
	var catalog = preload("res://assets/pbr_library/catalog.gd")
	catalog.bind(mat,"slab","slab")
	catalog.bind(mat,"snow","snow")
	return mat
