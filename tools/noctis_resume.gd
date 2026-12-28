extends SceneTree
## Run with a disposable XDG_DATA_HOME. First use --write-fixture on base,
## then run without that switch on the candidate, sharing the same directory.
const World = preload("res://native/world_state.gd")
const SLOT := "noctis_compat_qa"
const PROGRESS := {
	"relays":255, "aurelia_stage":3, "aurelia_ending":"send",
	"xinhai_canal":3, "xinhai_grid":7, "noctis_seals":4,
	"noctis_belfry":7, "noctis_streets":7, "noctis_imprint":1,
}

func _initialize():
	call_deferred("_run")

func _run():
	if OS.get_cmdline_user_args().has("--write-fixture"):
		var world := World.new()
		root.add_child(world)
		world.save_slot = SLOT
		world.progress = PROGRESS.duplicate()
		if FileAccess.file_exists(world._save_path()) or not world.save_world():
			quit(1)
			return
		print("PASS: Wrote old Noctis fixture")
		quit()
		return
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.save_slot = SLOT
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	assert(demo.districts.travel(10))
	var night = demo.districts.night_city
	assert(night.progress==4 and night.streets.delivery==1)
	night.visit(1)
	assert(night.tower.bits==7 and night.tower.roof_open())
	for deck in night.streets.bridges:
		assert(deck.visible and deck.collision_layer==1)
	demo.player.position = night.HUB+Vector3(100,1,88)
	assert(night.use(demo.player) and night.streets.delivery==2)
	assert(demo.world.load_world())
	assert(demo.world.progress.noctis_imprint==2)
	print("PASS: Noctis old save, bell, bridges and next delivery")
	quit()
