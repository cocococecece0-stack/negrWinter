extends Node3D
## Two glazed mugs and a child's hand-drawn house on the actual flat01 table.
## One streamed node, shared geometry, no extra physics/texture dependency.
var cup:MeshInstance3D
var guest:MeshInstance3D
var art:MeshInstance3D
func cup_mesh()->ArrayMesh:
	var rings:=[[.030,0.],[.034,.003],[.036,.012],[.043,.082],[.043,.086],[.041,.088],[.038,.083],[.032,.011],[.001,.01]]
	var b:=SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.set_smooth_group(0)
	for j in rings.size()-1:
		for i in 32:
			for uv in [Vector2i(0,0),Vector2i(1,1),Vector2i(0,1),Vector2i(0,0),Vector2i(1,0),Vector2i(1,1)]:
				var t:float=TAU*(i+uv.x)/32.
				var p:Array=rings[j+uv.y]
				b.add_vertex(Vector3(cos(t)*p[0],p[1],sin(t)*p[0]))
	for j in 18:
		for i in 8:
			for uv in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var a:float=-PI*.60+PI*1.20*(j+uv.x)/18.
				var theta:float=TAU*(i+uv.y)/8.
				b.add_vertex(Vector3(.041+.023*cos(a),.045+.032*sin(a),0.)+.0045*(Vector3(cos(a),sin(a),0)*cos(theta)+Vector3.BACK*sin(theta)))
	b.generate_normals()
	b.index()
	return b.commit()
func setup(fixture):
	name="KitchenMemories"
	fixture.add_child(self)
	position=Vector3(-.51,.853,.24)
	var mesh:=cup_mesh()
	cup=MeshInstance3D.new()
	cup.name="Teacup"
	cup.mesh=mesh
	var glaze:=StandardMaterial3D.new()
	glaze.albedo_color=Color("b6c8c0")
	glaze.roughness=.34
	glaze.cull_mode=BaseMaterial3D.CULL_DISABLED
	cup.material_override=glaze
	cup.rotation.y=-.7
	add_child(cup)
	guest=MeshInstance3D.new()
	guest.name="SecondCup"
	guest.mesh=mesh
	var honey:=glaze.duplicate() as StandardMaterial3D
	honey.albedo_color=Color("dcc18f")
	guest.material_override=honey
	guest.position=Vector3(.16,0,-.045)
	guest.rotation.y=2.4
	add_child(guest)
	# Tiny original postcard rasterised once, not packaged as a large photo.
	var image:=Image.create_empty(100,70,false,Image.FORMAT_RGB8)
	image.fill(Color("e7dcc6"))
	var lines:=[[[6,58],[91,56],"9fae93"],[[24,54],[25,32],"94694c"],[[24,54],[66,55],"94694c"],[[66,55],[65,32],"94694c"],[[21,33],[45,17],"aa6d58"],[[45,17],[69,33],"aa6d58"],[[21,33],[68,33],"aa6d58"],[[31,40],[38,41],"dd9e53"],[[31,45],[38,44],"dd9e53"],[[53,41],[59,40],"dd9e53"],[[53,45],[59,45],"dd9e53"],[[76,45],[78,58],"698897"],[[72,49],[83,48],"698897"],[[77,58],[72,62],"698897"],[[78,58],[83,62],"698897"]]
	for l in lines:
		var a:=Vector2i(l[0][0],l[0][1])
		var z:=Vector2i(l[1][0],l[1][1])
		var n:=maxi(absi(z.x-a.x),absi(z.y-a.y))
		for i in n+1:
			var v:=Vector2i(Vector2(a).lerp(Vector2(z),float(i)/maxi(1,n)).round())
			image.fill_rect(Rect2i(v,Vector2i(2,2)),Color(l[2]))
	image.generate_mipmaps()
	var paper:=StandardMaterial3D.new()
	paper.albedo_texture=ImageTexture.create_from_image(image)
	paper.roughness=.95
	paper.cull_mode=BaseMaterial3D.CULL_DISABLED
	var quad:=QuadMesh.new()
	quad.size=Vector2(.14,.10)
	art=MeshInstance3D.new()
	art.name="FamilyDrawing"
	art.mesh=quad
	art.material_override=paper
	# A flat postcard at +2 mm disappeared inside the existing desk's raised
	# blotter. Stand it as a real folded card; do not disable depth testing.
	art.rotation=Vector3(-.32,.09,0)
	art.position=Vector3(.113,.057,.083)
	add_child(art)
	var reverse:=MeshInstance3D.new()
	reverse.name="Fold"
	reverse.mesh=quad
	var stock:=StandardMaterial3D.new()
	stock.albedo_color=Color("ded0b4")
	stock.roughness=.95
	stock.cull_mode=BaseMaterial3D.CULL_DISABLED
	reverse.material_override=stock
	reverse.rotation.x=.64
	reverse.position=Vector3(0,.05*(1.-cos(.64)),-.05*sin(.64))
	art.add_child(reverse)
	guest.hide()
	art.hide()
func aimed(ray:RayCast3D)->bool:
	var s:=ray.global_position
	var d:=cup.global_position+Vector3.UP*.044-s
	var dir:=-ray.global_basis.z
	var t:=dir.dot(d)
	if t<.16 or t>2.0 or (d-dir*t).length_squared()>.009: return false
	ray.force_raycast_update()
	return not ray.is_colliding() or s.distance_to(ray.get_collision_point())>=t-.085
