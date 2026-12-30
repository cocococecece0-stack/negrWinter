extends SceneTree
## Secondary check in a scratch copy of PR107 or PR108 only.
const Geo = preload("res://native/country/geo.gd")
const Section = preload("res://native/country/section.gd")
func _initialize():
	Geo.prepare()
	var worst := 0.
	var gaps := 0
	var count := 0
	var sample := {}
	for k in [Vector2i(-20,11),Vector2i(27,4),Vector2i(-10,33),Vector2i(2,35),Vector2i(19,32)]:
		var origin := Geo.origin(k)
		for step in [5,10,25]:
			var patch := Section.new()
			patch.base = Vector3(origin.x,0,origin.y)
			patch.step = step
			for j in 4:
				for i in 4: patch.terrain(int(origin.x)+i*50,int(origin.y)+j*50)
			var edge := {}
			var bounds := AABB(patch.vertices[0],Vector3.ZERO)
			for v: Vector3 in patch.vertices:
				bounds = bounds.expand(v)
				if v.x == 200.: edge[int(v.z)] = maxf(edge.get(int(v.z),-INF),v.y)
			var missing := 0
			for z in range(0,201,5):
				var expected := Geo.height(origin+Vector2(200,z))
				var lo: int = z-z%step
				var hi := mini(200,lo+step)
				var y: float = edge.get(z,lerpf(edge[lo],edge[hi],float(z-lo)/step))
				var delta := absf(y-expected)
				if not edge.has(z): missing += 1
				if delta > worst:
					worst = delta
					sample = {"xz":str(origin+Vector2(200,z)),"actual":y,"reference":expected,"step":step}
				count += 1
			gaps += missing
			print("SEAM ",k," step=",step," origin=",origin," local_bounds=",bounds," missing=",missing)
	print("EDGE_TOTAL ",count," missing=",gaps," max_m=",worst," sample=",sample)
	assert(count==615)
	if OS.get_cmdline_user_args().has("--stitched"): assert(gaps==0 and worst<.001)
	print("PASS terrain samples")
	quit()
