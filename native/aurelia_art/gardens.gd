extends RefCounted
## Tilted sprigs use individual quadrants from the Woodland branch sheet.
## Repeat a shared cluster instead of replicating complete trees in a hedge.
var shrub := ArrayMesh.new()
var edge: Array[Vector3] = []
var placements: Array[Transform3D] = []
func _init():
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://native/aurelia_canopy.gdshader")
	leaves.set_shader_parameter("foliage",load("res://assets/environment/broadleaf_foliage.png"))
	leaves.set_shader_parameter("small_plant",true)
	var cards := SurfaceTool.new()
	cards.begin(Mesh.PRIMITIVE_TRIANGLES)
	cards.set_material(leaves)
	for k in 39:
		var theta := k*2.39996
		var radial := Vector3(sin(theta),0,cos(theta))
		var radius := sqrt((k+.5)/39.)
		var tip := (.31+.21*sin(k*4.21))*.32
		var stem := Vector3.UP*(.69-.48*radius*radius+tip)+radial*radius*.622
		var dir := stem.normalized()
		var across := radial.cross(Vector3.UP)*(.154+.049*sin(k*1.37))
		var n := (radial+Vector3.UP*(1.28-radius)).normalized()
		var light := .75+.18*sin(k*2.19)+.06*(1.-radius)
		for index in [0,1,2,0,2,3]:
			var uv: Vector2 = [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN][index]
			cards.set_color(Color(light,light,light))
			cards.set_normal(n)
			cards.set_uv(Vector2((k%4+uv.x)*.25,uv.y))
			cards.add_vertex(stem*(1.-.92*uv.y)+across*(2.*uv.x-1.)+dir*.019)
	cards.index()
	cards.commit(shrub)

func bed(center: Vector3):
	for j in 12:
		edge.append(center+Vector3((j-5.5)*1.47,.49,.72 if j%2 else -.72))
	for k in 16:
		var p := center+Vector3((k-7.5)*1.068,.487,.218*sin(1.67*k))
		var b := Basis(Vector3.UP,k*1.738).scaled_local(Vector3(1.18,1.06+.24*cos(k*2.1),1.17))
		placements.append(Transform3D(b,p))

func balcony(frame: Transform3D, variant: int):
	for face in 2:
		var b := Basis(Vector3.UP,face*PI*.5)
		for k in 3:
			var y := 10.152+3.15*((k+variant+face)%2)
			for j in 5:
				var p := Vector3((k-1)*5.65+j*.83-1.66,y,10.76)
				var basis := Basis(Vector3.UP,j*2.13).scaled_local(Vector3(.88,.86+.13*sin(k+j),.92))
				placements.append(frame*Transform3D(b*basis,b*p))

func finish(tile: Node3D):
	if not edge.is_empty():
		preload("res://native/vegetation/sedge.gd").batch(tile,1,edge,38.)
		edge.clear()
	if placements.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shrub
	mm.instance_count = placements.size()
	for i in placements.size(): mm.set_instance_transform(i,placements[i])
	placements.clear()
	var node := MultiMeshInstance3D.new()
	node.name = "Verandas"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 111.
	node.visibility_range_end_margin = 6.
	tile.add_child(node)
