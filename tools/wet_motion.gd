extends SceneTree
## A second, moving view after city_profile. Render with --resolution 1218x562
## --disable-vsync --fixed-fps 60 --rendering-method mobile
## --script res://tools/wet_motion.gd -- --touch
## Readback is deliberate. This reports luminance changes, never frame time.
const DELTA = Vector3(.028,0.,-.13)
const ASPHALT_Y = -.0855

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("wet_motion requires a graphics device")
		quit(2)
		return
	seed(7231)
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.transit.toggle()
	demo.transit.choose(8)
	if demo.transit.opened or demo.districts.district!=8:
		push_error("Cannot reach Aurelia")
		quit(1)
		return
	demo.player.set_physics_process(false)
	demo.districts.chapter.lighting(true,false)
	demo.districts.chapter.set_rain(true,false)
	var home: Vector3 = demo.districts.point(8)
	demo.player.position = home+Vector3(0,1,-42)
	demo.districts.stream(demo.player.position)
	var camera: Camera3D = demo.player.camera
	camera.look_at(home+Vector3(1,4,-74))
	for i in 43: await RenderingServer.frame_post_draw
	var prev := root.get_texture().get_image()
	var size := prev.get_size()
	var temporal := PackedFloat32Array()
	var spatial := PackedFloat32Array()
	var bright := 0
	for frame in 12:
		demo.player.position += DELTA
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		for y in range(int(size.y*.70),int(size.y*.985),3):
			for x in range(int(size.x*.25),int(size.x*.75),3):
				# Project onto the road plane, excluding the lane line and
				# pavement. Camera orientation stays fixed between frames.
				var ray := camera.project_ray_normal(Vector2(x,y))
				var hit := camera.global_position+ray*((ASPHALT_Y-camera.global_position.y)/ray.y)
				if absf(hit.x-home.x)>5.65 or absf(hit.x-home.x)<.25: continue
				var old := Vector2i(camera.unproject_position(hit+DELTA).round())
				if not Rect2i(Vector2i.ZERO,size).has_point(old): continue
				var lum := img.get_pixel(x,y).get_luminance()
				if lum>.75: bright += 1
				temporal.append(absf(lum-prev.get_pixelv(old).get_luminance()))
				spatial.append(absf(lum-img.get_pixel(x+2,y).get_luminance()))
		prev = img
	if temporal.is_empty():
		push_error("No road pixels in view")
		quit(1)
		return
	print("Aurelia ",size," samples=",temporal.size()," bright=",bright)
	report("motion",temporal)
	report("gradient",spatial)
	quit(0)

func report(label: String, samples: PackedFloat32Array):
	samples.sort()
	var total := 0.
	for value in samples: total += value
	print("ROAD ",label," mean=",total/samples.size()," p95=",samples[floori(samples.size()*.95)]," p99=",samples[floori(samples.size()*.99)])
