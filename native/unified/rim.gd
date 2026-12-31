extends RefCounted
## Outer ring of the original wing arena. Its datum is not a country coordinate.
## One mesh BVH shared by all outcrops, bucketed in arena metres.
const EDGE := 1079.
const CELL := 96.
var surface:=TriangleMesh.new()
var cells:={}
var placements:=0
var last_safe:=Vector3(0,0,20)
var recoveries:=0

func register(outcrop:MeshInstance3D):
	if placements==0:
		var ok:=surface.create_from_faces(outcrop.mesh.get_faces())
		if not ok: push_error("Missing collision triangles for coast_rocks_03")
	var bounds:=outcrop.transform*outcrop.get_aabb()
	var entry:=[bounds,outcrop.transform.affine_inverse(),outcrop.transform]
	for x in range(floori(bounds.position.x/CELL),floori(bounds.end.x/CELL)+1):
		for z in range(floori(bounds.position.z/CELL),floori(bounds.end.z/CELL)+1):
			var cell:=Vector2i(x,z)
			if not cells.has(cell): cells[cell]=[]
			cells[cell].append(entry)
	placements+=1

func ground(p:Vector3) -> float:
	var key:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	var y:=0.
	if not cells.has(key): return y
	for o in cells[key]:
		var box:AABB=o[0]
		if p.x<box.position.x or p.x>box.end.x or p.z<box.position.z or p.z>box.end.z: continue
		var inv:Transform3D=o[1]
		var hit:=surface.intersect_segment(inv*Vector3(p.x,box.end.y+1.,p.z),inv*Vector3(p.x,-1.,p.z))
		if hit: y=maxf(y,(o[2]*hit.position).y)
	return y

func rescue(game) -> bool:
	var p:Vector3=game.hero.position
	if p.is_finite() and p.y>=ground(p)-5. and maxf(absf(p.x),absf(p.z))<=EDGE+1.: return false
	game.hero.position=last_safe
	game.vel=Vector3.ZERO
	game.wallwalk.reset()
	game.chase.reset()
	game.flying=false
	game.auto_glide=false
	game.anchor=null
	game.camera_ready=false
	game.cord.hide()
	recoveries+=1
	return true

func move(game,p:Vector3,dest:Vector3) -> Vector3:
	# Only a fraction of the arena intersects scans. Do not snap a falling
	# player up a cliff when a single fast wing step runs into the face.
	if absf(dest.x)>EDGE: game.vel.x=0.
	if absf(dest.z)>EDGE: game.vel.z=0.
	dest.x=clampf(dest.x,-EDGE,EDGE)
	dest.z=clampf(dest.z,-EDGE,EDGE)
	var rise:=maxf(0.,dest.y-p.y)
	var n:=maxi(1,ceili(p.distance_to(dest)/.42))
	for k in range(1,n+1):
		var sample:=p.lerp(dest,float(k)/n)
		if ground(sample)>p.y+rise+.37:
			dest.x=p.x
			dest.z=p.z
			game.vel.x=0.
			game.vel.z=0.
			break
	var h:=ground(dest)
	if dest.y<=h+.001:
		dest.y=h
		game.grounded=true
		game.vel.y=maxf(0.,game.vel.y)
		if h<.015 and absf(dest.x)<EDGE-2. and absf(dest.z)<EDGE-2.:
			last_safe=dest
	return dest

func camera(base:Vector3,end:Vector3) -> Vector3:
	var key:=Vector2i(floori(base.x/CELL),floori(base.z/CELL))
	if cells.has(key) or cells.has(Vector2i(floori(end.x/CELL),floori(end.z/CELL))):
		for k in range(1,13):
			var p:=base.lerp(end,k/12.)
			if p.y<ground(p)+.28: return base.lerp(end,(k-1.)/12.)
	end.y=maxf(.32,end.y)
	return end

func apron(city,material:Material):
	# Shared vertices along the four straight simulation edges. Successive
	# rings taper into a non-square coast, foothills and mountain ridges.
	var relief:=FastNoiseLite.new()
	relief.seed=38821
	relief.frequency=.0037
	relief.fractal_octaves=3
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N=384
	var radii:=[0.,8.,33.,90.,190.,365.,510.,660.,815.,985.,1160.,1350.,1560.,1790.,2050.,2310.,2590.,2980.]
	for j in radii.size():
		for i in N:
			var a:=TAU*i/N
			var d:=Vector2(cos(a),sin(a))
			var r:=1080./maxf(absf(d.x),absf(d.y))
			var weight:=smoothstep(0.,630.,radii[j])
			var bay:=sin(3.*a+.21)*.47+cos(7.*a-.8)*.34+sin(17.*a+1.3)*.19
			var dist:float=lerpf(r,1290.,weight)+radii[j]*(1.+.17*bay)
			var snow:=clampf(.45-.67*d.y,.12,1.)
			# Continuous watersheds in world metres. A skyline harmonic per
			# ring produced a row of equally spaced pyramids in flight.
			var q:=d*dist
			var apron:float=radii[j]
			var divide:float=relief.get_noise_2dv(q*.123+Vector2(43.,-180.))
			var shelf:float=relief.get_noise_2dv(q*.357)
			var split:float=relief.get_noise_2dv(q*.63+Vector2(347.,206.))
			var rock:float=relief.get_noise_2dv(q*1.55)
			var ridge:float=1.-absf(shelf+.23*split)
			var head:float=smoothstep(280.,1820.,apron)*(1.-smoothstep(2220.,2840.,apron))
			var mass:float=maxf(.04,.47+.72*divide+.22*bay)
			var y:float=snow*apron*.105
			y+=head*(.24+.76*snow)*mass*(205.+483.*ridge*ridge)
			y+=smoothstep(65.,1160.,apron)*(rock*59.+split*102.-absf(shelf)*75.)
			if j==0: y=-.03
			elif j==1: y=.12
			elif j==radii.size()-1: y=-270.
			st.set_uv(d*dist*.085)
			st.add_vertex(Vector3(d.x*dist,y,d.y*dist))
			if j==0: continue
			var a0:=(j-1)*N+i
			var a1:=(j-1)*N+(i+1)%N
			for idx in [a0,a0+N,a1,a1,a0+N,a1+N]: st.add_index(idx)
	st.generate_normals()
	st.generate_tangents()
	var face:=ShaderMaterial.new()
	face.shader=preload("res://native/unified/alpine_apron.gdshader")
	face.set_shader_parameter("bed",material.get_shader_parameter("rock"))
	face.set_shader_parameter("grain",material.get_shader_parameter("normals"))
	var rim=city.piece(st.commit(),face,Vector3.ZERO)
	rim.name="SkylineApron"
	rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
