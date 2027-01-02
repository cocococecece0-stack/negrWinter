extends "res://tools/perf/wave9_slot6_reentry.gd"
## Separate processes for delivery, offline New, Continue, update and rollback.
const D=preload("res://native/core/packs/district.gd")
const Store=preload("res://native/core/packs/store.gd")
var mobile:=not "--pc" in args
var cities:bool="--cities" in args
var terrain:bool="--corridors" in args
var directory:=OS.get_environment("NW_PACK_OUT").path_join("astc" if mobile else "bptc")
var bound:=0

class LocalTLS extends "res://native/core/packs/delivery.gd":
	func _connect_origin(client:HTTPClient,host:String)->Error:
		if host!="localhost":return ERR_INVALID_PARAMETER
		var ca:=X509Certificate.new()
		if ca.load(OS.get_environment("NW_TEST_CERT"))!=OK:return ERR_CANT_OPEN
		return client.connect_to_host("127.0.0.1",int(OS.get_environment("NW_TEST_PORT")),TLSOptions.client(ca,host))

func configure(store):
	store.policy.keys={"local-qa":FileAccess.get_file_as_string(directory.path_join("public.pem"))}
	store.policy.hosts=["localhost"]
	store.policy.mobile=mobile

func envelope(name:String)->Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(name+".json")))

func watch(node:Node):
	if node.name=="Wave5Media":
		if "--launcher" in args:node.set_script(LocalTLS)
		configure(node.store)
		if "--launcher" in args:
			node.wifi=true
			check(node.authorize_network(true),"sandbox storage")
		node.changed.connect(func(dto):
			if dto.state=="active":bound+=1
			if dto.state=="failed":check(false,"offline "+dto.error))

func install():
	var delivery:=LocalTLS.new()
	root.add_child(delivery)
	var store=delivery.store
	configure(store)
	var update:bool="--update" in args
	if terrain:
		check(not store.policy.inspect(envelope("missing_road")) and store.policy.error=="pair","schema 5 needs all three")
		var pair:Dictionary=store.policy.inspect(envelope("legacy_pair"))
		check(pair.get("district",false) and not pair.get("terrain",true),"schema 4 still valid")
		var gate=preload("res://native/core/packs/launcher.gd").new()
		ProjectSettings.set_setting("winter/packs/envelope",envelope("legacy_pair"))
		gate.setup(delivery)
		check(gate.blocked() and not gate.trusted,"schema 4 cannot unlock stripped terrain")
		if cities:
			var old:=envelope("legacy_roads")
			ProjectSettings.set_setting("winter/packs/envelope",old)
			gate.setup(delivery)
			check(gate.blocked() and not gate.trusted,"schema 5 cannot unlock split cities")
			var isolated=Store.new()
			configure(isolated)
			check(not isolated.begin(old,D.CITY,false) and isolated.error=="incomplete","reject before mount")
	if "--only-copy" in args:
		delivery.open_installed()
		check(store.state=="failed","detect torn sole copy")
	if update:
		delivery.open_installed()
		if not await wait_for(func():return not delivery.is_processing() and store.state=="active"):return false
	check(not store.policy.inspect(envelope("locked")) and store.policy.error=="build","locked version")
	var message:=envelope("fixture2" if update else "fixture1")
	check(not Store.new().policy.inspect(message),"default trust disabled")
	check(delivery.authorize_network(true),"test network")
	delivery.wifi=true
	if not delivery.request(message,D.CITY,false):return false
	var cancelled:=false
	var until:=Time.get_ticks_msec()+20000
	while delivery.is_processing() and Time.get_ticks_msec()<until:
		await process_frame
		OS.delay_usec(500)
		var dto:Dictionary=store.progress()
		if dto.verified>dto.bytes or dto.bytes>dto.total:return false
		if store.transfer.row.id==D.CITY and store.transfer.state=="downloading" and store.transfer.received>=131072:
			if "--kill-point" in args:
				# Only the disposable parent test process can stop this writer.
				var marker:=FileAccess.open(directory.path_join("body.ready"),FileAccess.WRITE)
				marker.store_string(str(store.transfer.received))
				marker.close()
				OS.delay_msec(15000)
				return false
			if "--cut" in args:
				delivery.pause()
				print("DISTRICT_CUT ",store.transfer.received)
				return store.state=="paused"
			if "--cancel" in args and not cancelled:
				var old=store.transfer
				var token:int=old.token
				if not delivery.cancel() or old.write(token,PackedByteArray([1])):return false
				if not delivery.request(message,D.CITY,false):return false
				cancelled=true
	print("DISTRICT_HTTP ",store.progress()," cancelled=",cancelled)
	if "--lost" in args:
		print("DISTRICT_LOST ",store.progress())
		return store.state=="failed" and store.error in ["truncated","disconnected","network"] and store.transfer.received>0
	if "--corrupt" in args:
		return store.state=="failed" and store.error=="hash" and not FileAccess.file_exists(store.base+"/current")
	return store.state=="ready" and store.progress().verified==store.total and (cancelled or "--cancel" not in args)

func title_download():
	node_added.connect(watch)
	if change_scene_to_file(SHELL)!=OK:return false
	if not await wait_for(func():return settled(SHELL) and is_instance_valid(current_scene.front)):return false
	var shell=current_scene
	var transfer=shell.delivery
	check(shell.front.buttons.keys()==["download"] and shell.launcher.blocked(),"missing content locks slots")
	shell.enter_menu_slot(0,true)
	check(shell.front and shell.menu_intent.is_empty(),"no unverified entry")
	if "--missing" in args:
		return shell.front.buttons.download.disabled and not transfer.network_enabled
	if shell.launcher.action().is_empty():print("DISTRICT_BLOCKED ",transfer.store.progress()," policy=",transfer.store.policy.error)
	await press("download")
	if not errors.is_empty():return false
	if not await wait_for(func():return transfer.store.transfer.state=="downloading"):return false
	if shell.launcher.action().is_empty():print("DISTRICT_BLOCKED ",transfer.store.progress()," policy=",transfer.store.policy.error)
	await press("download")
	if not errors.is_empty():return false
	check(transfer.store.state=="paused","title pause")
	var old=transfer.store.transfer
	var token:int=old.token
	check(transfer.cancel() and not old.write(token,PackedByteArray([1])),"cancel stale transfer")
	if shell.launcher.action().is_empty():print("DISTRICT_BLOCKED ",transfer.store.progress()," policy=",transfer.store.policy.error)
	await press("download")
	if not errors.is_empty():return false
	if not await wait_for(func():return transfer.store.state in ["ready","failed"]):return false
	print("DISTRICT_TITLE ",transfer.store.progress())
	return transfer.store.state=="ready" and shell.front.buttons.download.disabled and shell.launcher.blocked()

func press(key:String):
	# Split titles can finish linking before offline verification completes.
	if key in ["new","continue"]:
		if not await wait_for(func():return current_scene.front.buttons.has(key)):
			check(false,"missing after verification "+key)
			return
	await super.press(key)

func check_roads():
	# Exercise the real streamer and its material bindings, without moving
	# the player or replacing the separate travel/save/continue checks.
	var geo=load("res://native/country/geo.gd")
	geo.prepare()
	var reach=current_scene.districts.country
	reach.load_around(geo.tracks[0][106],Vector3.ZERO)
	var slots:={"heath":"aerial_grass_rock","talus":"aerial_rocks_02","marsh":"brown_mud_rocks_01",
		"powder":"snow_field_aerial","gravel":"gravel_ground_01","mud":"brown_mud_rocks_01"}
	for slot:String in slots:
		var mat:ShaderMaterial=reach.formation if slot in ["gravel","mud"] else reach.land
		var suffix:={"":"diffuse","_n":"nor_gl","_arm":"arm"}
		for key:String in suffix:
			var leaf:String=slots[slot]+"_"+suffix[key]+".ctex"
			var texture=mat.get_shader_parameter(slot+key)
			check(texture is CompressedTexture2D and texture.resource_path==D.uri(D.ROADS,leaf),slot+key)
	print("DISTRICT_M1 bindings=",slots.size()*3," used=",D.used.size())

func offline():
	node_added.connect(watch)
	process_frame.connect(tick)
	if not await journey("--continue" not in args):return false
	print("DISTRICT_FIELD mounted=",D.mounted.keys()," used=",D.used.keys()," hz=",Engine.physics_ticks_per_second)
	check(bound>0 and D.mounted.size()==(6 if cities else (3 if terrain else 2)) and D.resolved.size()==(36 if cities else (19 if terrain else 4)),"verified by shell")
	var expected:=envelope("fixture2" if "--latest" in args else "fixture1")
	for row in JSON.parse_string(expected.payload).packs:
		check(D.mounted.get(row.id,"").ends_with(row.sha256+".pck"),"one generation "+row.id)
	var mat:=StandardMaterial3D.new()
	load("res://native/morozov_surface_detail.gd").apply(mat,"snow")
	check(mat.albedo_texture.get_size()==Vector2(1024,1024) and mat.normal_texture!=null,"snow")
	var pool=load("res://native/transport/service.gd").new()
	var van:Mesh=pool._load("mobile")
	pool.free()
	check(van==D.van(),"service uses packed mesh")
	check(van!=null and van.get_surface_count()>0 and van.get_aabb().size.length()>1.0,"van")
	check(D.door().get_length()>0.0,"door")
	if terrain:check_roads()
	if cities:
		# The base owns each import remap. No remaps are accepted from a host.
		var direct:=0
		for id in D.Cities.GROUPS:
			for leaf:String in D.Cities.GROUPS[id]:
				var path:String=D.Cities.GROUPS[id][leaf]
				var resource:=load(path) as CompressedTexture2D
				var side:=D.Cities.side(leaf)
				check(resource and resource.get_size()==Vector2(side,side),"original path "+path)
				check(D.texture(path) is CompressedTexture2D,"district path "+path)
				if resource:direct+=1
		print("DISTRICT_CITY_REMAPS ",direct)
	check(D.used.size()==D.resolved.size(),"all district decoders")
	if "--regions" in args and errors.is_empty():return await visit()
	return true

func upgrade():
	var test:=Store.new()
	test.base="user://wave4_media/upgrade"
	configure(test)
	var first:=envelope("fixture1")
	var next:=envelope("fixture2")
	for pair in [["absent_city","pair"],["bad_edge","cities"],["bad_engine","build"]]:
		check(not test.policy.inspect(envelope(pair[0])) and test.policy.error==pair[1],pair[0])
	var tampered:=first.duplicate()
	tampered.payload+=" "
	check(not test.policy.inspect(tampered) and test.policy.error=="signature","modified envelope")
	test.policy.mobile=not mobile
	check(not test.policy.inspect(first) and test.policy.error=="profile","no cross-profile")
	test.policy.mobile=mobile
	var v:Dictionary=test.policy.inspect(first)
	for region in Store.Catalog.REGIONS:
		check(Store.Catalog.plan(v,region,false).size()==6,"required closure "+region)
	var bytes:=0
	for row in v.rows.values():bytes+=int(row.bytes)
	test.transfer.space_probe=func():return bytes+Store.Transfer.RESERVE-1
	check(not test.begin(first,D.CITY,false) and test.error=="space" and test.download_budget==bytes,"whole closure reserve")
	check(not DirAccess.dir_exists_absolute(test.base),"space gate before writes")
	# A new process owns the old install. No state from the space probe.
	test=Store.new()
	test.base="user://wave4_media/upgrade"
	configure(test)
	var old:={"manifest":envelope("legacy_roads"),"region":D.CITY,"full":false}
	DirAccess.make_dir_recursive_absolute(test.base)
	check(test._save("current",old),"prior install")
	check(not test.cold_open() and test.error=="incomplete" and test.active.is_empty(),"no partial mount")
	check(not test.begin(first,D.CITY,false) and test.error=="old_generation","reject same generation swap")
	var latest:Dictionary=test.policy.inspect(next)
	for row in latest.rows.values():
		check(DirAccess.copy_absolute(directory.path_join(row.path),test._file(row))==OK,"stage "+row.id)
	check(test.begin(next,D.CITY,false) and test.download_budget==0,"reuse verified files")
	while test.state=="verify":test.tick()
	check(test.state=="staged" and test.publish_for_restart(),"upgrade")
	check(test._record("previous")==old and test._record("current").manifest==next,"keep prior")
	var reader:=Store.new()
	reader.base=test.base
	configure(reader)
	check(reader.cold_open(),"reopen")
	while reader.state=="verify":reader.tick()
	check(reader.state=="active" and reader.active.size()==6,"read closure")
	check(not reader.begin(first,D.CITY,false) and reader.error=="old_generation","no rollback request")
	print("DISTRICT_UPGRADE reserve=",bytes+Store.Transfer.RESERVE," recovered=",reader.active.size())

func run():
	if not OS.has_feature("editor") or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--30hz" in args else 60
	seed(14019)
	if "--split" in args:
		ProjectSettings.set_setting("winter/packs/morozov",true)
		ProjectSettings.set_setting("winter/packs/corridors",terrain)
		ProjectSettings.set_setting("winter/packs/cities",cities)
		for group in D.groups(terrain).values():
			for path in group.values():
				check(not ResourceLoader.exists(path) and not FileAccess.file_exists(path),"no original "+path)
	if "--launcher" in args:ProjectSettings.set_setting("winter/packs/envelope",envelope("fixture1"))
	if "--upgrade" in args:upgrade()
	elif "--missing" in args or "--launcher" in args:check(await title_download(),"download menu")
	elif "--install" in args:check(await install(),"delivery")
	else:check(await offline(),"offline")
	if current_scene:unload_current_scene()
	for i in 12:await process_frame
	print("DISTRICT_END ",errors)
	quit(int(not errors.is_empty()))
