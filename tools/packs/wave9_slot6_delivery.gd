extends SceneTree
## Real local transport and BootShell. The disposable manifest uses an ephemeral
## QA authority supplied only by this non-exported editor script.
const Store=preload("res://native/core/packs/store.gd")
const Plates=preload("res://native/core/packs/plates.gd")
const Transfer=preload("res://native/core/packs/transfer.gd")
const SHELL="res://native/core/boot/BootShell.tscn"
var args:=OS.get_cmdline_user_args()
var mobile:=not "--pc" in args
var source:=OS.get_environment("W9_OUTPUT").path_join("astc" if mobile else "bptc")
var envelope:Dictionary
var key:String
var copied:=0
var largest:=0
var started:=Time.get_ticks_usec()

func _initialize():
	if not OS.has_feature("editor") or not "--disposable" in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	key=FileAccess.get_file_as_string(source+"/public.pem")
	envelope=JSON.parse_string(FileAccess.get_file_as_string(source+"/fixture.json"))
	call_deferred("run")

func configure(store):
	store.policy.keys={"local-qa":key}
	store.policy.hosts=["test.invalid"]
	store.policy.mobile=mobile

func provision(n:Node):
	if n.name=="TitleFront":
		var provider=n.get_parent().delivery.store
		print("BIND ",provider.state," verified=",provider.done," cached=",ResourceLoader.has_cached(Plates.SOURCES.core_shared)," mounted=",Plates.mounted.size())
	if n.name=="Wave5Media" and not "--untrusted" in args:configure(n.store)

func pump(store)->bool:
	for i in 400:
		var t=store.transfer
		if t.state=="queued":
			var offset:int=t.received
			var size:=int(t.row.bytes)
			var range_value:="bytes %d-%d/%d"%[offset,size-1,size] if offset else ""
			if not t.response(t.token,206 if offset else 200,'"qa-data"',range_value,size-offset):return false
			var f:=FileAccess.open(source+"/"+t.row.sha256+".pck",FileAccess.READ)
			if not f:return false
			f.seek(offset)
			while t.state=="downloading":
				var part:=f.get_buffer(mini(Transfer.CHUNK,size-t.received))
				if not t.write(t.token,part):return false
				copied+=part.size()
				largest=maxi(largest,part.size())
				if "--cut" in args:
					store.pause()
					return store.state=="paused"
				await process_frame
		elif t.state=="verify" or store.state=="verify":
			if not store.tick():return false
			await process_frame
		else:return store.state in ["active","staged"]
	return false

func show()->bool:
	node_added.connect(provision)
	if change_scene_to_file(SHELL)!=OK:return false
	for i in 180:
		await process_frame
		if not current_scene or not is_instance_valid(current_scene.front):continue
		var preview=current_scene.front.preview_world
		var store=current_scene.delivery.store
		if store.state=="verify":continue
		var expected:=not ("--missing" in args or "--untrusted" in args)
		print("STORE ",store.state," ",store.error," fallback=",store.fallback_boot)
		if not preview or not preview.is_inside_tree() or store.state=="active" and not expected:return false
		if current_scene.delivery.network_enabled:return false
		if "--rollback" in args and not store.fallback_boot:return false
		var real_ground:=0
		for part in preview.get_children():
			if not part is MeshInstance3D or not part.mesh or not part.mesh.get_surface_count():continue
			if part.is_visible_in_tree() and part.mesh.surface_get_material(0)==preview.terrain:real_ground+=1
		for id in Plates.NAMES:
			var tex:Texture2D=preview.terrain.get_shader_parameter("grit" if id=="core_shared" else "grit_normal")
			if not tex:return false
			print("TERRAIN ",id," path=",tex.resource_path," dimensions=",tex.get_size()," ground=",real_ground)
			if tex.resource_path!=(Plates.key(id) if expected else Plates.SOURCES[id]):return false
		if DisplayServer.get_name()!="headless":
			var times:Array[int]=[]
			for frame in 5:
				var start:=Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				times.append(Time.get_ticks_usec()-start)
			var calls:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			print("PRESENT ",RenderingServer.get_current_rendering_method()," draws=",calls,
				" video=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)," us=",times)
			if calls<3:return false
		return real_ground==3 and root.get_camera_3d()==preview.cam
	return false

func run():
	var ok:=false
	if "--boot" in args:
		ok=await show()
	else:
		var store:=Store.new()
		configure(store)
		if "--reuse" in args:
			if not store.cold_open() or not await pump(store):
				quit(1)
				return
		if store.begin(envelope,"atlas",false) and await pump(store):
			if "--cut" in args:ok=store.state=="paused" and copied==Transfer.CHUNK
			else:ok=store.publish_for_restart() and (not "--reuse" in args or copied==0)
		print("INSTALL state=",store.state," reason=",store.error," copied=",copied," max_buffer=",largest)
	if current_scene:unload_current_scene()
	for i in 5:await process_frame
	print("W9_DELIVERY ",ok," us=",Time.get_ticks_usec()-started)
	quit(int(not ok))
