extends SceneTree
const Session=preload("res://native/interface/session.gd")
const Ticket=preload("res://native/campaign/slots.gd")
const Entry=preload("res://native/core/boot/entry.gd")
const Access=preload("res://native/core/packs/access.gd")

func _initialize():
	if not OS.is_debug_build() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	call_deferred("run")

func run():
	var gate:=Access.new()
	gate.split=true
	gate.installed={"core_shared":true,"city_morozov":true}
	var request:=gate.request({"slot":3,"region":8,"outside":true},"metro.4")
	assert(not request.allowed and request.missing==["city_aurelia","corridors"])
	gate.installed.city_aurelia=true
	assert(not gate.resume(request.token,"metro.4"))
	gate.installed.corridors=true
	assert(not gate.resume(request.token-1,"metro.4") and gate.resume(request.token,"metro.4"))
	assert(not gate.resume(request.token,"metro.4"))
	assert(not gate.request({"region":10,"atlas":true},"atlas.gate.0",true).allowed)
	assert(not gate.request({"region":99},"unknown").allowed and gate.intent.is_empty())
	assert(Session.select(3))
	var cfg:=ConfigFile.new()
	cfg.set_value("run","stage",3)
	assert(Session.DiskProfile.write(cfg,Session.path(3))==OK)
	assert(Entry.active_header().slot==3)
	var path:="user://worlds/slot_04/morozov_north_004.json"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save:={"version":1,"sector":"morozov_north_004","events":[],"states":{},"progress":{"completed":true,"open_road_v1":{"version":1,"frame":1}}}
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(save))
	f.close()
	var before:=FileAccess.get_sha256(path)
	var header:=Entry.active_header()
	assert(header.region==8 and header.outside and header.world)
	f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	f.store_string('{"version":99}')
	f.close()
	assert(Entry.active_header().error==ERR_FILE_UNRECOGNIZED)
	assert(FileAccess.get_sha256(path)==before)
	assert(FileAccess.get_file_as_string(path+".tmp")=='{"version":99}')
	assert(Session.select(0))
	cfg.clear()
	cfg.set_value("campaign","slot","ticket_02")
	assert(cfg.save(Ticket.FILE)==OK)
	assert(Session.expedition(self)==OK)
	await scene_changed
	for i in 8: await process_frame
	assert(current_scene.save_slot=="slot_01" and current_scene.world.save_slot=="slot_01")
	assert(Ticket.current()=="ticket_02")
	print("PASS slot 4 road -> Aurelia, future sibling, gated resume, explicit slot 1 vs ticket_02")
	unload_current_scene()
	OS.delay_msec(220)
	for i in 6: await process_frame
	quit()
