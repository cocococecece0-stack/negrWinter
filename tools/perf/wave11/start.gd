extends "res://tools/perf/wave9_slot6_route.gd"
## Observe the existing journey. Do not preload the tracked graph.
func stage(tag:String):
	super.stage(tag)
	if tag=="field":
		var d=current_scene.districts
		print("ARRIVAL live=",d.tiles.size()," queued=",d.outer_arrival.size(),
			" floor_bodies=",d.find_children("*","StaticBody3D",true,false).size())
	elif tag=="play":
		var log=load("res://native/core/boot/startup.gd").report()
		var ms:=0
		for event in log.events:
			print("SUBSTAGE ",event.stage," at_ms=",event.ms," delta_ms=",event.ms-ms," bytes=",event.static," resources=",event.resources)
			ms=event.ms
		check(not log.pending and log.last=="field_stream_ready","complete field stamp")
		print("CAMERA eye=",root.get_camera_3d().global_transform," fov=",root.get_camera_3d().fov,
			" weather=",current_scene.get_node("Weather").mode," seed=14019")
