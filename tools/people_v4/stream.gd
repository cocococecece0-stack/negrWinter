extends SceneTree
## The title saves on departure. Always use a disposable XDG_DATA_HOME.
const Walker = preload("res://native/aurelia_walker.gd")
const Residents = preload("res://native/living/residents.gd")
var seen := {}
var errors := 0

func _initialize(): call_deferred("_run")
func check(ok: bool, label: String):
	if ok: return
	errors+=1
	push_error(label)

func _run():
	if not OS.get_cmdline_user_args().has("--people-v4-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		printerr("Requires disposable XDG_DATA_HOME and --touch --people-v4-qa")
		quit(2)
		return
	root.disable_3d=true
	if change_scene_to_file("res://native/main.tscn")!=OK:
		quit(1)
		return
	await process_frame
	await process_frame
	var pad=current_scene.ui.touch
	pad.press(KEY_M)
	pad.press(KEY_8)
	await process_frame
	await process_frame
	var demo=current_scene
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city=demo.districts
	var pool: Residents
	for node in city.get_children():
		if node is Residents: pool=node
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3},true)
	var layer=demo.get_node("Climate").contact
	var connections: int=layer.footfall.get_connections().size()
	var events: int=demo.world.events.size()
	var retired: WeakRef
	for lap in 4:
		for zone in [lap,8,9,10]:
			demo.transit.toggle()
			demo.transit.choose(zone)
			check(city.district==zone,"atlas transfer")
			if zone<8: demo.player.position=city.point(zone)+Vector3(6.,1.,9.)
			if zone==8: city.chapter.visit(lap)
			if zone==9:
				demo.player.position=Vector3(11980.,1,-298.3)
				city.stream(demo.player.position)
			if zone==10:
				var i:=lap%3
				demo.player.position=Vector3(16000.+100.*i+(13. if i!=1 else -13.),1,78.+i*8.)
				city.stream(demo.player.position)
			for frame in 22: await physics_frame
			if retired: check(retired.get_ref()==null,"retired customer retained")
			if zone>=9:
				var guest:=pool.patrons.actor
				check(is_instance_valid(guest),"no customer in active cell")
				if is_instance_valid(guest): retired=weakref(guest)
			check(layer.footfall.get_connections().size()==connections,"duplicated contact listeners")
			var local := {}
			for skeleton in city.find_children("*","Skeleton3D",true,false):
				var w=skeleton.get_parent()
				if w is Walker and w.is_visible_in_tree():
					local[w.person_id]=true
					seen[w.person_id]=true
			if zone==8:
				var walker: Walker=city.chapter.walkers[11]
				print("Venue ",lap," visitor ",walker.global_position," yaw ",walker.global_rotation.y)
			if zone>=9 and pool.patrons.actor:
				print("Customer ",pool.patrons.actor.global_position," yaw ",pool.patrons.actor.rotation.y)
			if zone==9:
				# A garden and the four port halls use different costume slots.
				city.canal.visit(city,lap)
				for frame in 20: await physics_frame
				var port=city.canal.port(city)
				for w in port.get_children():
					if w is Walker and w.is_visible_in_tree():
						local[w.person_id]=true
						seen[w.person_id]=true
						if w.busy: print("Hall ",lap," vendor ",w.global_position," look ",w.person_id)
				check(retired.get_ref()==null,"garden customer after port transfer")
			demo.player.toggle_view()
			for frame in 13: await physics_frame
			var courier: Walker=demo.player.shoulder.actor
			check(courier.person_id==16 and courier.rig_size==13,"courier binding")
			demo.player.toggle_view()
			check(root.get_camera_3d()==demo.player.camera,"camera recovery")
			check(city.tiles.size()==25 and pool.get_child_count()==2,"resident or tile leak")
			print("Lap ",lap," zone ",zone," live looks ",local.keys())
	check(seen.size()==16,"actual residents seen "+str(seen.keys()))
	check(events==demo.world.events.size(),"save events")
	demo.call_deferred("return_to_city")
	await process_frame
	await process_frame
	check(current_scene.has_method("enter_morozov"),"return to title")
	check(retired.get_ref()==null,"last customer retained")
	# Release the QA instance of the title player before stopping the tree.
	current_scene.music.stop()
	for frame in 8: await process_frame
	print("STREAM 4 circuits, live looks ",seen.size()," errors ",errors)
	quit(int(errors>0))
