extends Node3D
## L2 reuses the baked building survey, one set per city, including the
## tapered/stepped roof tiers. The active city's Horizon owns its inner disk.
const G=preload("geo.gd")
const Shade=preload("haze.gdshader")
var towns:Dictionary
var layers:=[]
var ground:=ShaderMaterial.new()
var old:=Vector2.INF
var previous:=-1
var count:=0
var radius:=0.
var dome:MeshInstance3D
var old_far:=-1.
var rift:Node3D
var rift_profile:=preload("../noctis_rift/profile.gd").new()

func _exit_tree():
	rift_profile.collect(true)

func required(depth:float,urban_clip:float) -> bool:
	# Start within the existing country prefetch band. Avoid a bare seam
	# between the last facade and the relief on long lenses.
	return depth>=-minf(1590.,maxf(535.,urban_clip+72.)+(65. if visible else 0.))

func _new_material() -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Shade
	return m

func _load(pc:bool):
	dome=MeshInstance3D.new()
	var survey:Mesh=load("res://native/country/relief.res")
	towns=survey.get_meta("towns")
	var ridges=load("res://native/country/ridges.res")
	dome.mesh=ridges.get_meta("desktop" if pc else "mobile")
	dome.material_override=ground
	ground.shader=preload("uplands.gdshader")
	ground.set_shader_parameter("topography",ImageTexture.create_from_image(ridges.get_meta("land")))
	ground.set_shader_parameter("divide",ImageTexture.create_from_image(ridges.get_meta("divide")))
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	# Same parent and SHIFT as the ground. A single batch for all
	# distant roads, railways, bridges and their abutments.
	var ways:=MeshInstance3D.new()
	ways.name="WatershedWays"
	ways.mesh=preload("wayshell.res")
	ways.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stone:=_new_material()
	stone.set_shader_parameter("roadbed",true)
	ways.material_override=stone
	add_child(ways)
	var prism:=PrismMesh.new()
	var spire:=CylinderMesh.new()
	spire.height=1.
	spire.radial_segments=8
	spire.rings=0
	spire.top_radius=.23
	for shape in [BoxMesh.new(),prism,spire]:
		for state in 2:
			var part:=MultiMeshInstance3D.new()
			part.material_override=_new_material()
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=shape
			part.multimesh=mm
			add_child(part)
			layers.append(part)

func _noctis(q:Vector2,reach):
	# The Noctis chart has no Section ground. Its replacement must also
	# be present before the chart hand-off, while approaching from M-2.
	var distance:=G.margin(q,3)
	if not rift and distance<radius+580. and distance>=radius+160. and reach.land:
		rift_profile.prefetch()
	rift_profile.collect(distance<radius+160.)
	if not rift and distance<radius+160. and reach.land:
		rift=preload("../noctis_rift/rift.gd").new()
		# Keep Section and the inset on one set of scans, shift and weather.
		rift.terrain=reach.land
		add_child(rift)
		var c:Rect2=G.CITY[3]
		ground.set_shader_parameter("rift_bounds",Vector4(c.position.x,c.position.y,c.end.x,c.end.y))
	if rift:
		if distance>radius+375.:
			rift.queue_free()
			rift=null
			ground.set_shader_parameter("rift_bounds",Vector4.ZERO)
		else: rift.sync(reach.frame==3 and reach.city.night_city!=null,reach.city.night_city)

func update_range(q:Vector2,reach,depth:float):
	var active:int=reach.frame
	var far:float=reach.city.horizon.radius
	if not required(depth,far):
		if rift: _noctis(q,reach)
		visible=false
		return
	if not dome: _load(reach.pc)
	# Snap to survey stations, only once outside the hysteresis margin.
	var centre:=G.xz(dome.position)
	if absf(q.x-centre.x)>112. or absf(q.y-centre.y)>112. or previous<0:
		centre=q.snapped(Vector2(200.,200.))
		dome.position=Vector3(centre.x,0.,centre.y)
		ground.set_shader_parameter("centre",centre)
	visible=true
	radius=3380. if reach.pc else 2240.
	reach.city.scene.player.camera.far=radius
	_noctis(q,reach)
	if previous==active and is_equal_approx(old_far,far) and q.distance_to(old)<155.: return
	old_far=far
	old=q
	previous=active
	var bags:=[]
	for i in 6: bags.append(PackedFloat32Array())
	for key:Vector3i in towns:
		if key.x==3: continue # the rift owns both sides of this hand-off
		var d:=q.distance_to(Vector2(400*key.y+200,400*key.z+200))
		if d>radius+485. or (key.x==active and d<far-472.): continue
		for kind in 3:
			bags[kind*2+int(key.x==active)].append_array(towns[key][kind])
	count=0
	for i in 6:
		var mm:MultiMesh=layers[i].multimesh
		var buf:PackedFloat32Array=bags[i]
		mm.instance_count=buf.size()/16
		if not buf.is_empty(): mm.buffer=buf
		count+=mm.instance_count
		layers[i].material_override.set_shader_parameter("inner",far+76. if i%2 else 0.)
