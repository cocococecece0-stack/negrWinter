extends SceneTree
## Sweep both device templates, all street-facing variants and the maximum
## four-storey trim. The parent structure and its shadow proxies are unchanged.
const Kit = preload("res://native/architecture_mesh.gd")
const Front = preload("res://native/morozov_facades/front.gd")

func _initialize():
	call_deferred("_sweep")

func _sweep():
	var fronts := preload("res://native/city_fronts.gd").new()
	for mobile in [true,false]:
		fronts.winter.mobile = mobile
		for district in 8:
			var peak := 0
			for variant in 4:
				var m := Kit.new()
				m.lod_error = .105
				for face in 2:
					var basis := Basis(Vector3.UP,face*PI*.5)
					m.pose = Transform3D(basis,basis.z*10.)
					Front.build(m,fronts,4,district,variant,face)
				assert(m.indices.size()%3==0 and m.distant.size()<m.indices.size())
				peak = maxi(peak,m.indices.size())
			assert(peak<16000)
			print("TRIM ",district," mobile=",mobile," max_indices=",peak)
	var part: Array = fronts.winter.library.parts.sources["surround"]
	assert(part[Mesh.ARRAY_INDEX].size()==240)
	var strips := {}
	for uv in part[Mesh.ARRAY_TEX_UV]: strips[floori(uv.x)] = true
	assert(strips.has(0) and strips.has(1) and strips.has(2))
	var bounds := AABB(part[Mesh.ARRAY_VERTEX][0],Vector3.ZERO)
	for vertex in part[Mesh.ARRAY_VERTEX]: bounds = bounds.expand(vertex)
	assert(bounds.size.distance_to(Vector3(2.72,2.24,.246))<.002)
	var stream := preload("res://native/morozov_props/street_stream.gd").new()
	var owner := Node3D.new()
	root.add_child(owner)
	var road := ShaderMaterial.new()
	road.shader = preload("res://native/morozov_paving.gdshader")
	stream._pool.active = true
	stream._pool.mobile = true
	for district in 8:
		var poses := {district:stream.layout(district==0)}
		for x in [-6.,0.,6.,30.]:
			stream._pool.update(owner,Vector3(x,1,39),poses,stream.STYLES)
			stream._reflect(road)
			var active := 0
			for uniform_name in ["socket_a","socket_b"]:
				var socket: Vector4 = road.get_shader_parameter(uniform_name)
				if socket.w<=0.: continue
				var lamp: SpotLight3D = stream._pool.lights[active]
				assert(Vector3(socket.x,socket.y,socket.z).is_equal_approx(lamp.global_position))
				assert(is_equal_approx(socket.w,lamp.light_energy/17.8))
				active+=1
			assert(active==(2 if x==0. else 0 if x==30. else 1))
	stream.free()
	owner.free()
	print("SURROUND PASS")
	quit()
