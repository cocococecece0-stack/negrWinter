extends SceneTree
## No game script preloads. Loading the player or scene scripts in this driver
## would move their cost outside the measured BootShell/Atlas/Field journey.
const SHELL="res://native/core/boot/BootShell.tscn"
const ATLAS="res://native/main.tscn"
const FIELD="res://native/morozov_destructible_demo.tscn"
var args:=OS.get_cmdline_user_args()
var last:=0
var begin:=0
var frames:Array[int]=[]
var errors:=[]
var media_paths:=PackedStringArray()
class Probe extends Node:
	func mark(tag:String,_detail:={}):
		get_tree().stage("boot."+tag)

func _initialize():
	begin=Time.get_ticks_usec()
	last=begin
	call_deferred("run")

func stage(tag:String):
	print("W9 ",tag," t=",Time.get_ticks_usec()-begin," mem=",OS.get_static_memory_usage()," peak=",OS.get_static_memory_peak_usage()," nodes=",get_node_count()," resources=",int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))

func track(item:Node):
	if item.get_parent()==root:
		stage("root."+item.name)
	elif item.get_parent() and item.get_parent().get_parent()==root:
		stage("child."+item.name)

func tick():
	var now:=Time.get_ticks_usec()
	frames.append(now-last)
	last=now

func stats(label:String):
	if frames.is_empty():return
	frames.sort()
	print("FRAMES ",label," n=",frames.size()," p50=",frames[ceili(frames.size()*.50)-1]," p95=",frames[ceili(frames.size()*.95)-1]," p99=",frames[ceili(frames.size()*.99)-1]," max=",frames[-1])
	frames.clear()

func check(ok:bool,why:String):
	if not ok:
		errors.append(why)
		print("FAIL ",why)

func wait_for(test:Callable)->bool:
	var until:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<until:
		if test.call():return true
		await process_frame
		OS.delay_usec(700)
	return false

func press(key:String):
	await process_frame
	var button:Button=current_scene.front.buttons[key]
	check(button.is_visible_in_tree() and not button.disabled,"button "+key)
	var point:=button.get_global_rect().get_center()
	for down in [true,false]:
		var finger:=InputEventScreenTouch.new()
		finger.index=1
		finger.position=point
		finger.pressed=down
		root.push_input(finger,true)
		await process_frame

func settled(id:String):
	return current_scene and current_scene.scene_file_path==id and current_scene.is_node_ready()

func journey(fresh:bool)->bool:
	stage("launch")
	if change_scene_to_file(SHELL)!=OK:return false
	if not await wait_for(func():return settled(SHELL) and is_instance_valid(current_scene.front)):return false
	stage("title")
	if fresh:
		await press("new")
		await press("confirm")
		if not await wait_for(func():return settled(ATLAS) and current_scene.ready_to_play and current_scene.ui.menu==""):return false
		for i in 6:await physics_frame
		stage("atlas")
		inventory("atlas")
		stats("boot_atlas")
		current_scene.ui.touch.press(KEY_M)
		check(current_scene.ui.menu=="map","native travel menu")
		stage("route")
		current_scene.ui.touch.press(KEY_8)
	else:
		await press("continue")
	if not await wait_for(func():return settled(FIELD) and current_scene.has_node("Mission")):return false
	stage("field")
	var game=current_scene
	for i in 42:await physics_frame
	check(game.player.is_on_floor() and game.player.is_physics_processing() and not paused,"settled player")
	check(game.districts.tiles.size()==25 and root.get_camera_3d()==game.player.camera,"grid and camera")
	check(game.causal!=null and game.has_node("Climate") and game.has_node("TouchControls"),"field dependencies")
	stage("settled")
	stats("to_field")
	counts()
	for i in 95:await physics_frame
	stats("play")
	stage("play")
	return game.world.save_world()

func counts():
	var meshes:={}
	var draws:=0
	var groups:={}
	for node in current_scene.find_children("*","GeometryInstance3D",true,false):
		var mesh:Mesh
		if node is MeshInstance3D:mesh=node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:mesh=node.multimesh.mesh
		if mesh:
			meshes[mesh.get_instance_id()]=true
			draws+=1
			var part=node
			while part.get_parent()!=current_scene:part=part.get_parent()
			groups[part.name]=groups.get(part.name,0)+1
	print("MESH_GROUPS ",groups)
	inventory("field")
	print("FIELD_COUNTS meshes=",meshes.size()," instances=",draws," tiles=",current_scene.districts.tiles.size()," physics=",current_scene.find_children("*","CollisionObject3D",true,false).size()," navigation=",current_scene.find_children("*","NavigationRegion3D",true,false).size()," terrain=",current_scene.districts.country.cells.size())

func gather(path:String):
	for file in ResourceLoader.list_directory(path):
		if file.ends_with("/"):gather(path+file)
		elif file.get_extension() in ["jpg","png","hdr","webp","glb","res","tres","ogg"]:media_paths.append(path+file)

func inventory(tag:String):
	if media_paths.is_empty():return
	var totals:={}
	var texture_count:=0
	var texels:=0
	for path in media_paths:
		if not ResourceLoader.has_cached(path):continue
		var item=ResourceLoader.get_cached_ref(path)
		if item is Texture2D:
			texture_count+=1
			texels+=item.get_width()*item.get_height()
		var folder=path.get_base_dir().trim_prefix("res://")
		totals[folder]=totals.get(folder,0)+1
	print("INVENTORY ",tag," textures=",texture_count," texels=",texels," scanned=",media_paths.size()," groups=",totals)

func run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--30hz" in args else 60
	seed(14019)
	if "--inventory" in args:
		gather("res://assets/")
		gather("res://native/")
	var probe:=Probe.new()
	probe.name="BootProbe"
	root.add_child(probe)
	node_added.connect(track)
	process_frame.connect(tick)
	print("ROUTE ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",DisplayServer.get_name()," hz=",Engine.physics_ticks_per_second)
	check(await journey(not "--continue" in args),"title to field")
	if errors.is_empty() and "--repeat" in args:
		for i in 2:
			check(await journey(false),"return "+str(i))
	if current_scene:unload_current_scene()
	for i in 12:await process_frame
	stage("drained")
	inventory("drained")
	print("W9_EXIT ",errors)
	quit(int(not errors.is_empty()))
