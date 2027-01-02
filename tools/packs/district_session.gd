extends "res://tools/perf/wave9_slot6_reentry.gd"
## Separate processes for delivery, offline New, Continue, update and rollback.
const D=preload("res://native/core/packs/district.gd")
const Store=preload("res://native/core/packs/store.gd")
var mobile:=not "--pc" in args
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
		configure(node.store)
		node.changed.connect(func(dto):
			if dto.state=="active":bound+=1
			if dto.state=="failed":check(false,"offline "+dto.error))

func install():
	var delivery:=LocalTLS.new()
	root.add_child(delivery)
	var store=delivery.store
	configure(store)
	var update:bool="--update" in args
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
	if "--corrupt" in args:
		return store.state=="failed" and store.error=="hash" and not FileAccess.file_exists(store.base+"/current")
	return store.state=="ready" and store.progress().verified==store.total and (cancelled or "--cancel" not in args)

func offline():
	node_added.connect(watch)
	process_frame.connect(tick)
	if not await journey("--continue" not in args):return false
	print("DISTRICT_FIELD mounted=",D.mounted.keys()," used=",D.used.keys()," hz=",Engine.physics_ticks_per_second)
	check(bound>0 and D.mounted.size()==2 and D.resolved.size()==4,"verified by shell")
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
	check(D.door().get_length()>0.0 and D.used.size()==4,"door and all district decoders")
	if "--regions" in args and errors.is_empty():return await visit()
	return true

func run():
	if not OS.has_feature("editor") or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--30hz" in args else 60
	seed(14019)
	if "--install" in args:check(await install(),"delivery")
	else:check(await offline(),"offline")
	if current_scene:unload_current_scene()
	for i in 12:await process_frame
	print("DISTRICT_END ",errors)
	quit(int(not errors.is_empty()))
