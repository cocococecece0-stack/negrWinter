extends SceneTree
## An external QA entry point for --main-pack only. Never part of either PCK.
var args:=OS.get_cmdline_user_args()
var failures:=[]
const SHELL="res://native/core/boot/BootShell.tscn"

func _initialize():
	if not OS.has_feature("editor") or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w11-pck-"):
		quit(2)
		return
	call_deferred("run")

func check(value:bool,label:String):
	if not value:failures.append(label)

func run():
	var launcher=load("res://native/core/packs/launcher.gd").new()
	var district=load("res://native/core/packs/district.gd")
	var store=load("res://native/core/packs/store.gd").new()
	var mobile:bool="--astc" in args
	check(launcher.required and launcher.cities and launcher.blocked(),"base marker")
	check(store.policy.keys.is_empty() and store.policy.hosts.is_empty(),"production disabled")
	check(ProjectSettings.get_setting("application/run/main_scene")==SHELL,"boot")
	check(FileAccess.file_exists("res://assets/noctis/castle_wall_slates_arm_1k.jpg.import"),"title stone")
	for key in ["colour_pc.webp","surface_pc.jpg"]:
		check(FileAccess.file_exists("res://assets/xinhai_facades/"+key+".import")!=mobile,key)
	if "--offline" in args:
		check(change_scene_to_file(SHELL)==OK,"shell entry")
		for i in 900:
			await process_frame
			if current_scene and is_instance_valid(current_scene.front):break
		if not current_scene or not is_instance_valid(current_scene.front):
			failures.append("title")
		else:
			check(current_scene.front.buttons.keys()==["download"] and current_scene.launcher.blocked(),"slot protection")
			check(not current_scene.delivery.network_enabled and not current_scene.launcher.trusted,"no untrusted origin")
			unload_current_scene()
			for i in 10:await process_frame
	else:
		# Read only ephemeral loopback test data provided outside both packs.
		var folder:=OS.get_environment("NW_PACK_OUT").path_join("astc" if mobile else "bptc")
		var envelope=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("fixture1.json")))
		store.policy.keys={"local-qa":FileAccess.get_file_as_string(folder.path_join("public.pem"))}
		store.policy.hosts=["localhost"]
		store.policy.mobile=mobile
		var catalog:Dictionary=store.policy.inspect(envelope)
		if catalog.get("cities",false) and not DirAccess.dir_exists_absolute(store.base):
			DirAccess.make_dir_recursive_absolute(store.base)
			for row in catalog.rows.values():
				check(DirAccess.copy_absolute(folder.path_join(row.path),store._file(row))==OK,"stage "+row.id)
			check(store.begin(envelope,district.CITY,false),"begin")
			while store.state=="verify":store.tick()
			check(store.publish_for_restart(),"publish")
			var reader=load("res://native/core/packs/store.gd").new()
			reader.policy=store.policy
			check(reader.cold_open(),"offline")
			while reader.state=="verify":reader.tick()
			check(district.activate(reader) and not launcher.blocked(),"mount")
			var count:=0
			for group in district.groups(true,true).values():
				for path in group.values():
					if path in [district.VAN,district.DOOR]:continue
					var texture:=load(path) as CompressedTexture2D
					if texture and texture.get_width()==district.Cities.side(district.resolved[path].get_file()):
						count+=1
					else:failures.append(path)
			print("WAVE11_MOUNTED remaps=",count," packs=",reader.active.size())
			check(count==34 and reader.active.size()==6,"remaps")
		else:failures.append("catalog/profile")
	print("WAVE11_PROBE_END ",failures)
	quit(int(not failures.is_empty()))
