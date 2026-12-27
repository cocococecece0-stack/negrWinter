extends SceneTree
# Independent read-only screenshots, matching the game's city_profile cameras.
const VIEWS := [
	["entry",0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6),0],
	["brick",1,Vector3(-11,1.1,14),Vector3(-26,6,25),0],
	["mill",2,Vector3(-4,4,-10),Vector3(-28,9,-28),2],
	["stop",4,Vector3(-4,1.1,29),Vector3(-12,2.2,32),1],
	["tower",5,Vector3(-7,11,-11),Vector3(-26,27,-29),0],
	["spire",5,Vector3(0,1.1,38),Vector3(12,24,12),1],
	["shop",0,Vector3(15.4,1.,-1.32),Vector3(14.86,1.27,-6.45),0],
	["bench",0,Vector3(15.1,1.,7.1),Vector3(16.65,1.2,2.53),1],
]
func _initialize():
 call_deferred("_run")
func _run():
 if DisplayServer.get_name()=="headless":
  push_error("A real graphics display is required")
  quit(2)
  return
 seed(7231)
 var output := OS.get_environment("CAPTURE_OUT")
 if output.is_empty():
  quit(2)
  return
 DirAccess.make_dir_recursive_absolute(output)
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
 for view in VIEWS:
  demo.transit.toggle()
  demo.transit.choose(view[1])
  if demo.transit.opened or demo.districts.district!=view[1]:
   push_error("Unreachable camera " + view[0])
   quit(1)
   return
  demo.player.set_physics_process(false)
  demo.get_node("Weather").set_weather(view[4])
  var home: Vector3 = demo.districts.point(view[1])
  demo.player.position = home+view[2]
  demo.districts.stream(demo.player.position)
  demo.player.camera.look_at(home+view[3])
  for i in 16:
   await RenderingServer.frame_post_draw
  var img := root.get_texture().get_image()
  if img.is_empty() or img.save_png(output.path_join(view[0]+".png")) != OK:
   push_error("Screenshot failed " + view[0])
   quit(3)
   return
  print("QA VIEW ",view[0]," ",img.get_size())
 print("ARCHITECTURE QA PASS")
 quit(0)
