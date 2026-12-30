extends SceneTree
func _initialize():
	var data:=Resource.new()
	data.set_meta("heights",FileAccess.get_file_as_bytes("res://tools/country/height.tmp"))
	data.set_meta("habitat",FileAccess.get_file_as_bytes("res://tools/country/ecology.tmp"))
	data.set_meta("water",patches())
	data.set_meta("depth",FileAccess.get_file_as_bytes("res://tools/country/seabed.tmp"))
	assert(data.get_meta("depth").size()==2401*2401)
	assert(data.get_meta("habitat").size()==1201*1201*4)
	data.set_meta("network",JSON.parse_string(FileAccess.get_file_as_string("res://tools/country/network.tmp")))
	assert(data.get_meta("heights").size()==2401*2401*2)
	assert(ResourceSaver.save(data,"res://native/country/basin.res",ResourceSaver.FLAG_COMPRESS)==OK)
	quit()

func patches() -> ArrayMesh:
	var wet:=FileAccess.get_file_as_bytes("res://tools/country/water.tmp")
	assert(wet.size()==240*240)
	var v:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var count:=0
	for j in 240:
		var z:=float(j*50-6000)
		var k:=0
		while k<240:
			if wet[j*240+k]==0:
				k+=1
				continue
			var left:=float(k*50-6000)
			while k<240 and wet[j*240+k]:
				count+=1
				k+=1
			var right:=float(k*50-6000)
			var a:=v.size()
			v.append_array(PackedVector3Array([Vector3(left,0.,z),Vector3(right,0.,z),Vector3(left,0.,z+50.),Vector3(right,0.,z+50.)]))
			indices.append_array(PackedInt32Array([a,a+1,a+2,a+2,a+1,a+3]))
	# Continue the open sea beyond its southernmost navigable point.
	var end:=v.size()
	v.append_array(PackedVector3Array([Vector3(-6900,0,6000),Vector3(6900,0,6000),Vector3(-6900,0,9800),Vector3(6900,0,9800)]))
	indices.append_array(PackedInt32Array([end,end+1,end+2,end+2,end+1,end+3]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	print("WATER patches ",count,"/57600 in ",indices.size()/6," strips")
	return mesh
