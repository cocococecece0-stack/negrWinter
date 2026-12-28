extends SceneTree
## Sweep both device templates, all street-facing variants and the maximum
## four-storey trim. The parent structure and its shadow proxies are unchanged.
const Kit = preload("res://native/architecture_mesh.gd")
const Front = preload("res://native/morozov_facades/front.gd")

func _initialize():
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
	print("SURROUND PASS")
	quit()
