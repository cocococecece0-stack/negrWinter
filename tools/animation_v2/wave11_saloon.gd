extends "res://native/human_v3/qa/regrip.gd"
## Preserve all eight steering/contact sweeps; present only the real Saloon
## entry and settled driver's view. No assignment to any camera or grip.
var count:=0
var entry:=0
var inside:=0
var drawn:=false

func run():
	seed(401170)
	drawn=DisplayServer.get_name()!="headless" and args.has("--strip")
	if drawn:
		assert(OS.get_environment("CAPTURE_DIR").is_absolute_path())
		RenderingServer.render_loop_enabled=false
	physics_frame.connect(observe_car)
	await super.run()
	physics_frame.disconnect(observe_car)
	print("CAR11 hz=",hz," entry=",entry," settled=",inside," samples=",count)
	assert(entry>0 and inside>=hz/2)

func observe_car():
	if not current_scene or not current_scene.has_node("MotionV2"):return
	var car=current_scene.car
	if not car or not car.occupied or car.spec.key!="saloon":return
	var host=current_scene.get_node("MotionV2")
	var camera:=root.get_camera_3d()
	var eye:=camera.global_position.distance_to(car.to_global(car.spec.eye))
	var driving:bool=car.cockpit and not car.swinging and host.safety.blend<=0. and eye<.06 and host.driver.stage=="seated"
	if driving:
		assert(host.body.last_mode==2 and host.body.actor.rig.find_bone("hand_r")>=0)
		inside+=1
	elif car.swinging:entry+=1
	if not drawn:return
	if (car.swinging and entry%(hz/6)==1) or (driving and inside<=hz and inside%(hz/6)==1):
		camera.force_update_transform()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		var img:=root.get_texture().get_image()
		assert(img and not img.is_empty())
		assert(img.save_png(OS.get_environment("CAPTURE_DIR").path_join("car%03d.png"%count))==OK)
		print("CAR_FRAME ",count," pose=",host.driver.stage," mode=",host.body.last_mode," active=",camera.get_path()," eye=",camera.global_position," d=",eye," fov=",camera.fov," col=",car.column.rotation.z," draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," tri=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		count+=1

func ticks(n:int):
	await super.ticks(n)
	if not current_scene or not current_scene.has_node("MotionV2"):return
	var car=current_scene.car
	if car.spec.key=="saloon" and car.occupied and car.cockpit and not car.swinging and n==4 and inside<hz/2:
		for j in hz*2:
			if inside>=hz:break
			await physics_frame
		assert(inside>=hz/2)
