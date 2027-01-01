extends "res://tools/rendering_v4/paired.gd"
## Upper bound for quad coverage, not a GPU performance counter.
## Reuse the actual vertex programs on the existing viewport, one tick.
## Disable depth, masks and lighting. One additive channel per layer.
## Measure one full-screen fragment on the same attachment for calibration.
const MASK:=1<<19
const MODE:="render_mode cull_disabled,unshaded,fog_disabled,shadows_disabled,depth_draw_never,depth_test_disabled,blend_add;"
const INK:=";ALPHA=.05;}"

func readback()->Image:
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	return root.get_texture().get_image()

func meter(original:ShaderMaterial,channel:String)->ShaderMaterial:
	var source:=original.shader.code
	var code:=source.left(source.find("void fragment"))
	var mode:=code.find("render_mode")
	assert(mode>=0)
	code=code.left(mode)+MODE+code.substr(code.find(";",mode)+1)
	var shader:=Shader.new()
	shader.code=code+"void fragment(){ALBEDO="+channel+INK
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	for uniform in original.shader.get_shader_uniform_list():
		var value=original.get_shader_parameter(uniform.name)
		if value!=null:mat.set_shader_parameter(uniform.name,value)
	return mat

func record(label:String,h:float,preset:String):
	if preset=="clear":return
	assert(live and not hud and RenderingServer.get_current_rendering_method()=="gl_compatibility")
	director.present(h,preset,true)
	await wait(14)
	var layers:=[director.precipitation,director.sea.bank,director.sea.towers]
	var samples:=[]
	var tick:=Engine.get_physics_frames()
	var previous:=root.get_camera_3d()
	var meter_camera:=Camera3D.new()
	meter_camera.fov=previous.fov
	meter_camera.near=previous.near
	meter_camera.far=previous.far
	meter_camera.keep_aspect=previous.keep_aspect
	meter_camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	meter_camera.transform=previous.global_transform
	root.add_child(meter_camera)
	meter_camera.reset_physics_interpolation()
	var canvas:=root.canvas_cull_mask
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color.BLACK
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	meter_camera.environment=env
	meter_camera.cull_mask=MASK
	meter_camera.make_current()
	assert(root.get_camera_3d()==meter_camera)
	print("CAM ",meter_camera.global_position," look=",-meter_camera.global_basis.z," fov=",meter_camera.fov," target=",layers[0].global_position," ",layers[0].visible," deck=",layers[1].visible)
	root.canvas_cull_mask=0
	var dark:=readback()
	var patch:=MeshInstance3D.new()
	patch.mesh=QuadMesh.new()
	patch.layers=MASK
	patch.ignore_occlusion_culling=true
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=ShaderMaterial.new()
	material.shader=Shader.new()
	material.shader.code="shader_type spatial;"+MODE+"void vertex(){POSITION=vec4(VERTEX.xy*2.,.5,1.);}void fragment(){ALBEDO=vec3(1.)"+INK
	patch.material_override=material
	meter_camera.add_child(patch)
	patch.position=Vector3.FORWARD*4.
	patch.extra_cull_margin=30.
	var one:=readback()
	assert(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)==1)
	patch.free()
	for i in layers.size():
		var n=layers[i]
		if not n.is_visible_in_tree():continue
		# Reuse the same resources without mutating visibility or
		# material bindings managed by the streaming system.
		var copy
		if n is MultiMeshInstance3D:
			copy=MultiMeshInstance3D.new()
			copy.multimesh=n.multimesh
		else:
			copy=MeshInstance3D.new()
			copy.mesh=n.mesh
		copy.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		copy.ignore_occlusion_culling=true
		copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.extra_cull_margin=250.
		copy.transform=n.global_transform
		copy.layers=MASK
		copy.material_override=meter(n.material_override,["vec3(1.,0.,0.)","vec3(0.,1.,0.)","vec3(0.,0.,1.)"][i])
		root.add_child(copy)
		samples.append(copy)
	var measured:=readback()
	for instance in samples:instance.free()
	previous.make_current()
	meter_camera.free()
	root.canvas_cull_mask=canvas
	assert(tick==Engine.get_physics_frames())
	var count:=0
	var clipped:=0
	var cost:=Vector3.ZERO
	var peak:=Vector3.ZERO
	for y in range(1,measured.get_height(),2):
		for x in range(1,measured.get_width(),2):
			var ref:=one.get_pixel(x,y)-dark.get_pixel(x,y)
			if minf(ref.r,minf(ref.g,ref.b))<.02:continue
			var raw:=measured.get_pixel(x,y)-dark.get_pixel(x,y)
			var local:=Vector3(raw.r/ref.r,raw.g/ref.g,raw.b/ref.b)
			cost+=local
			peak=peak.max(local)
			if maxf(raw.r,maxf(raw.g,raw.b))>.98:clipped+=1
			count+=1
	print("COVERAGE ",label," ",preset," pixels=",count," passes(field,bank,towers)=",cost/maxi(count,1)," max=",peak," saturated=",clipped)
	assert(count>.22*measured.get_width()*measured.get_height())
	assert(cost.length()>0.)
	if label in ["north","canal","bridge"] and measured.get_size()==Vector2i(640,360):
		assert(cost.x>0. and cost.x/count<2.2 and clipped<count*.002)
