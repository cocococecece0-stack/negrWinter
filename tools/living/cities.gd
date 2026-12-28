extends SceneTree
## Count actual streamed oriels and rigs after each transition. Counts are
## resident nodes, not visible draws or extrapolations to a whole world.
func _initialize(): call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	demo.player.toggle_view()
	for i in [0,8,9,10,0]:
		assert(city.travel(i))
		for k in 12: await physics_frame
		var bays: Array = city.find_children("FloatGlass","MeshInstance3D",true,false)
		var people: Array = city.find_children("*","Skeleton3D",true,false)
		var active := 0
		for actor in people:
			if actor.is_visible_in_tree(): active+=1
		var suit: String = demo.player.shoulder.role
		print("District ",i," bays ",bays.size()," rigs ",people.size()," in range ",active," outfit ",suit)
		assert(suit=={0:"Winter",8:"Office",9:"Dock",10:"Guild"}[i])
		assert(bays.size()>0 and people.size()>=2)
	demo.player.toggle_view()
	assert(demo.player.camera.current)
	print("PASS: four live districts, streamed shells, skeletons, wardrobe and return")
	quit()
