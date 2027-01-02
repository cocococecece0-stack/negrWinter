extends RefCounted
## L2 belongs to the same survey as the country. In the deep urban interior
## the country retires its entire dome. Keep only the local depth band there.
const G=preload("res://native/country/geo.gd")
const Shade=preload("far_shell.gdshader")
const Business=preload("res://native/aurelia_skyline.gd")
var group:Node3D
var saved:=[]
var finishes:=[]
var survey:Dictionary
const RELIEF := "res://native/country/relief.res"
var requested := false
var active_pages: Array[Vector3i] = []
var row_template := PackedFloat32Array()

func prefetch():
	# The dummy RenderingServer has no render thread. Avoid concurrent
	# mesh RID initialization with the transitioning city's scene loads.
	if DisplayServer.get_name()=="headless":return
	if not requested and not group:
		requested = ResourceLoader.load_threaded_request(RELIEF)==OK

func _source() -> Mesh:
	if not requested: return load(RELIEF)
	requested = false
	return ResourceLoader.load_threaded_get(RELIEF)

var previous:=Transform3D.IDENTITY
var extent:=Vector3.ZERO
var night:=-1.
var rim:=Color.TRANSPARENT
var view:Camera3D
var old_far:=0.
var assigned:=0.
var road_centre:=Vector2.INF
var road_inner:=-1.

func restore():
	if is_instance_valid(view) and is_equal_approx(view.far,assigned):
		view.far=old_far
	view=null

func clear(retiring:=false):
	restore()
	for entry in saved:
		if is_instance_valid(entry[0]) and entry[0].material_override==entry[2]:
			entry[1].set_shader_parameter("inner",entry[2].get_shader_parameter("inner"))
			entry[0].material_override=entry[1]
	saved.clear()
	finishes.clear()
	if requested: _source()
	survey={}
	active_pages.clear()
	row_template.clear()
	night=-1.
	rim=Color.TRANSPARENT
	extent=Vector3.ZERO
	road_centre=Vector2.INF
	if is_instance_valid(group) and not retiring: group.free()
	group=null

func _batch(shape:Mesh,finish:Material):
	var part:=MultiMeshInstance3D.new()
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_colors=true
	mesh.mesh=shape
	part.material_override=finish
	part.multimesh=mesh
	group.add_child(part)

# An opaque cuboid seen from outside has at most three visible faces.
# Submit the positive half, select the absolute sides in the vertex shader.
# The survey's data, shadow settings and the country meshes remain unmodified.
static func outer_faces()->ArrayMesh:
	var data:=BoxMesh.new().get_mesh_arrays()
	var visible:=PackedInt32Array()
	for i in data[Mesh.ARRAY_INDEX]:
		if data[Mesh.ARRAY_NORMAL][i].dot(Vector3.ONE)>.5: visible.append(i)
	assert(visible.size()==18)
	data[Mesh.ARRAY_INDEX]=visible
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _deep(stream):
	group=Node3D.new()
	group.name="SurveyDepth"
	group.position=-G.SHIFT[stream.family]
	stream.add_child(group)
	# Retain only this chart's walls and roofs. The country still owns
	# its complete L3 index, including landmarks, when near its perimeter.
	var towns:Dictionary=_source().get_meta("towns")
	for key:Vector3i in towns:
		if key.x==stream.family: survey[key]=[towns[key][0],towns[key][1]]
	var walls:ShaderMaterial=finishes[1].duplicate()
	walls.set_shader_parameter("select_faces",true)
	finishes.append(walls)
	_batch(outer_faces(),walls)
	_batch(PrismMesh.new(),finishes[1])
	var roads:=ShaderMaterial.new()
	roads.shader=preload("roads.gdshader")
	roads.set_shader_parameter("region",stream.family)
	roads.set_shader_parameter("paving",stream.city.basic.get_shader_parameter("asphalt"))
	var land:=PlaneMesh.new()
	land.size=Vector2.ONE
	_batch(land,roads)

func sync(stream,cam:Camera3D):
	var country=stream.city.country
	if not is_instance_valid(country) or country.frame!=stream.family: return
	var ridge=country.ridges
	if finishes.is_empty():
		for i in 2:
			var mat:=ShaderMaterial.new()
			mat.shader=Shade
			mat.set_shader_parameter("chart_shift",G.xz(G.SHIFT[stream.family]))
			mat.set_shader_parameter("inner",0.)
			finishes.append(mat)
	var director=stream.city.scene.get_node_or_null("RenderV4")
	var phase:float=director.light.mix_state.get("phase",0.) if director else 0.
	if absf(phase-night)>.004:
		night=phase
		for finish in finishes: finish.set_shader_parameter("night",night)
	if director:
		var next:Color=director.light.mix_state.get("edge",Color.TRANSPARENT)
		if absf(next.r-rim.r)+absf(next.g-rim.g)+absf(next.b-rim.b)>.024:
			rim=next
			for finish in finishes: finish.set_shader_parameter("sky_edge",rim)
	var inner:float=stream.radius+76.
	if not is_equal_approx(float(finishes[1].get_shader_parameter("inner")),inner):
		for i in range(1,finishes.size()): finishes[i].set_shader_parameter("inner",inner)
	if ridge.visible and ridge.layers.size()>=2:
		# Replace just the two box streams, leave roads, terrain and spires to their owners.
		if saved.is_empty():
			for i in 2:
				var layer=ridge.layers[i]
				saved.append([layer,layer.material_override,finishes[i]])
				layer.material_override=finishes[i]
		if group: group.hide()
		view=null # the approach has already reassigned its own far plane
		return
	if country.outside or stream.family>=2 or cam!=stream.city.scene.player.camera:
		if group: group.hide()
		restore()
		return
	if not group: _deep(stream)
	group.show()
	var limit:=3380. if stream.pc else 2240.
	if view!=cam or not is_equal_approx(cam.far,assigned): old_far=cam.far
	view=cam
	assigned=maxf(limit,old_far)
	if cam.far!=assigned: cam.far=assigned
	var pose:=cam.get_camera_transform()
	var spec:=Vector3(inner,cam.fov,cam.get_viewport().get_visible_rect().size.aspect())
	if spec==extent and pose.origin.distance_squared_to(previous.origin)<8100. \
			and pose.basis.z.dot(previous.basis.z)>.998 and pose.basis.x.dot(previous.basis.x)>.998:
		return
	extent=spec
	previous=pose
	_rebuild(cam,stream.family,inner,limit)

func _rebuild(cam:Camera3D,family:int,inner:float,limit:float):
	var planes:=cam.get_frustum()
	var offset:Vector3=G.SHIFT[family]
	var q:=G.xz(previous.origin+offset)
	var pages:Array[Vector3i]=[]
	for key:Vector3i in survey:
		if key.x!=family: continue
		var c:=Vector2(400*key.y+200,400*key.z+200)
		var d:=q.distance_to(c)
		if d>limit+485. or d<inner-495.: continue
		# Padding covers travel plus angular hysteresis. Don't cull crowns separately.
		if Business.outside(planes,Vector3(c.x,45.,c.y)-offset,Vector3(540.,394.,540.)): continue
		pages.append(key)
	# Camera hysteresis can expire with the same set of survey pages.
	# Do not upload identical wall and roof buffers on a shallow turn.
	if pages!=active_pages:
		active_pages=pages
		for i in 2:
			var bag:=PackedFloat32Array()
			for key in pages: bag.append_array(survey[key][i])
			_upload(group.get_child(i).multimesh,bag)
	if road_centre.distance_to(q)<98. and is_equal_approx(road_inner,inner): return
	road_centre=q
	road_inner=inner
	# Fill only surveyed urban blocks, never a large skirt across the coast.
	var rect:Rect2=G.CITY[family]
	var lo:=rect.position+Vector2(50.,50.)
	# A 100 m column has at most two runs in the visible annulus.
	# Reuse all 15 constant fields instead of allocating thousands of
	# temporary transform/color records per approach.
	if row_template.is_empty():
		for z in range(int(lo.y),int(rect.end.y),100):
			row_template.append_array(PackedFloat32Array([100,0,0,0,0,1,0,offset.y-.14,0,0,100,z,1,1,1,1]))
	var ground:=PackedFloat32Array()
	var outer2:=(limit+170.)*(limit+170.)
	var inner2:=maxf(0.,inner-100.)**2
	for x in range(int(lo.x),int(rect.end.x),100):
		var dx:=q.x-x
		if dx*dx>outer2: continue
		var half:=sqrt(outer2-dx*dx)
		var first:=maxi(0,ceili((q.y-half-lo.y)*.01))
		var end:=mini(row_template.size()/16,1+floori((q.y+half-lo.y)*.01))
		if first>=end: continue
		if dx*dx>=inner2:
			_column(ground,x,first,end)
		else:
			half=sqrt(inner2-dx*dx)
			_column(ground,x,first,mini(end,1+floori((q.y-half-lo.y)*.01)))
			_column(ground,x,maxi(first,ceili((q.y+half-lo.y)*.01)),end)
	group.get_child(2).material_override.set_shader_parameter("inner",inner)
	_upload(group.get_child(2).multimesh,ground)

func _column(ground:PackedFloat32Array,x:int,first:int,end:int):
	if first>=end: return
	var start:=ground.size()
	ground.append_array(row_template.slice(first*16,end*16))
	for i in range(start+3,ground.size(),16): ground[i]=x

func _upload(mm:MultiMesh,buffer:PackedFloat32Array):
	var size:=buffer.size()/16
	if mm.instance_count!=size: mm.instance_count=size
	if size: mm.buffer=buffer
