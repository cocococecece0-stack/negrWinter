extends Node3D
const SkyShader=preload("../sky/horizon.gdshader")
const Bank=preload("bank.gdshader")
const RELIEF: Texture2D = preload("relief.png")
const COASTAL_SKY: Texture2D = preload("res://assets/environment_sky/kloofendal.png")
var dome:MeshInstance3D
var bank:MeshInstance3D
var towers:=MultiMeshInstance3D.new()
var volume:=ShaderMaterial.new()

func _build_towers(ultra:bool):
	volume.shader=preload("towers.gdshader")
	volume.set_shader_parameter("loft",RELIEF)
	volume.set_shader_parameter("detail",grain)
	volume.set_shader_parameter("detailed",ultra)
	var field:=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	var tile:=QuadMesh.new()
	tile.size=Vector2(2.,2.)
	field.mesh=tile
	# A broad convective layer with a smaller torn lower scud layer.
	var side:=8 if ultra else 6
	field.instance_count=side*side*2
	var rng:=RandomNumberGenerator.new()
	rng.seed=40783
	for i in side*side:
		var cell:=Vector2(i%side,i/side)
		for k in 2:
			var centre:Vector2=(cell+Vector2(rng.randf(),rng.randf()))/float(side)
			field.set_instance_transform(2*i+k,Transform3D.IDENTITY)
			field.set_instance_custom_data(2*i+k,Color(centre.x,centre.y,rng.randf(),float(k)))
	field.custom_aabb=AABB(Vector3(-390,-97,-390),Vector3(780,194,780))
	towers.name="ConvectiveCells"
	towers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	towers.multimesh=field
	towers.material_override=volume
	towers.hide()
	add_child(towers)

var mist:FogVolume
var passage:=0
var flow:=Vector2.ZERO
var bearing:=Vector2.RIGHT
# Immutable and identical across Atlas and Expedition. Keep only the mipmapped
# tile, never a scene, material, environment or noise generator.
static var grain:Texture2D

func _piece(mesh:Mesh,program:Shader)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=program
	mat.set_shader_parameter("detail",grain)
	node.material_override=mat
	add_child(node)
	return node

func build(ultra:bool):
	if not grain:
		var noise:=FastNoiseLite.new()
		noise.seed=38337
		noise.frequency=.045
		noise.fractal_octaves=5
		var image:=noise.get_seamless_image(256,256)
		image.generate_mipmaps()
		grain=ImageTexture.create_from_image(image)
	var sphere:=SphereMesh.new()
	# Perspective-correct interpolation reconstructs a direction, not
	# a curved mesh normal. The proxy has no visible silhouette.
	sphere.radial_segments=12
	sphere.rings=6
	dome=_piece(sphere,SkyShader)
	# The vertex shader discards translation and spans the far plane. The
	# half-metre source sphere can be wholly behind a moving flight camera
	# before its next process tick. Cull the proxy by its actual coverage.
	dome.custom_aabb=AABB(Vector3.ONE*-64.,Vector3.ONE*128.)
	dome.ignore_occlusion_culling=true
	dome.material_override.set_shader_parameter("coastal_sky",COASTAL_SKY)
	dome.material_override.set_shader_parameter("loft",RELIEF)
	dome.material_override.set_shader_parameter("use_relief",true)
	var sheet:=PlaneMesh.new()
	sheet.size=Vector2.ONE*2400.
	sheet.subdivide_width=96 if ultra else 56
	sheet.subdivide_depth=sheet.subdivide_width
	bank=_piece(sheet,Bank)
	bank.material_override.set_shader_parameter("loft", RELIEF)
	bank.material_override.set_shader_parameter("detailed",ultra)
	# The plane has no native Y thickness: keep displaced crests in the frustum.
	bank.custom_aabb=AABB(Vector3(-1200,-100,-1200),Vector3(2400,195,2400))
	bank.hide()
	_build_towers(ultra)
	if ultra:
		mist=FogVolume.new()
		mist.material=FogMaterial.new()
		mist.material.density=.022
		mist.material.albedo=Color("ecd5ce")
		mist.material.edge_fade=.29
		mist.size=Vector3(118,16,118)
		mist.hide()
		add_child(mist)

func draw(d,cam:Camera3D,dt:float,reset:bool):
	var l=d.light
	var m:Dictionary=l.mix_state
	var eye:=cam.global_position
	var altitude:float=eye.y-l.camera_height
	var highlands:bool=l.source.region!=""
	var next:=1 if altitude>7. else (-1 if altitude< -7. else passage)
	if next and passage and next!=passage and not reset and not d.photo.token and highlands:
		d.cloud_layer_crossed.emit(next==1)
	passage=next if highlands else 0
	# Keep negative advection continuous across zero. Wrapping the common
	# offset introduces a jump in the rotated, non-integer detail octaves.
	if l.wind.length_squared()>.04:
		# Hold the last heading through calm air. Rotating instead of lerping
		# components also handles a wind reversal without a zero vector.
		var turn:=bearing.angle_to(l.wind)
		bearing=bearing.rotated(turn*(1. if reset else 1.-exp(-dt*2.5))).normalized()
	if not d.photo.token and not get_tree().paused:
		flow+=l.wind*dt*.00054
	dome.global_position=eye
	dome.visible=d.omit!="sky"
	bank.visible=d.omit!="clouds" and highlands and m.deck>.004
	var span:=1.-smoothstep(198.,285.,absf(altitude))
	towers.visible=bank.visible and span*m.deck>.025
	if towers.visible:
		towers.global_position=Vector3(eye.x,l.camera_height,eye.z)
		volume.set_shader_parameter("placement",Vector4(l.source.address.x,l.source.address.z,-altitude,m.deck*span))
		volume.set_shader_parameter("forcing",Vector4(m.air.x,m.above,m.phase,m.pulse*(.1 if d.muted else 1.)))
		volume.set_shader_parameter("drift",flow)
		volume.set_shader_parameter("top",m.top)
		volume.set_shader_parameter("rim",m.edge)
		volume.set_shader_parameter("sun",m.sun)
		volume.set_shader_parameter("gold",m.gold)
	var s:ShaderMaterial=dome.material_override
	s.set_shader_parameter("weather",Vector4(m.air.x,m.phase,m.density,m.pollution))
	s.set_shader_parameter("rare",Vector4(m.aurora,m.eclipse,m.moon,m.comet))
	s.set_shader_parameter("optics",Vector2(m.halo,m.rainbow))
	var phase_time:float=l.source.visual_tick if l.source.visual_tick>=0. else l.seconds
	s.set_shader_parameter("moment",phase_time)
	var pulse:float=m.pulse*(.10 if d.muted else 1.)
	s.set_shader_parameter("front",Vector3(m.shelf,pulse,float(d.fx.hold)))
	s.set_shader_parameter("bearing",bearing)
	# Camera-local optical properties, not another precipitation controller.
	var column:=Vector4(m.air.y,m.air.z,clampf(altitude/145.,-1.,1.),m.get("transit",0.))
	s.set_shader_parameter("column",column)
	if bank.visible:bank.material_override.set_shader_parameter("snow",m.air.z)
	if towers.visible:volume.set_shader_parameter("weather_mix",Vector2(m.air.y,m.air.z))
	s.set_shader_parameter("cirrus",.23+.77*m.air.x)
	s.set_shader_parameter("star_gain",m.stars)
	# The dome itself must also enter the cloud. Depth fog does not affect
	# these unshaded materials. Respect the existing haze switch.
	var inside:float=m.cloud if preload("res://native/interface/options.gd").values.haze and bank.visible else 0.
	s.set_shader_parameter("immersion",inside)
	if bank.visible:bank.material_override.set_shader_parameter("immersion",inside)
	if towers.visible:volume.set_shader_parameter("immersion",inside)
	s.set_shader_parameter("disc",m.disc.normalized())
	s.set_shader_parameter("moon_dir",m.lunar.normalized())
	s.set_shader_parameter("chrono_bend",Vector2(d.precipitation.softness,d.precipitation.release))
	s.set_shader_parameter("air_origin",Vector2(l.source.address.x,l.source.address.z)*.00021)
	s.set_shader_parameter("chrono",m.gold*(.18 if d.muted else 1.))
	s.set_shader_parameter("apex",m.top)
	for node in [dome,bank]:
		if node.visible:
			var mat:ShaderMaterial=node.material_override
			mat.set_shader_parameter("high",m.above)
			mat.set_shader_parameter("rim",m.edge)
			mat.set_shader_parameter("sun",m.sun.normalized())
			mat.set_shader_parameter("drift",flow)
	if bank.visible:
		# Sample in chart-independent metres. Moving the sampling window
		# continuously avoids a 32 m step in tessellation on crossing a cell.
		var cam_xz:=Vector2(eye.x,eye.z)
		var canonical:=Vector2(l.source.address.x,l.source.address.z)
		var anchor:=canonical
		var local:=cam_xz
		bank.global_position=Vector3(local.x,l.camera_height,local.y)
		bank.material_override.set_shader_parameter("origin_xz",anchor)
		bank.material_override.set_shader_parameter("underside",Vector4(m.phase,m.shelf,pulse,m.air.y))
		bank.material_override.set_shader_parameter("deck",m.deck)
		bank.material_override.set_shader_parameter("visibility",minf(1200.,cam.far))
	if mist:
		var env:Environment=d.host.weather_environment.environment if d.climate else d.host.env
		mist.visible=bank.visible and env.fog_enabled and env.volumetric_fog_enabled and absf(altitude)<48.
		mist.global_position=bank.global_position
