extends Node3D
## Native walk-through bathhouse and finite looking glass. No WebView.
const BATH_CENTER = Vector3(11.5, 0, 48.)
const BATH_ENTRANCE = Vector3(11.5, 0, 54.5)
const MIRROR_CENTER = Vector3(-5.75, 1.42, 12.)
const MIRROR_NORMAL = Vector3(0, 0, 1)
var city
var mirror_view := SubViewport.new()
var mirror_camera := Camera3D.new()
var mirror_material := ShaderMaterial.new()
var steam := GPUParticles3D.new()
var sound := AudioStreamPlayer.new()
var mirror_elapsed := 0.0
var inside := false
var reflection_frames := 0
var audio_available := false


func mat(c: Color, roughness = .7, metallic = .0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	return m


func box(p: Vector3, size: Vector3, m: Material, collision = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = m
	add_child(node)
	node.position = p
	if collision:
		city.solids.append([AABB(p-size*.5, size),node])
	return node


func make_sign(text: String, p: Vector3, tint: Color):
	var label := Label3D.new()
	label.text = text
	label.modulate = tint
	label.font_size = 70
	label.pixel_size = .007
	label.outline_size = 4
	add_child(label)
	label.position = p


func configure(world):
	city = world
	var wood = mat(Color("a6794e"), .87)
	wood.albedo_texture = load("res://assets/painted_wooden_bench_diff_1k.jpg")
	wood.normal_enabled = true
	wood.normal_texture = load("res://assets/painted_wooden_bench_nor_gl_1k.jpg")
	wood.uv1_triplanar = true
	wood.uv1_world_triplanar = true
	wood.uv1_scale = Vector3(2.,.8,.8)
	wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var trim = mat(Color("6e4d31"), .8)
	var steel = mat(Color("525862"), .36, .45)
	var warm = mat(Color("ffbc77"), .28)
	warm.emission_enabled = true
	warm.emission = Color("ffbf7d")
	warm.emission_energy_multiplier = 1.8
	var c = BATH_CENTER
	box(c + Vector3(0,-.04,0), Vector3(8.0,.10,7.0), trim)
	box(c + Vector3(0,3.45,0),Vector3(8.25,.34,7.25),wood,true)
	box(c + Vector3(-4.,1.7,0),Vector3(.19,3.4,7.0),wood,true)
	box(c + Vector3(4.,1.7,0),Vector3(.19,3.4,7.0),wood,true)
	box(c + Vector3(0,1.7,-3.5),Vector3(8.,3.4,.20),wood,true)
	for side in [-1,1]:
		box(c + Vector3(side*2.55,1.7,3.5),Vector3(2.9,3.4,.20),wood,true)
	box(c + Vector3(0,2.95,3.5),Vector3(2.2,.7,.2),trim,true)
	# Exterior siding grooves and roof fascia.
	for y in 9:
		box(c + Vector3(-4.11,.23+.36*y,0),Vector3(.035,.025,7.2),trim)
		box(c + Vector3(4.11,.23+.36*y,0),Vector3(.035,.025,7.2),trim)
	for side in [-1,1]:
		box(c + Vector3(side*3.85,3.53,0),Vector3(.18,.26,7.45),trim)
	make_sign("PACIFIC STEAM · ПАРНАЯ",c+Vector3(0,3.02,3.63),Color("ffd5a2"))
	# Benches and individual planks, heater stones and warm practicals.
	for row in 2:
		var y = .48 + .48*row
		for j in 8:
			box(c + Vector3(-1.65+ .45*j,y,-2.76+row*.75),Vector3(.43,.095,1.00),wood)
		box(c+Vector3(0,y-.19,-2.76+row*.75),Vector3(3.9,.12,.86),trim)
		for x in [-1.6,1.6]:
			box(c+Vector3(x,y*.5,-2.76+row*.75),Vector3(.12,y,.72),trim)
	box(c+Vector3(2.7,.42,-1.9),Vector3(.93,.84,.91),steel,true)
	for i in 14:
		var rock := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius=.125+float(i%3)*.027
		m.height=m.radius*1.45
		m.radial_segments=9
		m.rings=5
		rock.mesh=m
		rock.material_override=mat(Color("393332"),.94)
		add_child(rock)
		rock.position=c+Vector3(2.7+sin(i*2.4)*.32,.93+float(i%3)*.07,-1.9+cos(i*2.4)*.35)
	box(c + Vector3(-3.83,2.25,0),Vector3(.09,.21,1.6),warm)
	var l := OmniLight3D.new()
	add_child(l)
	l.position=c+Vector3(-2.7,2.66,.2)
	l.light_color=Color("ffbe7c")
	l.light_energy=1.8
	l.omni_range=8.0
	l.shadow_enabled=false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents=Vector3(.28,.12,.28)
	pm.direction=Vector3.UP
	pm.spread=20.
	pm.initial_velocity_min=.30
	pm.initial_velocity_max=.62
	pm.gravity=Vector3(0,.04,0)
	pm.scale_min=.4
	pm.scale_max=1.0
	var quad := QuadMesh.new()
	quad.size=Vector2(.35,.35)
	var vapor=mat(Color(.92,.87,.76,.13),.95)
	vapor.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	vapor.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	vapor.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	quad.material=vapor
	steam.draw_pass_1=quad
	steam.process_material=pm
	steam.amount=48
	steam.lifetime=2.55
	steam.position=c+Vector3(2.7,1.04,-1.9)
	add_child(steam)
	steam.emitting=false
	add_child(sound)
	if ResourceLoader.exists("res://assets/sauna-loop.mp3"):
		sound.stream=load("res://assets/sauna-loop.mp3")
		if sound.stream is AudioStreamMP3:
			sound.stream.loop=true
		audio_available=sound.stream!=null
	sound.volume_db=-55.
	# Genuine reflected scene, not a painted sky. The reflected camera
	# shares the game world and excludes the mirror pane itself.
	box(MIRROR_CENTER+Vector3(0,0,-.11),Vector3(2.52,2.63,.16),steel)
	for side in [-1,1]:
		box(MIRROR_CENTER+Vector3(side*1.24,0,.02),Vector3(.10,2.72,.19),warm)
	box(MIRROR_CENTER+Vector3(0,-1.42,0),Vector3(2.8,.22,.75),steel,true)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2.34,2.46)
	var mirror := MeshInstance3D.new()
	mirror.mesh=plane
	mirror.rotation.x=PI*.5
	mirror.position=MIRROR_CENTER+Vector3(0,0,.015)
	mirror.layers=2
	add_child(mirror)
	add_child(mirror_view)
	mirror_view.world_3d=get_world_3d()
	mirror_view.size=Vector2i(864,486)
	mirror_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mirror_view.add_child(mirror_camera)
	mirror_camera.cull_mask=1
	mirror_camera.current=true
	var shader := Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D live_scene : filter_linear, repeat_disable;
uniform bool active_mirror = false;
void fragment(){
 vec3 scene = texture(live_scene,vec2(1.0-SCREEN_UV.x,SCREEN_UV.y)).rgb;
 float edge=smoothstep(0.0,0.018,min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y)));
 ALBEDO=mix(vec3(.14,.21,.25),active_mirror ? scene*vec3(.96,.98,1.0) : vec3(.21,.26,.31),edge);
}"""
	mirror_material.shader=shader
	mirror_material.set_shader_parameter("live_scene",mirror_view.get_texture())
	mirror.material_override=mirror_material


func player_inside(p: Vector3) -> bool:
	var d=p-BATH_CENTER
	return absf(d.x)<3.82 and absf(d.z)<3.34 and d.y>-.10 and d.y<3.30


func tick(dt: float, p: Vector3, camera: Camera3D, muted: bool, smoke: bool=false):
	inside=player_inside(p)
	steam.emitting=inside
	if audio_available and not smoke:
		if inside and not muted and not sound.playing:
			sound.volume_db=-55.
			sound.play()
		sound.volume_db=move_toward(sound.volume_db,-8. if inside and not muted else -55.,dt*105.)
		if sound.playing and sound.volume_db < -54. and (not inside or muted):
			sound.stop()
	var ep:=camera.global_position-MIRROR_CENTER
	var to_mirror:=MIRROR_CENTER-camera.global_position
	var visible_mirror:=ep.dot(MIRROR_NORMAL)>.25 and ep.length()<11. and (-camera.global_basis.z).dot(to_mirror.normalized())>.25
	mirror_material.set_shader_parameter("active_mirror",visible_mirror and reflection_frames>0)
	mirror_elapsed+=dt
	if not visible_mirror or mirror_elapsed<.10 or smoke:
		return
	mirror_elapsed=0.
	var root_size:=get_viewport().get_visible_rect().size
	var aspect:=maxf(1.0,root_size.x/maxf(1.,root_size.y))
	mirror_view.size=Vector2i(864,int(864/aspect))
	var eye:=camera.global_position-MIRROR_NORMAL*2.*ep.dot(MIRROR_NORMAL)
	var forward: Vector3=(-camera.global_basis.z).bounce(MIRROR_NORMAL)
	var up: Vector3=camera.global_basis.y.bounce(MIRROR_NORMAL)
	mirror_camera.global_position=eye
	mirror_camera.look_at(eye+forward,up)
	mirror_camera.fov=camera.fov
	mirror_camera.near=maxf(.12,absf(ep.dot(MIRROR_NORMAL))-.08)
	mirror_camera.far=camera.far
	mirror_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	reflection_frames+=1
