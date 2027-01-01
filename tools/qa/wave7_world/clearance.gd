extends SceneTree
## Build the actual five road strips and hash only the collider triangles.
## Can also run the same script on the untouched checkout for a parity test.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/country/section.gd")

func _initialize():
	G.prepare()
	var original:bool="--original" in OS.get_cmdline_user_args()
	var total:=0
	var count:=0
	for lane in 5:
		var path:=G.tracks[lane]
		var hash_ctx:=HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		var profile:=PackedVector3Array()
		var margin:=INF
		var reflectors:=0
		for j in path.size()-1:
			var sec:=S.new()
			sec.section(lane,j)
			for k in sec.solid: profile.append(sec.vertices[k])
			profile.append_array(sec.points)
			if original: continue
			for k in sec.vertices.size():
				var kind:=roundi(sec.codes[k].r*10.)
				if kind==1:
					assert(is_equal_approx(sec.uv[k].y,5.*(j+int(k>=2))))
					var direction:=Vector2(sec.codes[k].b,sec.codes[k].a)*2.-Vector2.ONE
					assert(absf(direction.length()-1.)<.001)
					assert(sec.normals[k].y>.93)
				if kind<8: continue
				var p:=sec.vertices[k]
				var gap:=G.shoulder(G.xz(p),p.y)
				margin=minf(gap,margin)
				assert(gap>.39,str([lane,j,p,gap]))
				assert(sec.normals[k].is_normalized())
				reflectors+=1
		assert(profile.size()%3==0 and profile.size()>0)
		assert(original or reflectors>0)
		count+=reflectors
		hash_ctx.update(profile.to_byte_array())
		total+=path.size()-1
		print("STRIP ",lane," edges=",path.size()-1," faces=",profile.size()/3," digest=",hash_ctx.finish().hex_encode())
		if not original: print("SHOULDER ",lane," samples=",reflectors," min=",margin)
	print("ROAD_SURVEY_PASS segments=",total," checks=",count)
	quit()
