extends SceneTree
const SRC="res://assets/scans/coast_rocks_03.glb"

func _initialize():
	var file:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.READ)
	var sha:=file.get_buffer(32).hex_encode()
	assert(sha==FileAccess.get_sha256(SRC))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	while file.get_position()<file.get_length():
		var p:=Vector3(file.get_float(),file.get_float(),file.get_float())
		var n:=Vector3(file.get_float(),file.get_float(),file.get_float())
		assert(p.is_finite() and n.is_normalized())
		st.set_normal(n)
		st.set_uv(Vector2(file.get_float(),file.get_float()))
		st.add_vertex(p)
	st.index()
	st.generate_tangents()
	var mesh:=st.commit()
	var obj:Node=load(SRC).instantiate()
	var scan:Mesh=obj.find_children("*","MeshInstance3D",true,false)[0].mesh
	assert((mesh.get_aabb().position-scan.get_aabb().position).length()<.02)
	assert((mesh.get_aabb().size-scan.get_aabb().size).length()<.02)
	var data:=mesh.surface_get_arrays(0)
	for t:float in data[Mesh.ARRAY_TANGENT]: assert(is_finite(t))
	mesh.set_meta("scan_sha256",sha)
	assert(ResourceSaver.save(mesh,"res://native/country/foreland.res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("RIM_BAKE ",scan.surface_get_array_index_len(0)/3," -> ",mesh.surface_get_array_index_len(0)/3," ",mesh.get_aabb())
	obj.free()
	quit()
