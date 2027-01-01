extends SceneTree
## Compare indexed triangles and sampled ecology, not just bounding boxes.
## Set PROFILE_OUT to an absolute scratch path outside the checkout to
## save an optional coordinator copy. The live game needs no new .res.
const P=preload("res://native/noctis_rift/profile.gd")
const G=P.G
const S=preload("res://native/country/section.gd")
var rim:={}
var points:PackedVector3Array
var grades:PackedVector3Array
var habitat:PackedColorArray

func ring(step:int):
	var touched:={}
	for z in range(13,17):
		for x in range(29,33):
			var base:=G.origin(Vector2i(x,z))
			if not G.CITY[3].grow(1.).intersects(Rect2(base,Vector2.ONE*G.SIZE)): continue
			var s:=S.new()
			s.build(Vector2i(x,z),step)
			for i in s.ground_vertices:
				var world:Vector3=s.vertices[i]+s.base
				var q:=G.xz(world)
				if not rim.has(q): continue
				var k:int=rim[q]
				assert(absf(points[k].y+P.BASE.y-world.y)<.001)
				assert(grades[k].distance_to(s.normals[i])<.0002)
				assert(Vector4(habitat[k].r,habitat[k].g,habitat[k].b,habitat[k].a).distance_to(
					Vector4(s.codes[i].r,s.codes[i].g,s.codes[i].b,s.codes[i].a))<.008)
				touched[q]=true
	# Intermediate half-steps on a long Section edge must lie on the
	# same line segment. Check them even if there is no outside vertex.
	var max_span:=0.
	for q:Vector2 in rim:
		if touched.has(q): continue
		var dir:=Vector2.RIGHT if q.y==G.CITY[3].position.y or q.y==G.CITY[3].end.y else Vector2.DOWN
		var a:=q
		var b:=q
		for n in 10:
			if not touched.has(a): a-=P.CELL*dir
			if not touched.has(b): b+=P.CELL*dir
		assert(touched.has(a) and touched.has(b))
		max_span=maxf(max_span,b.distance_to(a))
		assert(points[rim[q]].distance_to(points[rim[a]].lerp(points[rim[b]],q.distance_to(a)/a.distance_to(b)))<.001)
	assert(max_span<=step and touched.size()>=1200/step)
	print("N8_SECTION step=",step," matched=",touched.size()," segments=",rim.size()-touched.size()," longest=",max_span)

func level(index:PackedInt32Array):
	var area:=0.
	var border:={}
	for j in range(0,index.size(),3):
		var a:=points[index[j]]
		var b:=points[index[j+1]]
		var c:=points[index[j+2]]
		var dy:=(c-a).cross(b-a).y
		assert(dy>0.)
		area+=dy*.5
	for k in index:
		if rim.has(G.xz(points[k]+P.BASE)): border[k]=true
	assert(area==G.CITY[3].get_area() and border.size()>=240)
	print("N8_LOD faces=",index.size()/3," border=",border.size()," area=",area)

func _initialize():
	G.prepare()
	var start:=Time.get_ticks_usec()
	var job:=P.new()
	job.prefetch()
	job.collect(true)
	assert(job._task==-1 and P._cache!=null)
	var result:=P.mesh()
	var cold:=Time.get_ticks_usec()-start
	assert(P.mesh()==result)
	var data:=result.surface_get_arrays(0)
	points=data[Mesh.ARRAY_VERTEX]
	grades=data[Mesh.ARRAY_NORMAL]
	habitat=data[Mesh.ARRAY_COLOR]
	var seed_mesh:=load(P.SEED_MESH) as ArrayMesh
	var seed_data:=seed_mesh.surface_get_arrays(0)
	var old:PackedVector3Array=seed_data[Mesh.ARRAY_VERTEX]
	var changed:=0
	var steepest:=0.
	var crease:=0.
	assert(data[Mesh.ARRAY_INDEX]==seed_data[Mesh.ARRAY_INDEX])
	for k in points.size():
		var p:=points[k]
		var q:=G.xz(p+P.BASE)
		assert(grades[k].is_finite() and grades[k].y>0.)
		if p!=old[k]:
			assert(p.x==old[k].x and p.z==old[k].z)
			assert(p.x< -27. or p.x>231. or p.z< -53. or p.z>100.)
			assert(p.x>=-15. or absf(p.z-20.)>11.)
			changed+=1
		if k%P.ROW: steepest=maxf(steepest,absf(p.y-points[k-1].y))
		if k>=P.ROW: steepest=maxf(steepest,absf(p.y-points[k-P.ROW].y))
		if not is_zero_approx(G.margin(q,3)): continue
		rim[q]=k
		assert(absf(G.height(q)-p.y-P.BASE.y)<.001)
		crease=maxf(crease,grades[k].distance_to(P.boundary(q)))
	assert(rim.size()==480 and crease<.0002 and steepest<19. and changed>0)
	for step in [5,10,25]: ring(step)
	for step in [2,4]: level(P.coarse(points,step))
	level(data[Mesh.ARRAY_INDEX])
	print("N8_BANK changed=",changed," rim=",rim.size()," grade_error=",crease," max_rise=",steepest," cold_us=",cold)
	assert(P.upload(P.arrays(seed_data))._surfaces==result._surfaces)
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes(result._surfaces))
	print("N8_PROFILE_SURFACES ",digest.finish().hex_encode())
	var out:=OS.get_environment("PROFILE_OUT")
	if out:
		assert(out.is_absolute_path() and out.ends_with(".res") and not ProjectSettings.localize_path(out).begins_with("res://"))
		assert(ResourceSaver.save(result,out,ResourceSaver.FLAG_COMPRESS)==OK)
		var stored:=ResourceLoader.load(out,"",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		assert(stored._surfaces==result._surfaces)
		print("N8_BAKED sha256=",FileAccess.get_sha256(out)," bytes=",FileAccess.get_file_as_bytes(out).size())
	print("N8_PROFILE_PASS")
	quit()
