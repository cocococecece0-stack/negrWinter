extends SceneTree
# QA-only cinematic camera paths. Uses actual game scenes and transient saves.
# Each row: transit district, camera position relative to home, target, travel vector, sky/court, auxiliary weather, target drift.
const SHOTS = {
 "01-morozov-snow":[0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6),Vector3(0,0,-6),0,false,Vector3(0,1,-4)],
 "02-morozov-tower":[5,Vector3(-7,11,-11),Vector3(-26,27,-29),Vector3(4,5,-3),1,false,Vector3(-3,0,-2)],
 "03-aurelia-exchange":[8,Vector3(0,1,12),Vector3(28,23,-29),Vector3(0,0,-7),0,false,Vector3(-6,-5,0)],
 "04-aurelia-rain-night":[8,Vector3(0,1,-42),Vector3(1,4,-74),Vector3(0,0,-9),1,true,Vector3(2,1,-7)],
 "05-xinhai-quay":[9,Vector3(-42,1,-12),Vector3(-22,5,-25),Vector3(7,0,-1),0,false,Vector3(5,-1,-1)],
 "06-xinhai-neon":[9,Vector3(-37,1,-21),Vector3(-20,3,-25),Vector3(4,.4,0),1,false,Vector3(3,1,-1)],
 "07-xinhai-gardens":[9,Vector3(-5,.81,-293),Vector3(0,17,-326),Vector3(2,2,-4),2,false,Vector3(0,1,0)],
 "08-xinhai-shipyard":[9,Vector3(-25,.82,300),Vector3(-16,2,306),Vector3(4,1,0),3,false,Vector3(6,1,3)],
 "09-noctis-market":[10,Vector3(9,1,61),Vector3(2,6,83),Vector3(-2,1,5),0,false,Vector3(-1,0,2)],
 "10-noctis-crown":[10,Vector3(139,65,12),Vector3(104,60,-22),Vector3(-7,4,2),1,false,Vector3(-4,0,1)],
 "11-pc-aurelia-aerial":[8,Vector3(-32,101,40),Vector3(42,48,-45),Vector3(10,4,-6),0,false,Vector3(9,2,-5)],
 "12-pc-xinhai-panorama":[9,Vector3(-60,76,6),Vector3(0,30,0),Vector3(12,4,9),2,false,Vector3(8,0,6)],
}
const FRAME_COUNT := 400
func _initialize():
 call_deferred("_run")
func _run():
 var key := OS.get_environment("FLY_SHOT")
 var out := OS.get_environment("FLY_FRAMES")
 if not SHOTS.has(key) or out.is_empty() or DisplayServer.get_name()=="headless":
  push_error("Invalid capture arguments")
  quit(2)
  return
 var view: Array=SHOTS[key]
 var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
 demo.sandbox_run=true
 root.add_child(demo)
 demo.world.transient=true
 demo.mission._set_stage(3)
 demo.mission._process(.016)
 demo.districts.signals=255
 demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
 demo.player.viewmodel.hide()
 demo.get_node("MissionHUD").hide()
 demo.get_node("TouchControls").hide()
 demo.transit.toggle()
 demo.transit.choose(view[0])
 if demo.transit.opened or demo.districts.district!=view[0]:
  push_error("Unreachable scene "+key)
  quit(1)
  return
 demo.player.set_physics_process(false)
 var home: Vector3=demo.districts.point(view[0])
 match int(view[0]):
  8:
   demo.districts.chapter.lighting(view[4]==1,false)
   demo.districts.chapter.set_rain(view[5],false)
  9:
   demo.districts.line.set_sky(view[4])
  10:
   var night=demo.districts.night_city
   night.visit(view[4])
   home=night.HUB
  _:
   demo.get_node("Weather").set_weather(view[4])
 var pos: Vector3=view[1]
 var look: Vector3=view[2]
 var travel: Vector3=view[3]
 var drift: Vector3=view[6]
 demo.player.position=home+pos
 demo.districts.stream(demo.player.position)
 demo.player.camera.look_at(home+look)
 for i in 24: await RenderingServer.frame_post_draw
 for i in FRAME_COUNT:
  var t:=float(i)/float(FRAME_COUNT-1)
  var s:=smoothstep(0.,1.,t)
  demo.player.position=home+pos+travel*s
  if i%10==0: demo.districts.stream(demo.player.position)
  demo.player.camera.look_at(home+look+drift*s)
  await RenderingServer.frame_post_draw
  var image:=root.get_texture().get_image()
  if i%100==0:
   var thumbnail:=image.duplicate() as Image
   thumbnail.resize(32,18)
   var mean:=0.
   for x in 32:
    for y in 18: mean+=thumbnail.get_pixel(x,y).get_luminance()/576.
   print(key," frame=",i," mean=",mean," size=",image.get_size())
   if mean<.003 or mean>.997:
    push_error("Blank scene "+key)
    quit(3)
    return
  if image.save_jpg(out.path_join("%05d.jpg"%i),.93)!=OK:
   quit(4)
   return
 print("FLYOVER_PASS ",key," ",FRAME_COUNT)
 quit(0)
